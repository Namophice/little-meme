import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/core/db/app_database.dart';
import 'package:little_meme/core/storage/app_paths.dart';
import 'package:little_meme/core/storage/storage_self_check.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory root;
  late AppPaths paths;
  late AppDatabase database;
  late StorageSelfCheck selfCheck;

  setUp(() async {
    root = Directory.systemTemp.createTempSync('little_meme_selfcheck_test_');
    paths = AppPaths(
      root: root,
      memes: Directory(p.join(root.path, 'memes')),
      thumbs: Directory(p.join(root.path, 'thumbs')),
      tmp: Directory(p.join(root.path, 'tmp')),
      logs: Directory(p.join(root.path, 'logs')),
    );
    await paths.ensureLayout();
    database = AppDatabase(NativeDatabase.memory());
    selfCheck = StorageSelfCheck(paths: paths, dao: database.memeDao);
  });

  tearDown(() async {
    await database.close();
    if (root.existsSync()) {
      root.deleteSync(recursive: true);
    }
  });

  Future<void> insertMeme(String fileName, {String? thumbName}) async {
    await database.memeDao.insertMeme(
      MemesCompanion.insert(
        fileName: fileName,
        contentHash: 'hash-$fileName',
        format: 'png',
        width: 8,
        height: 8,
        byteSize: 1,
        importedAt: DateTime.now().millisecondsSinceEpoch,
        thumbName: Value(thumbName),
      ),
    );
    await paths.memeFile(fileName).create(recursive: true);
  }

  test('干净的库返回全零报告', () async {
    final report = await selfCheck.run();
    expect(report.isClean, isTrue);
    expect(report.orphansDeleted, 0);
    expect(report.missingFiles, 0);
  });

  test('DB 有记录但文件缺失 → 计数且不删记录', () async {
    await insertMeme('ab/cd/missing123456789.png');
    // 删除落盘文件模拟缺失。
    await paths.memeFile('ab/cd/missing123456789.png').delete();

    final report = await selfCheck.run();
    expect(report.missingFiles, 1);
    expect(await database.memeDao.all(), hasLength(1)); // 记录保留。
  });

  test('超过 1 小时的孤儿文件被清理', () async {
    final orphan = File(p.join(paths.memes.path, 'ab', 'cd', 'orphan.gif'));
    await orphan.create(recursive: true);
    final old = DateTime.now().subtract(const Duration(hours: 2));
    await orphan.setLastModified(old);

    final report = await selfCheck.run();
    expect(report.orphansDeleted, 1);
    expect(await orphan.exists(), isFalse);
  });

  test('近 1 小时内的未引用文件保留（在途导入保护）', () async {
    final fresh = File(p.join(paths.memes.path, 'ab', 'cd', 'fresh.gif'));
    await fresh.create(recursive: true); // 默认修改时间就是现在。

    final report = await selfCheck.run();
    expect(report.orphansDeleted, 0);
    expect(await fresh.exists(), isTrue);
  });

  test('被引用的文件不会被当作孤儿', () async {
    await insertMeme('ab/cd/kept1234567890.png');
    // 把文件时间改老，确认引用优先于时间判定。
    final old = DateTime.now().subtract(const Duration(hours: 2));
    await paths.memeFile('ab/cd/kept1234567890.png').setLastModified(old);

    final report = await selfCheck.run();
    expect(report.orphansDeleted, 0);
    expect(
      await paths.memeFile('ab/cd/kept1234567890.png').exists(),
      isTrue,
    );
  });

  test('thumbs 目录的孤儿同样清理', () async {
    final orphan = File(p.join(paths.thumbs.path, 'ab', 'cd', 'orphan.webp'));
    await orphan.create(recursive: true);
    final old = DateTime.now().subtract(const Duration(hours: 3));
    await orphan.setLastModified(old);

    final report = await selfCheck.run();
    expect(report.orphansDeleted, 1);
  });
}
