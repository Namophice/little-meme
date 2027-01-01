import 'dart:io';

import 'package:path/path.dart' as p;

import '../../../app/app_info.dart';
import '../../../core/storage/app_paths.dart';
import '../data/backup_archive.dart';
import '../data/library_snapshot_store.dart';
import '../data/webdav_client.dart';
import '../domain/backup_error_code.dart';
import '../domain/backup_models.dart';
import '../domain/webdav_config.dart';

/// 注入时钟，便于测试固定备份文件名。
typedef BackupClock = DateTime Function();

/// 备份阶段（cloud-sync FR-SYNC-03）。
enum BackupStage { packaging, uploading }

/// 手动备份与恢复前自动备份编排（cloud-sync S-SYNC-02 / FR-SYNC-05）。
class BackupService {
  BackupService({
    required this.snapshotStore,
    required this.paths,
    required this.schemaVersion,
    BackupClock? now,
  }) : now = now ?? DateTime.now;

  final LibrarySnapshotStore snapshotStore;
  final AppPaths paths;
  final int schemaVersion;
  final BackupClock now;

  /// 执行一次备份，返回远端文件名。
  ///
  /// [forRestore] 为 true 时，文件名追加 `-restore`，标识恢复前自动备份。
  /// 失败 / 取消时清理临时归档，不留下远端半文件（由 [WebdavClient] 尽力）。
  Future<BackupOpResult<String>> backup({
    required WebdavConfig config,
    void Function(BackupStage stage, int processed, int total)? onProgress,
    bool Function()? isCancelled,
    bool forRestore = false,
  }) async {
    final zipFile = File(
      p.join(paths.tmp.path, _buildZipName(now: now(), forRestore: forRestore)),
    );
    try {
      final entries = await snapshotStore.readManifestEntries();

      // 校验所有引用原图存在，缺失则中止（不产出不完整快照）。
      for (final meme in entries.memes) {
        if (isCancelled?.call() ?? false) {
          throw const BackupException(BackupErrorCode.cancelled, '已取消');
        }
        if (!await paths.memeFile(meme.fileName).exists()) {
          throw BackupException(
            BackupErrorCode.missingSourceFile,
            '原图缺失：${meme.fileName}',
          );
        }
      }

      final manifest = BackupManifest(
        formatVersion: BackupManifest.supportedFormatVersion,
        schemaVersion: schemaVersion,
        appVersion: AppInfo.version,
        createdAt: now().toUtc().millisecondsSinceEpoch,
        // I49 / D-I49-03：备份范围收窄为「仅收藏」，包内自带范围标识。
        scope: backupScopeFavoritedOnly,
        tags: entries.tags,
        memes: entries.memes,
      );

      await BackupArchive.writeArchive(
        target: zipFile,
        manifest: manifest,
        memesDir: paths.memes,
        onProgress: (written, total) =>
            onProgress?.call(BackupStage.packaging, written, total),
        isCancelled: isCancelled,
      );

      final client = WebdavClient(config);
      await client.ensureBackupDirectory();
      final remoteName = await _uniqueRemoteName(
        client,
        forRestore: forRestore,
      );
      await client.upload(
        zipFile,
        remoteName,
        onProgress: (sent, total) =>
            onProgress?.call(BackupStage.uploading, sent, total),
        isCancelled: isCancelled,
      );

      return BackupOpResult.success(remoteName);
    } on BackupException catch (error) {
      return BackupOpResult.failure(BackupFailure(error.code, error.message));
    } catch (error) {
      return BackupOpResult.failure(
        BackupFailure(BackupErrorCode.unknown, '备份失败：$error'),
      );
    } finally {
      await _deleteQuietly(zipFile);
    }
  }

  /// 生成不与现有快照冲突的远端文件名（同一秒冲突追加序号，绝不覆盖）。
  Future<String> _uniqueRemoteName(
    WebdavClient client, {
    required bool forRestore,
  }) async {
    final base = _buildZipName(now: now(), forRestore: forRestore);
    final existing = (await client.listBackups())
        .map((entry) => entry.name)
        .toSet();
    if (!existing.contains(base)) {
      return base;
    }
    final stem = base.substring(
      0,
      base.length - WebdavClient.backupFileSuffix.length,
    );
    var counter = 1;
    while (existing.contains(
      '$stem-$counter${WebdavClient.backupFileSuffix}',
    )) {
      counter += 1;
    }
    return '$stem-$counter${WebdavClient.backupFileSuffix}';
  }

  static String _buildZipName({DateTime? now, bool forRestore = false}) {
    final time = (now ?? DateTime.now()).toLocal();
    final stamp =
        '${time.year}${_p2(time.month)}${_p2(time.day)}'
        '-${_p2(time.hour)}${_p2(time.minute)}${_p2(time.second)}';
    final marker = forRestore ? WebdavClient.restoreMarker : '';
    return '$stamp$marker${WebdavClient.backupFileSuffix}';
  }

  static String _p2(int value) => value.toString().padLeft(2, '0');

  static Future<void> _deleteQuietly(File file) async {
    try {
      if (await file.exists()) {
        await file.delete();
      }
    } on FileSystemException {
      // 忽略，留待启动清理。
    }
  }
}
