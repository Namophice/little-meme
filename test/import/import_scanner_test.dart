import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/features/import/application/import_scanner.dart';
import 'package:little_meme/features/import/domain/cancel_token.dart';
import 'package:little_meme/features/import/domain/import_models.dart';
import 'package:little_meme/features/import/domain/import_source.dart';
import 'package:path/path.dart' as p;

Future<File> _write(Directory dir, String name, [int size = 8]) {
  final file = File(p.join(dir.path, name));
  return file.writeAsBytes(List.filled(size, 0x42));
}

void main() {
  late Directory root;
  const scanner = ImportScanner();
  final runningAsRoot = _isRunningAsRoot();

  setUp(() {
    root = Directory.systemTemp.createTempSync('little_meme_scanner_test_');
  });

  tearDown(() {
    if (root.existsSync()) {
      root.deleteSync(recursive: true);
    }
  });

  Future<ImportScanResult> scan(
    String path, {
    ImportOptions options = const ImportOptions(),
    CancelToken? cancel,
  }) {
    return scanner.scan(
      ImportSource.directory(path),
      options,
      cancel ?? CancelToken(),
    );
  }

  test('递归收集支持的图片并跳过白名单外文件', () async {
    final sub = Directory(p.join(root.path, 'sub'))..createSync();
    final deep = Directory(p.join(sub.path, 'deep'))..createSync();
    await _write(root, 'a.png');
    await _write(sub, 'b.JPG');
    await _write(deep, 'c.webp');
    await _write(root, 'readme.txt');
    await _write(root, 'noext');

    final result = await scan(root.path);
    final names = result.candidates.map((c) => c.displayName).toSet();
    expect(names, {'a.png', 'b.JPG', 'c.webp'});
    expect(result.warnings, isEmpty);
    expect(result.totalBytes, 8 * 3);
  });

  test('关闭递归时只扫描第一层', () async {
    final sub = Directory(p.join(root.path, 'sub'))..createSync();
    await _write(root, 'a.png');
    await _write(sub, 'b.png');

    final result = await scan(
      root.path,
      options: const ImportOptions(includeSubdirectories: false),
    );
    expect(result.candidates.map((c) => c.displayName), ['a.png']);
  });

  test('排除点文件、回收站与系统目录', () async {
    final dotDir = Directory(p.join(root.path, '.hidden'))..createSync();
    final recycle = Directory(p.join(root.path, r'$RECYCLE.BIN'))..createSync();
    final sysvol = Directory(p.join(root.path, 'System Volume Information'))
      ..createSync();
    await _write(root, 'ok.png');
    await _write(root, '.dotfile.png');
    await _write(dotDir, 'hidden.png');
    await _write(recycle, 'trash.png');
    await _write(sysvol, 'sys.png');

    final result = await scan(root.path);
    expect(result.candidates.map((c) => c.displayName), ['ok.png']);
  });

  test('排除数据根目录下的自有子目录（memes/thumbs/tmp）', () async {
    final memes = Directory(p.join(root.path, 'memes'))..createSync();
    final thumbs = Directory(p.join(root.path, 'thumbs'))..createSync();
    final tmp = Directory(p.join(root.path, 'tmp'))..createSync();
    await _write(root, 'keep.png');
    await _write(memes, 'lib.png');
    await _write(thumbs, 'thumb.png');
    await _write(tmp, 'temp.png');

    final result = await scan(root.path);
    expect(result.candidates.map((c) => c.displayName), ['keep.png']);
  });

  test('根目录不可读时抛出', () async {
    if (Platform.isWindows || runningAsRoot) {
      // Windows 权限模型不同；root 可绕过 chmod，两者都无法构造不可读目录。
      return;
    }
    final locked = Directory(p.join(root.path, 'locked'))..createSync();
    await Process.run('chmod', ['000', locked.path]);
    addTearDown(() => Process.run('chmod', ['755', locked.path]));

    await expectLater(scan(locked.path), throwsA(isA<FileSystemException>()));
  });

  test('子目录不可读时记警告并继续', () async {
    if (Platform.isWindows || runningAsRoot) {
      return;
    }
    final locked = Directory(p.join(root.path, 'locked'))..createSync();
    await _write(locked, 'inside.png');
    await _write(root, 'outside.png');
    await Process.run('chmod', ['000', locked.path]);
    addTearDown(() => Process.run('chmod', ['755', locked.path]));

    final result = await scan(root.path);
    expect(result.candidates.map((c) => c.displayName), ['outside.png']);
    expect(result.warnings, hasLength(1));
  });

  test('已取消时抛出 ImportCanceledException', () async {
    await _write(root, 'a.png');
    final cancel = CancelToken()..cancel();
    await expectLater(
      scan(root.path, cancel: cancel),
      throwsA(isA<ImportCanceledException>()),
    );
  });

  test('文件来源：过滤白名单、缺失记警告', () async {
    final existing = await _write(root, 'keep.png');
    await _write(root, 'skip.txt');
    final missing = p.join(root.path, 'missing.png');

    final result = await scanner.scan(
      ImportSource.files([existing.path, p.join(root.path, 'skip.txt'), missing]),
      const ImportOptions(),
      CancelToken(),
    );
    expect(result.candidates.map((c) => c.displayName), ['keep.png']);
    expect(result.warnings, hasLength(1));
    expect(result.warnings.single.message, contains('missing.png'));
  });

  test('空目录返回空候选', () async {
    final result = await scan(root.path);
    expect(result.isEmpty, isTrue);
    expect(result.totalBytes, 0);
  });
}

/// 当前测试进程是否以 root 运行（chmod 对 root 无效）。
bool _isRunningAsRoot() {
  if (!Platform.isLinux) {
    return false;
  }
  final result = Process.runSync('id', ['-u']);
  return result.exitCode == 0 && (result.stdout as String).trim() == '0';
}
