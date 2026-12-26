import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/core/storage/app_paths.dart';
import 'package:little_meme/core/storage/meme_directory_migrator.dart';

void main() {
  late Directory root;
  late AppPaths paths;

  setUp(() {
    root = Directory.systemTemp.createTempSync('meme_dir_migrator_test');
    paths = AppPaths(
      root: Directory('${root.path}/data'),
      memes: Directory('${root.path}/data/memes'),
      thumbs: Directory('${root.path}/data/thumbs'),
      tmp: Directory('${root.path}/data/tmp'),
      logs: Directory('${root.path}/data/logs'),
    );
  });

  tearDown(() {
    if (root.existsSync()) {
      root.deleteSync(recursive: true);
    }
  });

  Future<void> seedFile(String rel) async {
    final file = File('${paths.memes.path}/$rel');
    await file.parent.create(recursive: true);
    await file.writeAsString('content-$rel');
  }

  test('迁移成功：复制文件并切换目录', () async {
    await seedFile('ab/cd/file1.gif');
    await seedFile('ab/cd/file2.gif');
    final target = Directory('${root.path}/new_memes');
    final migrator = MemeDirMigrator(paths: paths);

    final result = await migrator.migrate(target);

    expect(result.isSuccess, isTrue);
    expect(paths.memes.path, target.path);
    expect(File('${target.path}/ab/cd/file1.gif').existsSync(), isTrue);
    expect(File('${target.path}/ab/cd/file2.gif').existsSync(), isTrue);
    // 旧目录中的文件已不在（清理为尽力而为，迁移语义以复制 + 切换为准）。
    expect(File('${root.path}/data/memes/ab/cd/file1.gif').existsSync(), isFalse);
  });

  test('目标与当前目录相同：失败且不切换', () async {
    await seedFile('ab/cd/file1.gif');
    final migrator = MemeDirMigrator(paths: paths);

    final result = await migrator.migrate(paths.memes);

    expect(result.isSuccess, isFalse);
    expect(paths.memes.path, '${root.path}/data/memes');
    expect(File('${root.path}/data/memes/ab/cd/file1.gif').existsSync(), isTrue);
  });

  test('取消：回滚半成品且不切换目录', () async {
    await seedFile('ab/cd/file1.gif');
    await seedFile('ab/cd/file2.gif');
    final target = Directory('${root.path}/new_memes');
    final migrator = MemeDirMigrator(paths: paths);
    var cancelled = false;

    final result = await migrator.migrate(
      target,
      isCancelled: () => cancelled,
      onProgress: (processed, total) {
        if (processed >= 1) {
          cancelled = true;
        }
      },
    );

    expect(result.status, MemeDirMigrationStatus.cancelled);
    // 原目录与原配置不变。
    expect(paths.memes.path, '${root.path}/data/memes');
    expect(File('${root.path}/data/memes/ab/cd/file1.gif').existsSync(), isTrue);
    // 本次复制到目标目录的半成品被清理。
    expect(File('${target.path}/ab/cd/file1.gif').existsSync(), isFalse);
  });
}
