import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

import '../logging/app_logger.dart';
import 'app_paths.dart';

/// 导入中转与入库的文件操作（T-IM-02）。
class MemeStorage {
  MemeStorage(this.paths);

  final AppPaths paths;

  /// 在 `tmp/` 下创建唯一的 `.part` 中转文件，返回空文件供流水线写入。
  Future<File> createTempFile() async {
    await paths.ensureLayout();
    final name =
        'import_${DateTime.now().millisecondsSinceEpoch}_${_randomSuffix()}.part';
    return File(p.join(paths.tmp.path, name)).create(exclusive: true);
  }

  /// 把中转文件移动到库目录，返回相对 `memes/` 的 POSIX 路径。
  ///
  /// 默认 tmp 与 memes 同卷，`rename` 不跨盘；自定义表情包目录可能在另一磁盘，
  /// `rename` 抛 `FileSystemException`（跨盘）时回退为复制 + 删除中转文件
  /// （FR-UX34 / D-UX32 跨盘兼容）；失败时中转文件保留在 tmp，由启动清理兜底。
  Future<String> moveIntoLibrary(
    File temp,
    String code,
    String extension,
  ) async {
    final relative = AppPaths.shardedRelativePath(code, extension);
    final target = paths.memeFile(relative);
    await target.parent.create(recursive: true);
    try {
      await temp.rename(target.path);
    } on FileSystemException {
      await temp.copy(target.path);
      await temp.delete();
    }
    return relative;
  }

  /// 写入缩略图，返回相对 `thumbs/` 的 POSIX 路径。
  Future<String> writeThumb(
    String code,
    Uint8List bytes,
    String extension,
  ) async {
    final relative = AppPaths.shardedRelativePath(code, extension);
    final target = paths.thumbFile(relative);
    await target.parent.create(recursive: true);
    await target.writeAsBytes(bytes, flush: true);
    return relative;
  }

  /// 尽力删除文件；失败不抛出（孤儿文件由启动自检兜底），失败记日志（D-M3-12）。
  Future<void> deleteQuietly(File? file) async {
    if (file == null) {
      return;
    }
    try {
      if (await file.exists()) {
        await file.delete();
      }
    } on FileSystemException catch (error) {
      // 删除失败不影响主流程，留待启动自检清理。
      AppLogger.warning('删除文件失败，留待启动自检清理：${file.path}，$error');
    }
  }

  String _randomSuffix() {
    final value = Random.secure().nextInt(0x1000000);
    return value.toRadixString(16).padLeft(6, '0');
  }
}
