import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:little_meme/core/db/app_database.dart';
import 'package:little_meme/core/db/daos/meme_dao.dart';
import 'package:little_meme/core/hashing/sha256_stream.dart';
import 'package:little_meme/core/storage/app_paths.dart';
import 'package:little_meme/core/storage/meme_storage.dart';
import 'package:little_meme/features/import/application/import_pipeline.dart';
import 'package:little_meme/features/import/domain/cancel_token.dart';
import 'package:little_meme/features/import/domain/import_models.dart';
import 'package:path/path.dart' as p;

List<int> _be32(int value) =>
    [(value >> 24) & 0xFF, (value >> 16) & 0xFF, (value >> 8) & 0xFF, value & 0xFF];

/// 只有 PNG 文件头、没有像素数据的损坏 PNG（嗅探通过、探测失败）。
Uint8List _headerOnlyPng() {
  final builder = BytesBuilder();
  builder.add(const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
  builder.add(_be32(13));
  builder.add(ascii.encode('IHDR'));
  builder.add([..._be32(16), ..._be32(8), 8, 2, 0, 0, 0]);
  builder.add(const [0, 0, 0, 0]);
  builder.add(_be32(0));
  builder.add(ascii.encode('IEND'));
  builder.add(const [0, 0, 0, 0]);
  return builder.toBytes();
}

Uint8List _realPng() {
  final image = img.Image(width: 16, height: 8);
  img.fill(image, color: img.ColorRgb8(255, 128, 0));
  return img.encodePng(image);
}

/// 伪造首次 findByHash 为空的 DAO，用于触发唯一键冲突分支，
/// 冲突后的二次 findByHash 委托真实查询以验证既有记录回填（D-OS-14）。
class _RacingMemeDao extends MemeDao {
  _RacingMemeDao(super.db);

  bool _firstCheck = true;

  @override
  Future<Meme?> findByHash(String hash) {
    if (_firstCheck) {
      _firstCheck = false;
      return Future.value(null);
    }
    return super.findByHash(hash);
  }
}

void main() {
  late Directory root;
  late AppPaths paths;
  late MemeStorage storage;
  late AppDatabase database;
  late ImportPipeline pipeline;
  late DateTime fixedNow;
  final importedIds = <int>[];

  setUp(() async {
    root = Directory.systemTemp.createTempSync('little_meme_pipeline_test_');
    paths = AppPaths(
      root: root,
      memes: Directory(p.join(root.path, 'memes')),
      thumbs: Directory(p.join(root.path, 'thumbs')),
      tmp: Directory(p.join(root.path, 'tmp')),
      logs: Directory(p.join(root.path, 'logs')),
    );
    await paths.ensureLayout();
    storage = MemeStorage(paths);
    database = AppDatabase(NativeDatabase.memory());
    fixedNow = DateTime.utc(2026, 12, 13, 8);
    importedIds.clear();
    pipeline = ImportPipeline(
      dao: database.memeDao,
      storage: storage,
      now: () => fixedNow,
    );
  });

  tearDown(() async {
    await database.close();
    if (root.existsSync()) {
      root.deleteSync(recursive: true);
    }
  });

  Future<ImportItemResult> processFile(File file, {CancelToken? cancel}) {
    return pipeline.process(
      ImportCandidate(
        sourcePath: file.path,
        displayName: p.basename(file.path),
        byteSize: file.lengthSync(),
      ),
      cancel: cancel ?? CancelToken(),
      onImported: (meme) async => importedIds.add(meme.id),
    );
  }

  test('成功导入：文件入库、DB 记录与哈希正确', () async {
    final source = File(p.join(root.path, 'source.png'));
    final bytes = _realPng();
    await source.writeAsBytes(bytes);

    final result = await processFile(source);
    expect(result.status, ImportItemStatus.succeeded);
    expect(result.meme, isNotNull);

    final memes = await database.memeDao.all();
    expect(memes, hasLength(1));
    final meme = memes.single;
    expect(result.meme, meme);
    expect(result.meme!.id, meme.id);
    expect(meme.contentHash, sha256OfBytes(bytes));
    expect(meme.format, 'png');
    expect(meme.width, 16);
    expect(meme.height, 8);
    expect(meme.byteSize, bytes.length);
    expect(meme.importedAt, fixedNow.millisecondsSinceEpoch);

    final stored = paths.memeFile(meme.fileName);
    expect(await stored.exists(), isTrue);
    expect(await stored.readAsBytes(), bytes);
    expect(importedIds, [meme.id]);
    // tmp 中转文件已清理。
    expect(paths.tmp.listSync(), isEmpty);
  });

  test('重复文件跳过（内容哈希已在库中）', () async {
    final source = File(p.join(root.path, 'source.png'));
    await source.writeAsBytes(_realPng());

    final first = await processFile(source);
    final second = await processFile(source);
    expect(first.status, ImportItemStatus.succeeded);
    expect(second.status, ImportItemStatus.skipped);
    expect(first.meme, isNotNull);
    expect(second.meme, isNotNull);
    expect(second.meme!.id, first.meme!.id);
    expect(await database.memeDao.all(), hasLength(1));
  });

  test('唯一键冲突（并发竞态）按重复跳过并清理刚落盘文件', () async {
    final bytes = _realPng();
    final hash = sha256OfBytes(bytes);
    // 预先插入同哈希、不同路径的记录，模拟另一个 worker 抢先入库。
    await database.memeDao.insertMeme(
      MemesCompanion.insert(
        fileName: 'ff/ff/racer.png',
        contentHash: hash,
        format: 'png',
        width: 16,
        height: 8,
        byteSize: bytes.length,
        importedAt: fixedNow.millisecondsSinceEpoch,
      ),
    );

    final source = File(p.join(root.path, 'source.png'));
    await source.writeAsBytes(bytes);
    final racingPipeline = ImportPipeline(
      dao: _RacingMemeDao(database),
      storage: storage,
      now: () => fixedNow,
    );
    final result = await racingPipeline.process(
      ImportCandidate(
        sourcePath: source.path,
        displayName: 'source.png',
        byteSize: bytes.length,
      ),
      cancel: CancelToken(),
    );

    expect(result.status, ImportItemStatus.skipped);
    expect(result.meme, isNotNull);
    expect(result.meme!.fileName, 'ff/ff/racer.png');
    // 库内仍只有预插入的那一条，刚落盘的文件被清理。
    expect(await database.memeDao.all(), hasLength(1));
    expect(
      paths.memes.listSync(recursive: true).whereType<File>(),
      isEmpty,
    );
  });

  test('伪装扩展名的文本文件计为 unsupportedFormat', () async {
    final source = File(p.join(root.path, 'fake.png'));
    await source.writeAsString('this is not an image, padded with bytes');

    final result = await processFile(source);
    expect(result.status, ImportItemStatus.failed);
    expect(result.failureCode, ImportFailureCode.unsupportedFormat);
    expect(result.meme, isNull);
    expect(await database.memeDao.all(), isEmpty);
    expect(paths.memes.listSync(recursive: true), isEmpty);
  });

  test('损坏图片计为 corruptedFile', () async {
    final source = File(p.join(root.path, 'broken.png'));
    await source.writeAsBytes(_headerOnlyPng());

    final result = await processFile(source);
    expect(result.status, ImportItemStatus.failed);
    expect(result.failureCode, ImportFailureCode.corruptedFile);
    expect(await database.memeDao.all(), isEmpty);
  });

  test('源文件不存在计为 notFound', () async {
    final result = await pipeline.process(
      const ImportCandidate(
        sourcePath: '/nonexistent/path/x.png',
        displayName: 'x.png',
        byteSize: 0,
      ),
      cancel: CancelToken(),
    );
    expect(result.status, ImportItemStatus.failed);
    expect(result.failureCode, ImportFailureCode.notFound);
  });

  test('取消时抛出 ImportCanceledException 且不留残余', () async {
    final source = File(p.join(root.path, 'source.png'));
    await source.writeAsBytes(_realPng());
    final cancel = CancelToken()..cancel();

    await expectLater(
      processFile(source, cancel: cancel),
      throwsA(isA<ImportCanceledException>()),
    );
    expect(await database.memeDao.all(), isEmpty);
    expect(paths.memes.listSync(recursive: true), isEmpty);
    expect(paths.tmp.listSync(), isEmpty);
  });

  test('错误码映射：权限 / 不存在 / 磁盘满 / 数据库', () {
    final permission = FileSystemException(
      'open failed',
      'x.png',
      const OSError('EACCES', 13),
    );
    expect(failureCodeFor(permission), ImportFailureCode.permissionDenied);

    final notFound = FileSystemException(
      'open failed',
      'x.png',
      const OSError('ENOENT', 2),
    );
    expect(failureCodeFor(notFound), ImportFailureCode.notFound);

    final diskFull = FileSystemException(
      'write failed',
      'x.png',
      const OSError('ENOSPC', 28),
    );
    expect(failureCodeFor(diskFull), ImportFailureCode.diskFull);

    expect(
      failureCodeFor(StateError('boom')),
      ImportFailureCode.unknown,
    );
  });

  test('无扩展名的文件计为 unsupportedFormat', () async {
    final source = File(p.join(root.path, 'noextension'));
    await source.writeAsBytes(const [1, 2, 3, 4, 5, 6, 7, 8, 9]);

    final result = await processFile(source);
    expect(result.failureCode, ImportFailureCode.unsupportedFormat);
  });
}
