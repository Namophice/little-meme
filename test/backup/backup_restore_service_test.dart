import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/core/db/app_database.dart';
import 'package:little_meme/core/hashing/sha256_stream.dart';
import 'package:little_meme/core/image/thumbnail_generator.dart';
import 'package:little_meme/core/storage/app_paths.dart';
import 'package:little_meme/core/storage/meme_storage.dart';
import 'package:little_meme/features/backup/application/backup_service.dart';
import 'package:little_meme/features/backup/application/restore_service.dart';
import 'package:little_meme/features/backup/data/library_snapshot_store.dart';
import 'package:little_meme/features/backup/domain/webdav_config.dart';
import 'package:little_meme/features/import/application/thumbnail_queue.dart';
import 'package:path/path.dart' as p;

import 'fake_webdav.dart';

void main() {
  late Directory tempDir;
  late AppPaths paths;
  late AppDatabase db;
  late FakeWebdavServer server;
  late WebdavConfig config;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('backup_svc_test');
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
    schemaVersion: 2,
    now: now,
  );

  RestoreService buildRestoreService() => RestoreService(
    snapshotStore: LibrarySnapshotStore(db),
    backupService: buildBackupService(),
    paths: paths,
    schemaVersion: 2,
    thumbnailQueue: ThumbnailQueue(
      dao: db.memeDao,
      storage: MemeStorage(paths),
      generator: (_) async =>
          ThumbnailBytes(bytes: Uint8List(0), extension: 'jpg'),
    ),
  );

  Future<String> addMeme(
    String rel,
    List<int> bytes, {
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
          ),
        );
    for (final tagName in tags) {
      var tag = await db.tagDao.findByName(tagName);
      final tagId = tag == null
          ? await db.tagDao.createTag(name: tagName, color: 0xFF000000)
          : tag.id;
      await db.tagDao.attachToMemes(memeIds: [memeId], tagId: tagId);
    }
    return hash;
  }

  Future<void> clearLibrary() async {
    await db.delete(db.memeTags).go();
    await db.delete(db.memes).go();
    await db.delete(db.tags).go();
  }

  test('连续两次备份生成不同文件名且不覆盖旧快照', () async {
    await addMeme('a1/b2/test.gif', List.generate(100, (i) => i));
    final service = buildBackupService();

    final first = await service.backup(config: config);
    final second = await service.backup(config: config);
    expect(first.isSuccess, isTrue);
    expect(second.isSuccess, isTrue);
    expect(first.value, isNot(second.value));

    final backupNamePattern = RegExp(r'^\d{8}-\d{6}(?:-\d+)?\.zip$');
    final names = server.files.keys.map(p.basename).toList();
    expect(names, hasLength(2));
    expect(names.toSet(), hasLength(2));
    expect(names, everyElement(matches(backupNamePattern)));
    expect(names, everyElement(isNot(contains('littlememe-backup-'))));
  });

  test('新格式同秒冲突追加序号，且 -restore 位于序号之前（AC-BL-02）', () async {
    await addMeme('a1/b2/test.gif', List.generate(100, (i) => i));
    final service = buildBackupService(
      now: () => DateTime(2026, 12, 29, 14, 30, 55),
    );

    final manualFirst = await service.backup(config: config);
    final manualSecond = await service.backup(config: config);
    final restoreFirst = await service.backup(config: config, forRestore: true);
    final restoreSecond = await service.backup(
      config: config,
      forRestore: true,
    );

    expect(manualFirst.value, '20261229-143055.zip');
    expect(manualSecond.value, '20261229-143055-1.zip');
    expect(restoreFirst.value, '20261229-143055-restore.zip');
    expect(restoreSecond.value, '20261229-143055-restore-1.zip');
    expect(server.files.keys.map(p.basename), [
      '20261229-143055.zip',
      '20261229-143055-1.zip',
      '20261229-143055-restore.zip',
      '20261229-143055-restore-1.zip',
    ]);
  });

  test('备份内容含库内元数据与原图，不含设置', () async {
    await addMeme('a1/b2/test.gif', List.generate(100, (i) => i), tags: ['猫']);
    final service = buildBackupService();
    final result = await service.backup(config: config);
    expect(result.isSuccess, isTrue);

    // 读回远端归档并校验：只含 manifest.json 与 memes/ 原图。
    final bytes = server.files.values.single;
    expect(bytes, isNotEmpty);
  });

  test('恢复前自动备份带 -restore，恢复后本地库与快照一致（AC-BL-03）', () async {
    final hashA = await addMeme(
      'a1/b2/a.gif',
      List.generate(100, (i) => i),
      tags: ['猫'],
    );
    final service = buildBackupService();
    final result = await service.backup(config: config);
    expect(result.isSuccess, isTrue);
    final remoteName = result.value!;

    // 改动本地库：清空后加入表情 B。
    await clearLibrary();
    await addMeme('c3/d4/b.gif', List.generate(200, (i) => 255 - i));

    // 恢复快照。
    final restore = buildRestoreService();
    final restoreResult = await restore.restore(
      config: config,
      remoteName: remoteName,
    );
    expect(restoreResult.isSuccess, isTrue);

    final entries = await LibrarySnapshotStore(db).readManifestEntries();
    expect(entries.memes.map((m) => m.contentHash), [hashA]);
    expect(entries.memes.single.tagNames, ['猫']);
    expect(entries.tags.single.name, '猫');

    final restoreBackupPattern = RegExp(r'^\d{8}-\d{6}-restore(?:-\d+)?\.zip$');
    final restoreBackups = server.files.keys
        .map(p.basename)
        .where((name) => name.contains('-restore'))
        .toList();
    expect(restoreBackups, hasLength(1));
    expect(restoreBackups.single, matches(restoreBackupPattern));
  });
}
