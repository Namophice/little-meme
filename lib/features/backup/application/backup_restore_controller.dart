import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/logging/app_logger.dart';
import '../backup_providers.dart';
import '../data/backup_config_store.dart';
import '../data/webdav_client.dart';
import '../domain/backup_error_code.dart';
import '../domain/backup_models.dart';
import '../domain/webdav_config.dart';
import 'backup_service.dart';
import 'restore_service.dart';

/// 备份 / 恢复的运行阶段（cloud-sync A-SYNC-12；V20 #45 新增 deleting）。
enum BackupPhase { idle, testing, backingUp, listing, deleting, restoring }

/// 备份 / 恢复控制器状态。
class BackupRestoreState {
  const BackupRestoreState({
    this.config,
    this.lastBackupAt,
    this.phase = BackupPhase.idle,
    this.backupStage,
    this.restoreStage,
    this.processed = 0,
    this.total = 0,
    this.backups = const [],
    this.lastError,
  });

  final WebdavConfig? config;
  final int? lastBackupAt;
  final BackupPhase phase;
  final BackupStage? backupStage;
  final RestoreStage? restoreStage;
  final int processed;
  final int total;
  final List<BackupListingEntry> backups;
  final BackupFailure? lastError;

  bool get busy => phase != BackupPhase.idle;

  bool get isConfigured =>
      config != null && config!.isComplete;

  BackupRestoreState copyWith({
    WebdavConfig? config,
    int? lastBackupAt,
    BackupPhase? phase,
    BackupStage? backupStage,
    RestoreStage? restoreStage,
    int? processed,
    int? total,
    List<BackupListingEntry>? backups,
    BackupFailure? lastError,
    bool clearError = false,
  }) {
    return BackupRestoreState(
      config: config ?? this.config,
      lastBackupAt: lastBackupAt ?? this.lastBackupAt,
      phase: phase ?? this.phase,
      backupStage: backupStage ?? this.backupStage,
      restoreStage: restoreStage ?? this.restoreStage,
      processed: processed ?? this.processed,
      total: total ?? this.total,
      backups: backups ?? this.backups,
      lastError: clearError ? null : (lastError ?? this.lastError),
    );
  }
}

/// 备份 / 恢复控制器（状态 + 互斥）。
final backupRestoreControllerProvider =
    NotifierProvider<BackupRestoreController, BackupRestoreState>(
  BackupRestoreController.new,
);

/// 备份 / 恢复编排与互斥（cloud-sync S-SYNC-01/02/03）。
class BackupRestoreController extends Notifier<BackupRestoreState> {
  bool _cancelRequested = false;

  BackupConfigStore get _configStore => ref.read(backupConfigStoreProvider);

  BackupService get _backupService => ref.read(backupServiceProvider);

  RestoreService get _restoreService => ref.read(restoreServiceProvider);

  WebdavClient _createClient(WebdavConfig config) =>
      ref.read(webdavClientFactoryProvider)(config);

  @override
  BackupRestoreState build() => const BackupRestoreState();

  /// 读取已保存配置与上次备份时间。
  Future<void> loadConfig() async {
    final config = await _configStore.loadConfig();
    state = state.copyWith(
      config: config,
      lastBackupAt: _configStore.loadLastBackupAt(),
      clearError: true,
    );
  }

  /// 保存配置并立即刷新状态。
  Future<void> saveConfig(WebdavConfig config) async {
    await _configStore.saveConfig(config);
    state = state.copyWith(config: config, clearError: true);
  }

  /// 连接测试（FR-SYNC-01 / AC-SYNC-01）。
  Future<BackupOpResult<void>> testConnection() async {
    final config = state.config;
    if (config == null || !config.isComplete) {
      return const BackupOpResult.failure(
        BackupFailure(BackupErrorCode.invalidConfig, '请先完成 WebDAV 配置'),
      );
    }
    if (state.busy) {
      return const BackupOpResult.failure(
        BackupFailure(BackupErrorCode.unknown, '已有备份 / 恢复操作进行中'),
      );
    }
    state = state.copyWith(phase: BackupPhase.testing, clearError: true);
    try {
      final client = _createClient(config);
      await client.testConnection();
      return const BackupOpResult.success(null);
    } on BackupException catch (error) {
      state = state.copyWith(
        lastError: BackupFailure(error.code, error.message),
      );
      return BackupOpResult.failure(BackupFailure(error.code, error.message));
    } catch (error) {
      AppLogger.error('连接测试失败', error);
      return const BackupOpResult.failure(
        BackupFailure(BackupErrorCode.unknown, '连接测试失败'),
      );
    } finally {
      state = state.copyWith(phase: BackupPhase.idle);
    }
  }

  /// 立即备份（FR-SYNC-03 / AC-SYNC-02）。
  Future<BackupOpResult<String>> startBackup() async {
    final config = state.config;
    if (config == null || !config.isComplete) {
      return const BackupOpResult.failure(
        BackupFailure(BackupErrorCode.invalidConfig, '请先完成 WebDAV 配置'),
      );
    }
    if (state.busy) {
      return const BackupOpResult.failure(
        BackupFailure(BackupErrorCode.unknown, '已有备份 / 恢复操作进行中'),
      );
    }
    _cancelRequested = false;
    state = state.copyWith(phase: BackupPhase.backingUp, clearError: true);
    try {
      final result = await _backupService.backup(
        config: config,
        onProgress: (stage, processed, total) {
          state = state.copyWith(
            backupStage: stage,
            processed: processed,
            total: total,
          );
        },
        isCancelled: () => _cancelRequested,
      );
      if (result.isSuccess) {
        final now = DateTime.now().toUtc().millisecondsSinceEpoch;
        await _configStore.saveLastBackupAt(now);
        state = state.copyWith(lastBackupAt: now);
      } else {
        state = state.copyWith(lastError: result.failure);
      }
      return result;
    } finally {
      state = state.copyWith(phase: BackupPhase.idle, backupStage: null);
    }
  }

  /// 列举备份文件（FR-SYNC-04 / AC-SYNC-03）。
  Future<BackupOpResult<List<BackupListingEntry>>> loadBackups() async {
    final config = state.config;
    if (config == null || !config.isComplete) {
      return const BackupOpResult.failure(
        BackupFailure(BackupErrorCode.invalidConfig, '请先完成 WebDAV 配置'),
      );
    }
    if (state.busy) {
      return const BackupOpResult.failure(
        BackupFailure(BackupErrorCode.unknown, '已有备份 / 恢复操作进行中'),
      );
    }
    state = state.copyWith(phase: BackupPhase.listing, clearError: true);
    try {
      final client = _createClient(config);
      final backups = await client.listBackups();
      state = state.copyWith(backups: backups);
      return BackupOpResult.success(backups);
    } on BackupException catch (error) {
      state = state.copyWith(
        lastError: BackupFailure(error.code, error.message),
      );
      return BackupOpResult.failure(BackupFailure(error.code, error.message));
    } catch (error) {
      AppLogger.error('列举备份失败', error);
      return const BackupOpResult.failure(
        BackupFailure(BackupErrorCode.unknown, '列举备份失败'),
      );
    } finally {
      state = state.copyWith(phase: BackupPhase.idle);
    }
  }

  /// 删除远端备份文件（FR-V20-03 / D-V20-02）：仅作用于 WebDAV 远端文件，
  /// 不涉及本地表情库；失败保留既有列表不做本地预删。
  Future<BackupOpResult<void>> deleteBackup(BackupListingEntry entry) async {
    final config = state.config;
    if (config == null || !config.isComplete) {
      return const BackupOpResult.failure(
        BackupFailure(BackupErrorCode.invalidConfig, '请先完成 WebDAV 配置'),
      );
    }
    if (state.busy) {
      return const BackupOpResult.failure(
        BackupFailure(BackupErrorCode.unknown, '已有备份 / 恢复操作进行中'),
      );
    }
    state = state.copyWith(phase: BackupPhase.deleting, clearError: true);
    try {
      final client = _createClient(config);
      await client.delete(entry.name);
      final remaining = state.backups
          .where((item) => item.name != entry.name)
          .toList();
      state = state.copyWith(backups: remaining);
      return const BackupOpResult.success(null);
    } on BackupException catch (error) {
      state = state.copyWith(
        lastError: BackupFailure(error.code, error.message),
      );
      return BackupOpResult.failure(BackupFailure(error.code, error.message));
    } catch (error) {
      AppLogger.error('删除备份失败', error);
      return const BackupOpResult.failure(
        BackupFailure(BackupErrorCode.unknown, '删除备份失败'),
      );
    } finally {
      state = state.copyWith(phase: BackupPhase.idle);
    }
  }

  /// 从备份恢复（FR-SYNC-05 / AC-SYNC-04）。
  ///
  /// [allowSkipAutoBackupOnCorruption] 为 true 时，若本地库存在损坏原图导致
  /// 自动备份失败，则经用户二次确认后跳过自动备份继续恢复。
  Future<BackupOpResult<RestoreOutcome>> startRestore(
    BackupListingEntry entry, {
    bool allowSkipAutoBackupOnCorruption = false,
  }) async {
    final config = state.config;
    if (config == null || !config.isComplete) {
      return const BackupOpResult.failure(
        BackupFailure(BackupErrorCode.invalidConfig, '请先完成 WebDAV 配置'),
      );
    }
    if (state.busy) {
      return const BackupOpResult.failure(
        BackupFailure(BackupErrorCode.unknown, '已有备份 / 恢复操作进行中'),
      );
    }
    _cancelRequested = false;
    state = state.copyWith(phase: BackupPhase.restoring, clearError: true);
    try {
      final result = await _restoreService.restore(
        config: config,
        remoteName: entry.name,
        allowSkipAutoBackupOnCorruption: allowSkipAutoBackupOnCorruption,
        onProgress: (stage, processed, total) {
          state = state.copyWith(
            restoreStage: stage,
            processed: processed,
            total: total,
          );
        },
        isCancelled: () => _cancelRequested,
      );
      if (result.isFailure) {
        state = state.copyWith(lastError: result.failure);
      }
      return result;
    } finally {
      state = state.copyWith(phase: BackupPhase.idle, restoreStage: null);
    }
  }

  /// 取消当前操作；恢复进入自动备份之后（[RestoreStage.backingUp] 及以后）
  /// 不可取消。
  void cancel() {
    if (state.phase == BackupPhase.backingUp) {
      _cancelRequested = true;
    } else if (state.phase == BackupPhase.restoring) {
      final stage = state.restoreStage;
      if (stage == RestoreStage.downloading || stage == RestoreStage.validating) {
        _cancelRequested = true;
      }
    }
  }
}
