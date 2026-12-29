import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:little_meme/core/db/app_database.dart';
import 'package:little_meme/core/image/thumbnail_generator.dart';
import 'package:little_meme/core/storage/app_paths.dart';
import 'package:little_meme/core/storage/meme_storage.dart';
import 'package:little_meme/features/import/application/thumbnail_queue.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory root;
  late AppPaths paths;
  late MemeStorage storage;
  late AppDatabase database;
  late ThumbnailQueue queue;
  final generatedThumbs = <String>[];

  setUp(() async {
    root = Directory.systemTemp.createTempSync('little_meme_thumb_test_');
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
    generatedThumbs.clear();
    queue = ThumbnailQueue(
      dao: database.memeDao,
      storage: storage,
      generator: (file) async {
        generatedThumbs.add(file.path);
        final image = img.Image(width: 8, height: 8);
        img.fill(image, color: img.ColorRgb8(1, 2, 3));
        return ThumbnailBytes(bytes: img.encodePng(image), extension: 'webp');
      },
    );
  });

  tearDown(() async {
    await database.close();
    if (root.existsSync()) {
      root.deleteSync(recursive: true);
    }
  });

  Future<Meme> insertMeme(String fileName) async {
    final id = await database.memeDao.insertMeme(
      MemesCompanion.insert(
        fileName: fileName,
        contentHash: 'hash-$fileName',
        format: 'png',
        width: 8,
        height: 8,
        byteSize: 1,
        importedAt: DateTime.now().millisecondsSinceEpoch,
      ),
    );
    // 源文件落地，供缩略图生成器读取（本测试生成器不真正读文件）。
    await storage.paths.memeFile(fileName).create(recursive: true);
    return (await database.memeDao.all()).singleWhere((m) => m.id == id);
  }

  test('enqueue 生成缩略图并更新 thumb_name', () async {
    final meme = await insertMeme('ab/cd/test1234567890.png');

    queue.enqueue(meme);
    await queue.drain();

    final updated = (await database.memeDao.all()).single;
    expect(updated.thumbName, isNotNull);
    // 缩略图路径按编码重新分片（te/st/…），与源文件目录无关。
    expect(updated.thumbName, 'te/st/test1234567890.webp');
    expect(await paths.thumbFile(updated.thumbName!).exists(), isTrue);
  });

  test('同一条目不重复排队', () async {
    final meme = await insertMeme('ab/cd/onlyone1234567890.png');

    queue.enqueue(meme);
    queue.enqueue(meme);
    await queue.drain();

    expect(generatedThumbs, hasLength(1));
  });

  test('生成失败重试一次，仍失败保留 NULL', () async {
    var attempts = 0;
    final failingQueue = ThumbnailQueue(
      dao: database.memeDao,
      storage: storage,
      generator: (file) async {
        attempts += 1;
        throw const FileSystemException('boom');
      },
    );
    final meme = await insertMeme('ab/cd/failing123456789.png');

    failingQueue.enqueue(meme);
    await failingQueue.drain();

    expect(attempts, 2); // 首次 + 重试 1 次。
    final updated = (await database.memeDao.all()).single;
    expect(updated.thumbName, isNull);
  });

  test('backfillMissing 只补缺缩略图的记录（已有缩略图文件不重建）', () async {
    final missing = await insertMeme('ab/cd/missing123456789.png');
    final done = await insertMeme('ab/cd/done1234567890.png');
    final thumbName = 'ab/cd/done1234567890.webp';
    await database.memeDao.setThumbName(done.id, thumbName);
    await paths.thumbFile(thumbName).create(recursive: true);

    await queue.backfillMissing();

    expect(generatedThumbs, hasLength(1));
    expect(generatedThumbs.single, contains(missing.fileName));
  });

  test('backfillMissing 重建 thumb_name 存在但文件缺失的缩略图', () async {
    final lost = await insertMeme('ab/cd/lost123456789.png');
    // 记录已指向缩略图，但文件被删除（模拟历史版本启动自检误删）。
    await database.memeDao.setThumbName(lost.id, 'ab/cd/lost123456789.webp');

    await queue.backfillMissing();

    expect(generatedThumbs, hasLength(1));
    expect(generatedThumbs.single, contains(lost.fileName));
    final updated = (await database.memeDao.all()).single;
    expect(await paths.thumbFile(updated.thumbName!).exists(), isTrue);
  });

  test('超过 50 条记录全部补跑（游标分批，前 50 条永久失败也不阻断后续）', () async {
    // 121 条记录，前 50 条永久失败，后 71 条正常。
    final ids = <int>[];
    for (var i = 0; i < 121; i++) {
      final fileName = 'ab/cd/bulk$i.png';
      final id = await database.memeDao.insertMeme(
        MemesCompanion.insert(
          fileName: fileName,
          contentHash: 'hash-$fileName',
          format: 'png',
          width: 8,
          height: 8,
          byteSize: 1,
          importedAt: DateTime.now().millisecondsSinceEpoch + i,
        ),
      );
      await storage.paths.memeFile(fileName).create(recursive: true);
      ids.add(id);
    }

    // 前 50 条（按 id 升序）永久失败。
    final failing = ids.take(50).toSet();
    final failingQueue = ThumbnailQueue(
      dao: database.memeDao,
      storage: storage,
      generator: (file) async {
        final name = p.basenameWithoutExtension(file.path);
        final index = int.parse(name.substring('bulk'.length));
        final id = ids[index];
        if (failing.contains(id)) {
          throw const FileSystemException('boom');
        }
        final image = img.Image(width: 8, height: 8);
        img.fill(image, color: img.ColorRgb8(1, 2, 3));
        return ThumbnailBytes(bytes: img.encodePng(image), extension: 'webp');
      },
    );

    await failingQueue.backfillMissing();

    // 后 71 条全部生成缩略图。
    final all = await database.memeDao.all();
    final generated = all.where((m) => m.thumbName != null);
    expect(generated.length, 71);
    for (final id in failing) {
      final meme = all.singleWhere((m) => m.id == id);
      expect(meme.thumbName, isNull);
    }
  });

  test('50 / 51 条边界：51 条时第 51 条也补跑', () async {
    for (var i = 0; i < 51; i++) {
      final fileName = 'ab/cd/edge$i.png';
      await database.memeDao.insertMeme(
        MemesCompanion.insert(
          fileName: fileName,
          contentHash: 'hash-$fileName',
          format: 'png',
          width: 8,
          height: 8,
          byteSize: 1,
          importedAt: DateTime.now().millisecondsSinceEpoch + i,
        ),
      );
      await storage.paths.memeFile(fileName).create(recursive: true);
    }

    await queue.backfillMissing();

    final all = await database.memeDao.all();
    expect(all.where((m) => m.thumbName != null).length, 51);
  });

  test('重复调用 backfillMissing 不重复生成已有缩略图', () async {
    await insertMeme('ab/cd/repeat123456789.png');

    await queue.backfillMissing();
    await queue.backfillMissing();

    // 第一次补跑已写入 thumb_name，第二次不再入队。
    expect(generatedThumbs, hasLength(1));
    expect((await database.memeDao.all()).single.thumbName, isNotNull);
  });
}
