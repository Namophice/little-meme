import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/core/storage/app_paths.dart';
import 'package:little_meme/core/storage/meme_storage.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory root;
  late AppPaths paths;
  late MemeStorage storage;

  setUp(() {
    root = Directory.systemTemp.createTempSync('little_meme_storage_test_');
    paths = AppPaths(
      root: root,
      memes: Directory(p.join(root.path, 'memes')),
      thumbs: Directory(p.join(root.path, 'thumbs')),
      tmp: Directory(p.join(root.path, 'tmp')),
      logs: Directory(p.join(root.path, 'logs')),
    );
    storage = MemeStorage(paths);
  });

  tearDown(() {
    if (root.existsSync()) {
      root.deleteSync(recursive: true);
    }
  });

  test('createTempFile 在 tmp 下创建唯一空文件', () async {
    final first = await storage.createTempFile();
    final second = await storage.createTempFile();
    expect(first.path, startsWith(paths.tmp.path));
    expect(first.path, endsWith('.part'));
    expect(first.path == second.path, isFalse);
    expect(await first.length(), 0);
    expect(await second.length(), 0);
  });

  test('moveIntoLibrary 保留内容并返回 POSIX 相对路径', () async {
    final temp = await storage.createTempFile();
    await temp.writeAsBytes(const [1, 2, 3, 4, 5]);
    final code = 'abcdefghijklmnopqrstuvwxyz';
    final relative = await storage.moveIntoLibrary(temp, code, 'gif');

    expect(relative, 'ab/cd/$code.gif');
    expect(p.isAbsolute(relative), isFalse);
    expect(relative.contains('\\'), isFalse);

    final target = paths.memeFile(relative);
    expect(await target.exists(), isTrue);
    expect(await target.readAsBytes(), [1, 2, 3, 4, 5]);
    expect(await temp.exists(), isFalse);
  });

  test('moveIntoLibrary 拒绝过短编码', () async {
    final temp = await storage.createTempFile();
    await expectLater(
      storage.moveIntoLibrary(temp, 'abc', 'gif'),
      throwsArgumentError,
    );
  });

  test('writeThumb 写入缩略图并返回相对路径', () async {
    final relative = await storage.writeThumb(
      'abcdefghijklmnopqrstuvwxyz',
      Uint8List.fromList(const [9, 8, 7]),
      'webp',
    );
    expect(relative, 'ab/cd/abcdefghijklmnopqrstuvwxyz.webp');
    final thumb = paths.thumbFile(relative);
    expect(await thumb.exists(), isTrue);
    expect(await thumb.readAsBytes(), [9, 8, 7]);
  });

  test('deleteQuietly 对 null 与不存在的文件安全', () async {
    await storage.deleteQuietly(null);
    await storage.deleteQuietly(File(p.join(root.path, 'missing.png')));
  });

  test('deleteQuietly 删除存在的文件', () async {
    final file = File(p.join(root.path, 'spare.bin'));
    await file.writeAsBytes(const [1]);
    await storage.deleteQuietly(file);
    expect(await file.exists(), isFalse);
  });
}
