import 'dart:io';

import 'package:path/path.dart' as p;

import '../logging/app_logger.dart';
import 'app_paths.dart';

/// 目录迁移结果状态（FR-UX34 / D-UX32）。
enum MemeDirMigrationStatus { success, cancelled, failed }

/// 目录迁移结果：成功 / 取消 / 失败（含原因），失败与取消时原目录与原配置不变。
class MemeDirMigrationResult {
  const MemeDirMigrationResult._(this.status, {this.message});

  final MemeDirMigrationStatus status;

  /// 失败原因（仅 [MemeDirMigrationStatus.failed] 时非空）。
  final String? message;

  bool get isSuccess => status == MemeDirMigrationStatus.success;

  factory MemeDirMigrationResult.success() =>
      const MemeDirMigrationResult._(MemeDirMigrationStatus.success);

  factory MemeDirMigrationResult.cancelled() =>
      const MemeDirMigrationResult._(MemeDirMigrationStatus.cancelled);

  factory MemeDirMigrationResult.failed(String message) =>
      MemeDirMigrationResult._(MemeDirMigrationStatus.failed, message: message);
}

/// 表情包文件目录迁移（FR-UX34 / D-UX32）：预检 → 复制校验 → 切换 → 清理。
///
/// - 迁移只在全部文件复制并校验成功后切换目录；失败 / 取消清理本次半成品，
///   保留原目录与原偏好，不出现「部分在新、部分在旧」的半切换状态。
/// - 只迁移表情包文件（`memes/` 根下）；`thumbs/`、`littlememe.db`、`tmp/`、
///   `logs/` 留在数据目录不动。
/// - 迁移成功后调用 [AppPaths.switchMemesDirectory]；偏好持久化与界面刷新由
///   调用方（设置页）完成，保持本类纯存储职责。
class MemeDirMigrator {
  MemeDirMigrator({required this.paths});

  final AppPaths paths;

  Future<MemeDirMigrationResult> migrate(
    Directory target, {
    void Function(int processed, int total)? onProgress,
    bool Function()? isCancelled,
  }) async {
    final current = paths.memes;

    // 预检：目标与当前目录规范化路径不同（重选原目录 = 无操作）。
    final currentPath = p.normalize(current.absolute.path);
    final targetPath = p.normalize(target.absolute.path);
    if (currentPath == targetPath) {
      return MemeDirMigrationResult.failed('目标目录与当前目录相同');
    }

    // 预检：目标可创建且可写（写探针文件）。
    try {
      await target.create(recursive: true);
      final probe = File(p.join(target.path, '.little_meme_probe'));
      await probe.writeAsString('probe');
      await probe.delete();
    } on FileSystemException catch (error) {
      return MemeDirMigrationResult.failed('目标目录不可写：${error.message}');
    }

    // 枚举当前目录下全部文件（保留分片相对路径）。
    final files = <File>[];
    if (await current.exists()) {
      await for (final entity
          in current.list(recursive: true, followLinks: false)) {
        if (entity is File) {
          files.add(entity);
        }
      }
    }
    final total = files.length;

    final copiedTargets = <File>[];
    for (var i = 0; i < files.length; i++) {
      if (isCancelled?.call() ?? false) {
        await _rollback(copiedTargets);
        return MemeDirMigrationResult.cancelled();
      }
      final file = files[i];
      final relative = AppPaths.toPosixRelative(file.path, current.path);
      final targetFile = File(p.join(target.path, relative));
      try {
        await targetFile.parent.create(recursive: true);
        await file.copy(targetFile.path);
        // 逐文件校验：大小一致视为成功（哈希校验成本高，按实施成本核对）。
        final sourceStat = await file.stat();
        final targetStat = await targetFile.stat();
        if (sourceStat.size != targetStat.size) {
          throw const FileSystemException('复制校验失败：大小不一致');
        }
        copiedTargets.add(targetFile);
      } on FileSystemException catch (error) {
        AppLogger.warning('目录迁移失败：$relative（$error）');
        await _rollback(copiedTargets);
        return MemeDirMigrationResult.failed('迁移失败：$relative');
      }
      onProgress?.call(i + 1, total);
    }

    // 全部成功：切换表情包文件根目录并确保布局可用。
    paths.switchMemesDirectory(target);
    await paths.ensureLayout();

    // 尽力清理旧目录中的表情包文件（thumbs / db / logs 不动）；清理失败仅记日志。
    await _cleanupOldDirectory(current);

    return MemeDirMigrationResult.success();
  }

  /// 删除本次复制到目标目录的半成品文件，不碰目标目录原有内容。
  Future<void> _rollback(List<File> copiedTargets) async {
    for (final file in copiedTargets) {
      try {
        if (await file.exists()) {
          await file.delete();
        }
      } on FileSystemException {
        // 回滚失败不影响主流程，残留由用户后续重新迁移兜底。
      }
    }
  }

  Future<void> _cleanupOldDirectory(Directory old) async {
    // 目标目录落在旧目录内时删除旧目录会连带删掉新目录，跳过清理并提示残留。
    if (p.isWithin(old.path, paths.memes.path)) {
      AppLogger.warning(
        '旧目录是目标目录的父目录，跳过自动清理：${old.path}',
      );
      return;
    }
    if (!await old.exists()) {
      return;
    }
    try {
      await old.delete(recursive: true);
    } on FileSystemException catch (error) {
      AppLogger.warning('旧目录清理失败，残留文件保留：${old.path}（$error）');
    }
  }
}
