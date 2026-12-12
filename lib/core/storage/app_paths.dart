import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// 应用数据根目录与固定子目录。
///
/// 目录布局见 `docs/design/data-model.md` §2：
/// ```
/// <root>/
/// ├── littlememe.db
/// ├── memes/
/// ├── thumbs/
/// ├── tmp/
/// └── logs/
/// ```
class AppPaths {
  const AppPaths({
    required this.root,
    required this.memes,
    required this.thumbs,
    required this.tmp,
    required this.logs,
  });

  final Directory root;
  final Directory memes;
  final Directory thumbs;
  final Directory tmp;
  final Directory logs;

  File get databaseFile => File(p.join(root.path, 'littlememe.db'));

  File memeFile(String relativePath) => File(p.join(memes.path, relativePath));

  File thumbFile(String relativePath) =>
      File(p.join(thumbs.path, relativePath));

  /// 解析并创建数据目录。
  ///
  /// - Windows 按需求固定为 `%APPDATA%\LittleMeme\`
  /// - Android 使用应用私有支持目录
  static Future<AppPaths> resolve() async {
    final root = await _resolveRoot();
    final paths = AppPaths(
      root: root,
      memes: Directory(p.join(root.path, 'memes')),
      thumbs: Directory(p.join(root.path, 'thumbs')),
      tmp: Directory(p.join(root.path, 'tmp')),
      logs: Directory(p.join(root.path, 'logs')),
    );
    await paths.ensureLayout();
    return paths;
  }

  static Future<Directory> _resolveRoot() async {
    if (Platform.isWindows) {
      final appData = Platform.environment['APPDATA'];
      if (appData != null && appData.isNotEmpty) {
        return Directory(p.join(appData, 'LittleMeme'));
      }
    }
    return getApplicationSupportDirectory();
  }

  Future<void> ensureLayout() async {
    for (final directory in [root, memes, thumbs, tmp, logs]) {
      await directory.create(recursive: true);
    }
  }

  /// 清空导入中转目录；启动时调用。
  Future<void> clearTmp() async {
    if (await tmp.exists()) {
      await tmp.delete(recursive: true);
    }
    await tmp.create(recursive: true);
  }

  /// 将随机编码按前 4 位分成两级目录，例如 `a1/b2/<code>.gif`。
  static String shardedRelativePath(String code, String extension) {
    if (code.length < 4) {
      throw ArgumentError.value(code, 'code', 'must be at least 4 characters');
    }
    final normalized = extension.startsWith('.')
        ? extension.substring(1)
        : extension;
    // 数据库内统一使用 POSIX 分隔符，跨平台迁移时无需转换。
    return p.posix.join(
      code.substring(0, 2),
      code.substring(2, 4),
      '$code.$normalized',
    );
  }
}
