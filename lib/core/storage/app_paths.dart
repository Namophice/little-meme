import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../logging/app_logger.dart';

/// 应用数据根目录与固定子目录。
///
/// 目录布局见 `docs/design/data-model.md` §2：
/// ```
/// <root>/
/// ├── littlememe.db
/// ├── memes/   （默认表情包文件目录，可被桌面端设置替换为自定义目录）
/// ├── thumbs/
/// ├── tmp/
/// └── logs/
/// ```
class AppPaths {
  AppPaths({
    required this.root,
    required this.memes,
    required this.thumbs,
    required this.tmp,
    required this.logs,
  });

  final Directory root;
  final Directory thumbs;
  final Directory tmp;
  final Directory logs;

  /// 当前表情包文件根目录（默认 `<root>/memes`，可被 [switchMemesDirectory] 切换）。
  Directory memes;

  /// 自定义表情包目录不可用（不存在 / 不可写，如外接盘未接入）时置 true，
  /// 供设置页与启动提示（A-UX29 / R-UX27）；不自动回退默认、不丢库。
  bool memeDirUnavailable = false;

  /// 默认表情包文件目录 `<root>/memes/`（FR-UX33）。
  Directory get defaultMemesDirectory => Directory(p.join(root.path, 'memes'));

  File get databaseFile => File(p.join(root.path, 'littlememe.db'));

  File memeFile(String relativePath) => File(p.join(memes.path, relativePath));

  File thumbFile(String relativePath) =>
      File(p.join(thumbs.path, relativePath));

  /// 切换表情包文件根目录（目录迁移成功后调用，FR-UX34 / D-UX32）。
  void switchMemesDirectory(Directory directory) {
    memes = directory;
  }

  /// 解析并创建数据目录。
  ///
  /// - Windows 按需求固定为 `%APPDATA%\LittleMeme\`
  /// - Android 使用应用私有支持目录
  /// - [memeDir] 为自定义表情包文件目录（偏好 `settings.meme_dir`）；
  ///   空 / null 使用默认 `<root>/memes`
  static Future<AppPaths> resolve({String? memeDir}) async {
    final root = await _resolveRoot();
    final memes = (memeDir != null && memeDir.trim().isNotEmpty)
        ? Directory(memeDir)
        : Directory(p.join(root.path, 'memes'));
    final paths = AppPaths(
      root: root,
      memes: memes,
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
    for (final directory in [root, thumbs, tmp, logs]) {
      await directory.create(recursive: true);
    }
    // 自定义表情包目录可能位于外接盘（未接入 / 无权限）：创建失败不崩溃，
    // 标记不可用供 UI 提示（A-UX29）；不自动回退默认、不丢库。
    try {
      await memes.create(recursive: true);
      memeDirUnavailable = false;
    } on FileSystemException catch (error) {
      memeDirUnavailable = true;
      AppLogger.warning('表情包文件目录不可用：${memes.path}（$error）');
    }
  }

  /// 清空导入中转目录；启动时调用。
  Future<void> clearTmp() async {
    if (await tmp.exists()) {
      await tmp.delete(recursive: true);
    }
    await tmp.create(recursive: true);
  }

  /// 计算 [path] 相对 [from] 的 POSIX 相对路径。
  ///
  /// Windows 上 [p.posix.relative] 只认正斜杠，直接传入反斜杠路径会得到
  /// `../C:\Users\...` 这类非法结果，进而导致目录迁移复制失败、启动自检把
  /// 被引用文件误判为孤儿。先统一为 POSIX 分隔符再计算，保证结果与数据库内
  /// 存储的 `a1/b2/<code>.gif` 形式一致。
  static String toPosixRelative(String path, String from) {
    final posixPath = path.replaceAll(r'\', '/');
    final posixFrom = from.replaceAll(r'\', '/');
    return p.posix.relative(posixPath, from: posixFrom);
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
