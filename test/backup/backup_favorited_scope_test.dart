import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/core/db/app_database.dart';
import 'package:little_meme/core/db/tables.dart' show searchCacheRecordSource;
import 'package:little_meme/core/hashing/sha256_stream.dart';
import 'package:little_meme/core/image/thumbnail_generator.dart';
import 'package:little_meme/core/storage/app_paths.dart';
import 'package:little_meme/core/storage/meme_storage.dart';
import 'package:little_meme/features/backup/application/backup_service.dart';
import 'package:little_meme/features/backup/application/restore_service.dart';
import 'package:little_meme/features/backup/data/backup_archive.dart';
import 'package:little_meme/features/backup/data/library_snapshot_store.dart';
import 'package:little_meme/features/backup/domain/backup_models.dart';
import 'package:little_meme/features/backup/domain/webdav_config.dart';
import 'package:little_meme/features/import/application/thumbnail_queue.dart';
import 'package:path/path.dart' as p;

import 'fake_webdav.dart';

/// 备份仅打包收藏、恢复仅替换收藏（I49 / FR-I49-04 / AC-I49-05 / 计划验证 6、7）。
void main() {
  late Directory tempDir;
  late AppPaths paths;
  late AppDatabase db;
  late FakeWebdavServer server;
  late WebdavConfig config;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('backup_scope_test');
    paths = AppPaths(
      root: tempDir,
      memes: Directory(p.join(tempDir.path, 'memes')),
      thumbs: Directory(p.join(tempDir.path, 'thumbs')),
      tmp: Directory(p.join(tempDir.path, 'tmp')),
      logs: Directory(p.join(tempDir.path, 'logs')),
    );
    await paths.ensureLayout();
    db = AppDatabase(NativeDatabase.memory());
    server = await FakeWebdavServer.start();
    config = WebdavConfig(
      baseUrl: server.baseUri.toString(),
      username: 'u',
      password: 'p',
      backupDir: 'backups',
    );
  });

  tearDown(() async {
    await db.close();
    await server.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  BackupService buildBackupService({BackupClock? now}) => BackupService(
    snapshotStore: LibrarySnapshotStore(db),
    paths: paths,
    schemaVersion: 3,
    now: now,
  );

  RestoreService buildRestoreService() => RestoreService(
    snapshotStore: LibrarySnapshotStore(db),
    backupService: buildBackupService(),
    paths: paths,
    schemaVersion: 3,
    thumbnailQueue: ThumbnailQueue(
      dao: db.memeDao,
      storage: MemeStorage(paths),
      generator: (_) async => ThumbnailBytes(
        bytes: Uint8List.fromList([1, 2, 3]),
        extension: 'png',
      ),
    ),
  );

  /// 写入一条库内记录并落盘原图；[kind] 决定记录类别。
  Future<String> addMeme(
    String rel,
    List<int> bytes, {
    bool favorited = false,
    bool cacheOnly = false,
    String? sourceUrl,
    List<String> tags = const [],
  }) async {
    final file = paths.memeFile(rel);
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes);
    final hash = sha256OfBytes(bytes);
    final memeId = await db
        .into(db.memes)
        .insert(
          MemesCompanion.insert(
            fileName: rel,
            contentHash: hash,
            format: 'gif',
            width: 1,
            height: 1,
            byteSize: bytes.length,
            importedAt: 1000,
            favoritedAt: favorited ? const Value(2000) : const Value(null),
            recordSource: Value(cacheOnly ? searchCacheRecordSource : null),
            sourceMarket: Value(cacheOnly ? 'doutula' : null),
            sourceUrl: Value(
              cacheOnly ? (sourceUrl ?? 'https://x/$rel') : null,
            ),
            cacheLastUsedAt: Value(cacheOnly ? 3000 : null),
          ),
        );
    for (final tagName in tags) {
      final existing = await db.tagDao.findByName(tagName);
      final tagId =
          existing?.id ??
          await db.tagDao.createTag(name: tagName, color: 0xFF000000);
      await db.tagDao.attachToMemes(memeIds: [memeId], tagId: tagId);
    }
    return hash;
  }

  Future<List<Meme>> allRows() => db.select(db.memes).get();

  Future<void> clearLibrary() async {
    await db.delete(db.memeTags).go();
    await db.delete(db.memes).go();
    await db.delete(db.tags).go();
  }

  /// 直接构造一个「本批之前的旧格式整库包」并上传，返回远端文件名。
  Future<String> uploadLegacyWholeLibraryPackage(
    List<({String fileName, List<int> bytes, int? favoritedAt})> entries,
  ) async {
    final stageDir = Directory(p.join(tempDir.path, 'legacy_stage'));
    final memesDir = Directory(p.join(stageDir.path, 'memes'));
    await memesDir.create(recursive: true);
    final memeEntries = <BackupMemeEntry>[];
    for (final entry in entries) {
      final target = File(p.join(memesDir.path, entry.fileName));
      await target.parent.create(recursive: true);
      await target.writeAsBytes(entry.bytes);
      memeEntries.add(
        BackupMemeEntry(
          fileName: entry.fileName,
          contentHash: sha256OfBytes(entry.bytes),
          format: 'gif',
          isAnimated: true,
          width: 1,
          height: 1,
          byteSize: entry.bytes.length,
          importedAt: 1000,
          favoritedAt: entry.favoritedAt,
          tagNames: const [],
        ),
      );
    }
    final manifest = BackupManifest(
      formatVersion: BackupManifest.supportedFormatVersion,
      schemaVersion: 2,
      appVersion: '0.2.0',
      createdAt: 1000,
      tags: const [],
      memes: memeEntries,
      // 旧包没有 scope 字段（整库包语义）。
      scope: null,
    );
    final zipFile = File(p.join(tempDir.path, 'legacy.zip'));
    await BackupArchive.writeArchive(
      target: zipFile,
      manifest: manifest,
      memesDir: memesDir,
    );
    const remoteName = '20250101-000000.zip';
    server.putFile('/backups/$remoteName', await zipFile.readAsBytes());
    return remoteName;
  }

  group('备份只打包收藏（FR-I49-04 / AC-I49-05）', () {
    test('含未收藏与搜索缓存时，包内只有收藏原图与元数据', () async {
      final favHash = await addMeme(
        'a1/b2/fav.gif',
        List.generate(100, (i) => i),
        favorited: true,
        tags: ['猫'],
      );
      await addMeme('c3/d4/plain.gif', List.generate(110, (i) => i));
      await addMeme(
        'e5/f6/cached.gif',
        List.generate(120, (i) => i),
        cacheOnly: true,
      );

      final entries = await LibrarySnapshotStore(db).readManifestEntries();
      expect(entries.memes.map((m) => m.contentHash), [favHash]);
      expect(entries.memes.single.tagNames, ['猫']);
      expect(entries.tags.map((t) => t.name), ['猫']);

      final result = await buildBackupService().backup(config: config);
      expect(result.isSuccess, isTrue);

      // 读回归档：只有收藏原图。
      final zipBytes = server.files.values.single;
      final zipFile = File(p.join(tempDir.path, 'readback.zip'));
      await zipFile.writeAsBytes(zipBytes);
      final stage = Directory(p.join(tempDir.path, 'readback_stage'));
      final manifest = await BackupArchive.readAndExtract(
        archiveFile: zipFile,
        stageDir: stage,
        currentSchemaVersion: 3,
      );
      expect(manifest.memes.map((m) => m.fileName), ['a1/b2/fav.gif']);
      expect(manifest.scope, backupScopeFavoritedOnly);
      expect(
        await File(p.join(stage.path, 'memes', 'a1/b2/fav.gif')).exists(),
        isTrue,
      );
      expect(
        await File(p.join(stage.path, 'memes', 'c3/d4/plain.gif')).exists(),
        isFalse,
        reason: '未收藏图片不入包',
      );
      expect(
        await File(p.join(stage.path, 'memes', 'e5/f6/cached.gif')).exists(),
        isFalse,
        reason: '搜索缓存不入包',
      );
    });

    test('未收藏图片的标签不入包（A-I49-04 元数据裁剪）', () async {
      await addMeme(
        'a1/b2/fav.gif',
        List.generate(100, (i) => i),
        favorited: true,
      );
      await addMeme(
        'c3/d4/plain.gif',
        List.generate(110, (i) => i),
        tags: ['未收藏专用标签'],
      );

      final entries = await LibrarySnapshotStore(db).readManifestEntries();
      expect(entries.tags, isEmpty);
      expect(entries.memes.single.tagNames, isEmpty);
    });

    test('空收藏可正常打包（包内仅 manifest）', () async {
      await addMeme('c3/d4/plain.gif', List.generate(110, (i) => i));
      await addMeme(
        'e5/f6/cached.gif',
        List.generate(120, (i) => i),
        cacheOnly: true,
      );

      final result = await buildBackupService().backup(config: config);
      expect(result.isSuccess, isTrue);
      expect(server.files, hasLength(1));

      final zipFile = File(p.join(tempDir.path, 'empty.zip'));
      await zipFile.writeAsBytes(server.files.values.single);
      final manifest = await BackupArchive.readAndExtract(
        archiveFile: zipFile,
        stageDir: Directory(p.join(tempDir.path, 'empty_stage')),
        currentSchemaVersion: 3,
      );
      expect(manifest.memes, isEmpty);
      expect(manifest.scope, backupScopeFavoritedOnly);
    });
  });

  group('恢复只替换收藏部分（FR-I49-04 / D-I49-02）', () {
    test('未收藏与搜索缓存的记录、原图、缩略图全部保留', () async {
      // 备份内容：收藏 A。
      final hashA = await addMeme(
        'a1/b2/a.gif',
        List.generate(100, (i) => i),
        favorited: true,
      );
      final remoteName = (await buildBackupService().backup(config: config))
          .value!;

      // 本地：清空后放入未收藏 B、缓存 C，并给两者各写一个缩略图文件。
      await clearLibrary();
      final plainBytes = List.generate(110, (i) => i + 1);
      final cacheBytes = List.generate(120, (i) => i + 2);
      await addMeme('c3/d4/plain.gif', plainBytes);
      await addMeme('e5/f6/cached.gif', cacheBytes, cacheOnly: true);
      await paths.thumbFile('c3/d4/plain.png').parent.create(recursive: true);
      await paths.thumbFile('c3/d4/plain.png').writeAsBytes([9, 9, 9]);
      await db.customStatement(
        "UPDATE memes SET thumb_name = 'c3/d4/plain.png' "
        "WHERE file_name = 'c3/d4/plain.gif'",
      );

      final restore = buildRestoreService();
      final result = await restore.restore(
        config: config,
        remoteName: remoteName,
      );
      expect(result.isSuccess, isTrue);

      final rows = await allRows();
      final byName = {for (final row in rows) row.fileName: row};
      expect(
        byName.keys,
        containsAll(['a1/b2/a.gif', 'c3/d4/plain.gif', 'e5/f6/cached.gif']),
      );
      expect(byName['a1/b2/a.gif']!.contentHash, hashA);
      expect(byName['a1/b2/a.gif']!.favoritedAt, isNotNull);

      // 未收藏与缓存行原样保留。
      expect(byName['c3/d4/plain.gif']!.favoritedAt, isNull);
      expect(byName['e5/f6/cached.gif']!.recordSource, searchCacheRecordSource);
      expect(await paths.memeFile('c3/d4/plain.gif').readAsBytes(), plainBytes);
      expect(
        await paths.memeFile('e5/f6/cached.gif').readAsBytes(),
        cacheBytes,
      );
      expect(
        await paths.thumbFile('c3/d4/plain.png').exists(),
        isTrue,
        reason: '不再清空 thumbs/ 目录，保留行的缩略图不动',
      );

      // 旧收藏 B 的原图被删除（不在新集合内）。
      expect(await paths.memeFile('c3/d4/plain.gif').exists(), isTrue);
      expect(await db.memeDao.allFavorited(), hasLength(1));
      expect(await db.memeDao.watchCount().first, 2, reason: '缓存行仍不计入可见计数');
    });

    test('同哈希的未收藏行被包内数据覆盖为收藏（用户裁定）', () async {
      final sharedBytes = List.generate(100, (i) => i);
      final hash = await addMeme('a1/b2/a.gif', sharedBytes, favorited: true);
      final remoteName = (await buildBackupService().backup(config: config))
          .value!;

      // 本地：同一内容哈希以「未收藏」身份存在（文件名不同）。
      await clearLibrary();
      await addMeme('z9/y8/local.gif', sharedBytes);

      final result = await buildRestoreService().restore(
        config: config,
        remoteName: remoteName,
      );
      expect(result.isSuccess, isTrue);

      final rows = await allRows();
      expect(rows, hasLength(1), reason: 'contentHash 唯一，不得产生第二行');
      final row = rows.single;
      expect(row.contentHash, hash);
      expect(row.fileName, 'a1/b2/a.gif', reason: '按包内元数据写入');
      expect(row.favoritedAt, isNotNull, reason: '覆盖为收藏');
      expect(await paths.memeFile('a1/b2/a.gif').readAsBytes(), sharedBytes);
      expect(
        await paths.memeFile('z9/y8/local.gif').exists(),
        isFalse,
        reason: '被覆盖行的旧文件随后清理',
      );
    });

    test('fileName 被保留行占用时重新分配路径，保留行文件不被破坏', () async {
      final favBytes = List.generate(100, (i) => i);
      await addMeme('a1/b2/a.gif', favBytes, favorited: true);
      final remoteName = (await buildBackupService().backup(config: config))
          .value!;

      // 本地：未收藏行恰好占用包内条目的 fileName，但内容不同。
      await clearLibrary();
      final retainedBytes = List.generate(140, (i) => 255 - i);
      await addMeme('a1/b2/a.gif', retainedBytes);

      final result = await buildRestoreService().restore(
        config: config,
        remoteName: remoteName,
      );
      expect(result.isSuccess, isTrue);

      final rows = await allRows();
      expect(rows, hasLength(2));
      final favoritedRow = rows.singleWhere((row) => row.favoritedAt != null);
      final retainedRow = rows.singleWhere((row) => row.favoritedAt == null);

      expect(retainedRow.fileName, 'a1/b2/a.gif', reason: '保留行文件名不变');
      expect(
        await paths.memeFile('a1/b2/a.gif').readAsBytes(),
        retainedBytes,
        reason: '保留行文件绝不可被覆盖',
      );
      expect(
        favoritedRow.fileName,
        isNot('a1/b2/a.gif'),
        reason: '占用时重新分配 fileName',
      );
      expect(
        await paths.memeFile(favoritedRow.fileName).readAsBytes(),
        favBytes,
      );
    });

    test('旧格式整库包恢复时只导入收藏部分，不报错（D-I49-10）', () async {
      final favBytes = List.generate(100, (i) => i);
      final plainBytes = List.generate(110, (i) => i + 5);
      final remoteName = await uploadLegacyWholeLibraryPackage([
        (fileName: 'a1/b2/fav.gif', bytes: favBytes, favoritedAt: 500),
        (fileName: 'c3/d4/plain.gif', bytes: plainBytes, favoritedAt: null),
      ]);

      await addMeme('e5/f6/keep.gif', List.generate(120, (i) => i + 9));

      final result = await buildRestoreService().restore(
        config: config,
        remoteName: remoteName,
      );
      expect(result.isSuccess, isTrue, reason: '旧包不得报错');

      final rows = await allRows();
      final favoritedRows = rows
          .where((row) => row.favoritedAt != null)
          .toList();
      expect(favoritedRows, hasLength(1));
      expect(favoritedRows.single.fileName, 'a1/b2/fav.gif');
      expect(
        rows.any((row) => row.fileName == 'c3/d4/plain.gif'),
        isFalse,
        reason: '旧包内未收藏图片静默忽略',
      );
      expect(
        rows.any((row) => row.fileName == 'e5/f6/keep.gif'),
        isTrue,
        reason: '本地未收藏图片保留不动',
      );
      expect(await paths.memeFile('a1/b2/fav.gif').readAsBytes(), favBytes);
      expect(
        await paths.memeFile('c3/d4/plain.gif').exists(),
        isFalse,
        reason: '被忽略条目不落盘',
      );
    });

    test('旧格式包内未收藏原图缺失也不报错（静默忽略）', () async {
      final favBytes = List.generate(100, (i) => i);
      // 手动构造：manifest 声明两张，但归档内只放收藏那张的原图。
      final stageDir = Directory(p.join(tempDir.path, 'partial_stage'));
      final memesDir = Directory(p.join(stageDir.path, 'memes'));
      await memesDir.create(recursive: true);
      final favFile = File(p.join(memesDir.path, 'a1/b2/fav.gif'));
      await favFile.parent.create(recursive: true);
      await favFile.writeAsBytes(favBytes);
      final manifest = BackupManifest(
        formatVersion: BackupManifest.supportedFormatVersion,
        schemaVersion: 2,
        appVersion: '0.2.0',
        createdAt: 1000,
        tags: const [],
        scope: null,
        memes: [
          BackupMemeEntry(
            fileName: 'a1/b2/fav.gif',
            contentHash: sha256OfBytes(favBytes),
            format: 'gif',
            isAnimated: true,
            width: 1,
            height: 1,
            byteSize: favBytes.length,
            importedAt: 1000,
            favoritedAt: 500,
            tagNames: const [],
          ),
          const BackupMemeEntry(
            fileName: 'c3/d4/missing.gif',
            contentHash: 'missing-hash',
            format: 'gif',
            isAnimated: true,
            width: 1,
            height: 1,
            byteSize: 4,
            importedAt: 1000,
            favoritedAt: null,
            tagNames: [],
          ),
        ],
      );
      // 直接写 ZIP：只含收藏原图。
      final zipFile = File(p.join(tempDir.path, 'partial.zip'));
      await BackupArchive.writeArchive(
        target: zipFile,
        manifest: manifest.withMemes([manifest.memes.first]),
        memesDir: memesDir,
      );
      const remoteName = '20250102-000000.zip';
      server.putFile('/backups/$remoteName', await zipFile.readAsBytes());

      final result = await buildRestoreService().restore(
        config: config,
        remoteName: remoteName,
      );
      expect(result.isSuccess, isTrue);
      expect(
        (await db.memeDao.allFavorited()).single.fileName,
        'a1/b2/fav.gif',
      );
    });

    test('恢复失败时整体回滚，未收藏与缓存文件不受影响', () async {
      final favBytes = List.generate(100, (i) => i);
      await addMeme('a1/b2/a.gif', favBytes, favorited: true);
      final remoteName = (await buildBackupService().backup(config: config))
          .value!;

      await clearLibrary();
      // 删掉旧原图，使 a.gif 成为快照里的「新增」文件（回滚应将其删除）。
      await paths.memeFile('a1/b2/a.gif').delete();
      final plainBytes = List.generate(110, (i) => i + 3);
      await addMeme('c3/d4/plain.gif', plainBytes);

      final restore = RestoreService(
        snapshotStore: _FailingSnapshotStore(db),
        backupService: buildBackupService(),
        paths: paths,
        schemaVersion: 3,
        thumbnailQueue: ThumbnailQueue(
          dao: db.memeDao,
          storage: MemeStorage(paths),
          generator: (_) async =>
              ThumbnailBytes(bytes: Uint8List(0), extension: 'png'),
        ),
      );
      final result = await restore.restore(
        config: config,
        remoteName: remoteName,
      );
      expect(result.isFailure, isTrue);

      final rows = await allRows();
      expect(rows.map((row) => row.fileName), ['c3/d4/plain.gif']);
      expect(rows.single.favoritedAt, isNull);
      expect(await paths.memeFile('c3/d4/plain.gif').readAsBytes(), plainBytes);
      expect(
        await paths.memeFile('a1/b2/a.gif').exists(),
        isFalse,
        reason: '新增的收藏原图被回滚删除',
      );
    });
  });
  _fileNameCollisionTests();
}

/// 在 `replaceFavorited` 时抛错，模拟数据库替换失败。
class _FailingSnapshotStore extends LibrarySnapshotStore {
  _FailingSnapshotStore(super.db);

  @override
  Future<void> replaceFavorited(
    BackupManifest manifest,
    FavoritedRestorePlan plan,
  ) async {
    throw StateError('数据库替换失败');
  }
}

/// 恢复计划的 fileName 分配边界：后序条目的原始名撞上先序条目重新分配的名字。
void _fileNameCollisionTests() {
  group('恢复计划的 fileName 分配边界（I49 / 步骤 12）', () {
    late Directory tempDir;
    late AppPaths paths;
    late AppDatabase db;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('restore_plan_test');
      paths = AppPaths(
        root: tempDir,
        memes: Directory(p.join(tempDir.path, 'memes')),
        thumbs: Directory(p.join(tempDir.path, 'thumbs')),
        tmp: Directory(p.join(tempDir.path, 'tmp')),
        logs: Directory(p.join(tempDir.path, 'logs')),
      );
      await paths.ensureLayout();
      db = AppDatabase(NativeDatabase.memory());
    });

    tearDown(() async {
      await db.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    BackupMemeEntry entry(String fileName, String hash) => BackupMemeEntry(
      fileName: fileName,
      contentHash: hash,
      format: 'gif',
      isAnimated: true,
      width: 1,
      height: 1,
      byteSize: 4,
      importedAt: 1000,
      favoritedAt: 2000,
      tagNames: const [],
    );

    test('后序条目的原始 fileName 撞上先序条目重分配的名字时不重复分配', () async {
      // 本地保留行占用 'a1/b2/x.gif'（未收藏、哈希不同）。
      final retained = List.generate(4, (i) => i + 1);
      await paths.memeFile('a1/b2/x.gif').parent.create(recursive: true);
      await paths.memeFile('a1/b2/x.gif').writeAsBytes(retained);
      await db
          .into(db.memes)
          .insert(
            MemesCompanion.insert(
              fileName: 'a1/b2/x.gif',
              contentHash: sha256OfBytes(retained),
              format: 'gif',
              width: 1,
              height: 1,
              byteSize: retained.length,
              importedAt: 1000,
            ),
          );

      // 固定编码生成器：第一次重分配恰好产出 'zz/yy/COLLIDE.gif'，
      // 而后序条目的原始 fileName 也正是它 —— 若不检测就会撞车。
      final codes = <String>['COLLIDEXXXXX', 'SECONDXXXXXX'];
      var index = 0;
      final store = LibrarySnapshotStore(
        db,
        codeGenerator: () => codes[index++ % codes.length],
      );

      final manifest = BackupManifest(
        formatVersion: BackupManifest.supportedFormatVersion,
        schemaVersion: 3,
        appVersion: '0.2.0',
        createdAt: 1000,
        tags: const [],
        scope: backupScopeFavoritedOnly,
        memes: [
          entry('a1/b2/x.gif', 'hash-a'),
          entry('zz/yy/COLLIDEXXXXX.gif', 'hash-b'),
        ],
      );

      final plan = await store.planFavoritedRestore(manifest);
      final targets = plan.targetFileNameByHash.values.toList();
      expect(targets, hasLength(2));
      expect(
        targets.toSet(),
        hasLength(2),
        reason: '两个条目的目标 fileName 必须互不相同（fileName 唯一约束）',
      );
      expect(
        targets,
        isNot(contains('a1/b2/x.gif')),
        reason: '保留行占用的名字绝不可被分配出去',
      );
    });
  });
}
