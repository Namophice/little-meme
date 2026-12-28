import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../../../core/storage/app_paths.dart';
import '../../import/application/thumbnail_queue.dart';
import '../data/backup_archive.dart';
import '../data/library_snapshot_store.dart';
import '../data/webdav_client.dart';
import '../domain/backup_error_code.dart';
import '../domain/backup_models.dart';
import '../domain/webdav_config.dart';
import 'backup_service.dart';

/// 恢复阶段（cloud-sync FR-SYNC-05）。
enum RestoreStage { downloading, validating, backingUp, restoring }

/// 手动恢复编排（cloud-sync S-SYNC-03）：下载 → 校验 → 自动备份 → 覆盖 → 重建缩略图。
class RestoreService {
  RestoreService({
    required this.snapshotStore,
    required this.backupService,
    required this.paths,
    required this.schemaVersion,
    required this.thumbnailQueue,
  });

  final LibrarySnapshotStore snapshotStore;
  final BackupService backupService;
  final AppPaths paths;
  final int schemaVersion;
  final ThumbnailQueue thumbnailQueue;

  /// 从远端下载 [remoteName] 并全量覆盖本地表情库。
  ///
  /// 步骤：下载 → 校验解压 → 自动备份当前库（失败则中止）→ 复制新原图 →
  /// 单事务替换数据库 → 删除旧库引用文件并清空缩略图 → 异步入队重建缩略图。
  /// 任一步失败时旧库保持可用。
  Future<BackupOpResult<void>> restore({
    required WebdavConfig config,
    required String remoteName,
    void Function(RestoreStage stage, int processed, int total)? onProgress,
    bool Function()? isCancelled,
  }) async {
    final stageDir = Directory(p.join(paths.tmp.path, 'restore_stage'));
    final zipFile = File(p.join(paths.tmp.path, 'restore_$remoteName'));
    try {
      final client = WebdavClient(config);

      // ① 下载（可取消）。
      await client.download(
        remoteName,
        zipFile,
        onProgress: (received, total) =>
            onProgress?.call(RestoreStage.downloading, received, total),
        isCancelled: isCancelled,
      );

      // ② 校验并解压（可取消；失败立即停止，本地不变）。
      await _cleanDir(stageDir);
      final manifest = await BackupArchive.readAndExtract(
        archiveFile: zipFile,
        stageDir: stageDir,
        currentSchemaVersion: schemaVersion,
        onProgress: (processed, total) =>
            onProgress?.call(RestoreStage.validating, processed, total),
        isCancelled: isCancelled,
      );

      // ③ 自动备份当前库（D-SYNC-05）；失败中止恢复（Q-SYNC-14 默认保护优先）。
      onProgress?.call(RestoreStage.backingUp, 0, 0);
      final autoBackup = await backupService.backup(config: config);
      if (autoBackup.isFailure) {
        return BackupOpResult.failure(
          const BackupFailure(
            BackupErrorCode.writeFailed,
            '自动备份当前表情库失败，已取消恢复',
          ),
        );
      }

      // 记录恢复前的库引用，供步骤⑥清理不再被引用的旧原图。
      final oldEntries = await snapshotStore.readManifestEntries();
      final oldFiles = oldEntries.memes
          .map((meme) => meme.fileName)
          .toSet();

      // ④ 复制新原图（覆盖同名；旧数据库尚未改变）。
      onProgress?.call(RestoreStage.restoring, 0, manifest.memes.length);
      var copied = 0;
      for (final meme in manifest.memes) {
        final src = File(p.join(stageDir.path, BackupArchive.memesPrefix, meme.fileName));
        final dst = paths.memeFile(meme.fileName);
        await dst.parent.create(recursive: true);
        await src.copy(dst.path);
        copied += 1;
        onProgress?.call(RestoreStage.restoring, copied, manifest.memes.length);
      }

      // ⑤ 单事务替换数据库（失败回滚，旧库保持可用）。
      await snapshotStore.replaceAll(manifest);

      // ⑥ 删除旧库引用、但新快照中不存在的旧原图；清空缩略图目录。
      final newFiles = manifest.memes.map((meme) => meme.fileName).toSet();
      for (final old in oldFiles) {
        if (!newFiles.contains(old)) {
          await _deleteQuietly(paths.memeFile(old));
        }
      }
      await _clearDir(paths.thumbs);

      // ⑦ 异步入队重建缩略图（不阻塞恢复完成提示）。
      unawaited(thumbnailQueue.backfillMissing());

      return const BackupOpResult.success(null);
    } on BackupException catch (error) {
      return BackupOpResult.failure(
        BackupFailure(error.code, error.message),
      );
    } catch (error) {
      return BackupOpResult.failure(
        BackupFailure(BackupErrorCode.unknown, '恢复失败：$error'),
      );
    } finally {
      await _deleteQuietly(zipFile);
      await _cleanDir(stageDir);
    }
  }

  static Future<void> _deleteQuietly(File file) async {
    try {
      if (await file.exists()) {
        await file.delete();
      }
    } on FileSystemException {
      // 忽略，留待启动自检。
    }
  }

  static Future<void> _cleanDir(Directory dir) async {
    try {
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
    } on FileSystemException {
      // 忽略。
    }
  }

  static Future<void> _clearDir(Directory dir) async {
    try {
      if (await dir.exists()) {
        await for (final entity in dir.list()) {
          await entity.delete(recursive: true);
        }
      }
    } on FileSystemException {
      // 忽略。
    }
  }
}
