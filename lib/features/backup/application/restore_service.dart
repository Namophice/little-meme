import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../../../core/logging/app_logger.dart';
import '../../../core/storage/app_paths.dart';
import '../../import/application/thumbnail_queue.dart';
import '../data/backup_archive.dart';
import '../data/backup_file_integrity.dart';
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
  /// 步骤：下载 → 校验解压 → 自动备份当前库（失败则中止，除非满足跳过条件）→
  /// 复制新原图（先复核后提交，失败回滚）→ 单事务替换数据库 →
  /// 删除旧库引用文件并清空缩略图 → 异步入队重建缩略图。
  /// 任一步失败时旧库保持可用。
  ///
  /// [allowSkipAutoBackupOnCorruption] 为 true 时，仅当自动备份失败原因恰好是
  /// [BackupErrorCode.sourceFileCorrupted]（本地原图损坏、无法创建有效备份），
  /// 才跳过自动备份继续恢复，并以 [RestoreOutcome.autoBackupSkipped] 返回；
  /// 网络 / 认证 / 远端写入 / 原图缺失等其他失败仍一律中止。
  Future<BackupOpResult<RestoreOutcome>> restore({
    required WebdavConfig config,
    required String remoteName,
    bool allowSkipAutoBackupOnCorruption = false,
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

      // ③ 自动备份当前库（D-SYNC-05 / FR-BL-03）；失败默认中止恢复
      //    （Q-SYNC-14 默认保护优先）。仅当失败是本地原图损坏、且用户已
      //    明确允许跳过时，才继续恢复。
      onProgress?.call(RestoreStage.backingUp, 0, 0);
      var autoBackupSkipped = false;
      final autoBackup = await backupService.backup(
        config: config,
        forRestore: true,
      );
      if (autoBackup.isFailure) {
        final canSkip =
            allowSkipAutoBackupOnCorruption &&
            autoBackup.failure!.code == BackupErrorCode.sourceFileCorrupted;
        if (!canSkip) {
          return BackupOpResult.failure(
            const BackupFailure(
              BackupErrorCode.writeFailed,
              '自动备份当前表情库失败，已取消恢复',
            ),
          );
        }
        autoBackupSkipped = true;
      }

      // 记录恢复前的库引用，供步骤⑥清理不再被引用的旧原图。
      final oldEntries = await snapshotStore.readManifestEntries();
      final oldFiles = oldEntries.memes.map((meme) => meme.fileName).toSet();

      // ④ 复制新原图：先写同目录临时文件，复核后再替换正式路径，
      //    覆盖前保留旧文件副本；失败时回滚，不提交新数据库。
      onProgress?.call(RestoreStage.restoring, 0, manifest.memes.length);
      final replacedFiles = <String>[];
      final backedUpFiles = <String, File>{};
      try {
        var copied = 0;
        for (final meme in manifest.memes) {
          final src = File(
            p.join(stageDir.path, BackupArchive.memesPrefix, meme.fileName),
          );
          final dst = paths.memeFile(meme.fileName);
          await dst.parent.create(recursive: true);

          // 先复制到正式目标同目录的临时文件，避免跨盘 rename 不稳定。
          final tmp = File('${dst.path}.restore_tmp');
          await src.copy(tmp.path);

          // 覆盖同名原图前，保留旧文件副本。
          if (await dst.exists()) {
            final bak = File('${dst.path}.restore_bak');
            await dst.rename(bak.path);
            backedUpFiles[meme.fileName] = bak;
          }

          // 替换正式路径（同目录 rename 不跨盘）。
          await tmp.rename(dst.path);
          replacedFiles.add(meme.fileName);

          // 复核正式文件的实际大小与哈希，全部通过才提交数据库。
          final integrity = await readBackupFileIntegrity(dst);
          if (integrity.byteSize != meme.byteSize ||
              integrity.contentHash != meme.contentHash) {
            throw BackupException(
              BackupErrorCode.writeFailed,
              '恢复原图校验失败：${meme.fileName}',
            );
          }

          copied += 1;
          onProgress?.call(
            RestoreStage.restoring,
            copied,
            manifest.memes.length,
          );
        }

        // ⑤ 单事务替换数据库（失败回滚，旧库保持可用）。
        await snapshotStore.replaceAll(manifest);
      } catch (_) {
        // 回滚文件系统改动；回滚自身失败时记录路径并返回 writeFailed。
        final rollbackFailures = await _rollbackRestore(
          replacedFiles: replacedFiles,
          backedUpFiles: backedUpFiles,
          manifest: manifest,
        );
        if (rollbackFailures.isNotEmpty) {
          return BackupOpResult.failure(
            BackupFailure(
              BackupErrorCode.writeFailed,
              '恢复失败且部分原图回滚不完整：${rollbackFailures.join('；')}',
            ),
          );
        }
        rethrow;
      }

      // ⑥ 删除旧库引用、但新快照中不存在的旧原图；清空缩略图目录；
      //    删除已提交备份的旧文件副本。
      final newFiles = manifest.memes.map((meme) => meme.fileName).toSet();
      for (final old in oldFiles) {
        if (!newFiles.contains(old)) {
          await _deleteQuietly(paths.memeFile(old));
        }
      }
      for (final bak in backedUpFiles.values) {
        await _deleteQuietly(bak);
      }
      await _clearDir(paths.thumbs);

      // ⑦ 异步入队重建缩略图（不阻塞恢复完成提示；异常只记日志）。
      unawaited(_backfillThumbsSafely());

      return BackupOpResult.success(
        autoBackupSkipped
            ? RestoreOutcome.autoBackupSkipped
            : RestoreOutcome.restored,
      );
    } on BackupException catch (error) {
      return BackupOpResult.failure(BackupFailure(error.code, error.message));
    } catch (error) {
      return BackupOpResult.failure(
        BackupFailure(BackupErrorCode.unknown, '恢复失败：$error'),
      );
    } finally {
      await _deleteQuietly(zipFile);
      await _cleanDir(stageDir);
    }
  }

  /// 回滚本次恢复对原图目录的改动：恢复被覆盖的旧文件、删除新增文件、
  /// 清理残留临时文件。返回未能回滚的路径列表（空表示完全回滚）。
  Future<List<String>> _rollbackRestore({
    required List<String> replacedFiles,
    required Map<String, File> backedUpFiles,
    required BackupManifest manifest,
  }) async {
    final failures = <String>[];

    // 恢复被覆盖的旧原图（旧内容备份仍存在则还原）。
    for (final entry in backedUpFiles.entries) {
      final dst = paths.memeFile(entry.key);
      final bak = entry.value;
      try {
        if (await dst.exists()) {
          await dst.delete();
        }
        if (await bak.exists()) {
          await bak.rename(dst.path);
        }
      } on FileSystemException catch (error) {
        failures.add('${dst.path}（$error）');
        AppLogger.error('回滚原图失败：${dst.path}', error);
      }
    }

    // 删除本次新增的原图。
    final backedUpNames = backedUpFiles.keys.toSet();
    for (final fileName in replacedFiles) {
      if (backedUpNames.contains(fileName)) {
        continue;
      }
      final dst = paths.memeFile(fileName);
      try {
        if (await dst.exists()) {
          await dst.delete();
        }
      } on FileSystemException catch (error) {
        failures.add('${dst.path}（$error）');
        AppLogger.error('回滚删除新增原图失败：${dst.path}', error);
      }
    }

    // 清理可能残留的临时文件（.restore_tmp）。
    for (final meme in manifest.memes) {
      final tmp = File('${paths.memeFile(meme.fileName).path}.restore_tmp');
      try {
        if (await tmp.exists()) {
          await tmp.delete();
        }
      } on FileSystemException {
        // 临时文件清理失败不影响回滚结果，留待启动自检。
      }
    }

    return failures;
  }

  /// 后台补跑缩略图，捕获并记录异常，避免未处理异步错误。
  Future<void> _backfillThumbsSafely() async {
    try {
      await thumbnailQueue.backfillMissing();
    } catch (error, stackTrace) {
      AppLogger.error('恢复后缩略图补跑失败', error, stackTrace);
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
