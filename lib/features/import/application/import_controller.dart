import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/database_providers.dart';
import '../../../core/logging/app_logger.dart';
import '../../../core/storage/storage_providers.dart';
import '../../../platform/file_picker_service.dart';
import '../domain/cancel_token.dart';
import '../domain/import_models.dart';
import '../domain/import_source.dart';
import 'import_job.dart';
import 'import_pipeline.dart';
import 'import_scanner.dart';
import 'thumbnail_queue.dart';

/// 未设置的 copyWith 哨兵（区分「保持」与「置空」）。
const Object _unset = Object();

/// 控制器聚合后的全局导入状态（UI 的唯一数据源，设计 §6.2）。
@immutable
class ImportState {
  const ImportState({
    required this.phase,
    this.source,
    this.options = const ImportOptions(),
    this.scan,
    this.progress,
    this.result,
    this.scanError,
  });

  const ImportState.idle()
    : phase = ImportPhase.idle,
      source = null,
      options = const ImportOptions(),
      scan = null,
      progress = null,
      result = null,
      scanError = null;

  final ImportPhase phase;
  final ImportSource? source;
  final ImportOptions options;
  final ImportScanResult? scan;
  final ImportProgress? progress;
  final ImportResult? result;

  /// 扫描失败信息（phase 回到 idle 时展示）。
  final String? scanError;

  ImportState copyWith({
    ImportPhase? phase,
    Object? source = _unset,
    ImportOptions? options,
    Object? scan = _unset,
    Object? progress = _unset,
    Object? result = _unset,
    Object? scanError = _unset,
  }) {
    return ImportState(
      phase: phase ?? this.phase,
      source: identical(source, _unset) ? this.source : source as ImportSource?,
      options: options ?? this.options,
      scan: identical(scan, _unset) ? this.scan : scan as ImportScanResult?,
      progress: identical(progress, _unset)
          ? this.progress
          : progress as ImportProgress?,
      result: identical(result, _unset) ? this.result : result as ImportResult?,
      scanError: identical(scanError, _unset)
          ? this.scanError
          : scanError as String?,
    );
  }
}

/// 全局单任务导入控制器（D-I07：任务进行中再次触发导入时不新建任务）。
class ImportController extends Notifier<ImportState> {
  CancelToken? _activeCancel;

  @override
  ImportState build() => const ImportState.idle();

  /// 扫描或导入进行中。
  bool get isBusy =>
      state.phase == ImportPhase.scanning ||
      state.phase == ImportPhase.importing;

  /// 选择目录并扫描；忙时直接返回 false（由 UI 打开当前进度）。
  /// 返回是否真的选中了来源（用户取消选择器时返回 false）。
  Future<bool> chooseFolder() async {
    if (isBusy) {
      return false;
    }
    final picker = ref.read(filePickerServiceProvider);
    final path = await picker.pickDirectory();
    if (path == null) {
      return false;
    }
    await _scan(ImportSource.directory(path));
    return true;
  }

  /// 选择文件并扫描；忙时直接返回 false。
  Future<bool> chooseFiles() async {
    if (isBusy) {
      return false;
    }
    final picker = ref.read(filePickerServiceProvider);
    final paths = await picker.pickFiles();
    if (paths.isEmpty) {
      return false;
    }
    await _scan(ImportSource.files(paths));
    return true;
  }

  /// 切换递归开关并重扫（仅目录来源、确认阶段有效）。
  Future<void> setIncludeSubdirectories(bool value) async {
    final source = state.source;
    if (state.phase != ImportPhase.confirming ||
        source == null ||
        !source.isDirectory) {
      return;
    }
    state = state.copyWith(
      options: ImportOptions(includeSubdirectories: value),
    );
    await _scan(source);
  }

  /// 开始导入（以确认页的扫描结果为准，不重扫）。
  Future<void> start() async {
    final scan = state.scan;
    if (scan == null || state.phase != ImportPhase.confirming) {
      return;
    }
    final job = ref.read(importJobProvider);
    final cancel = CancelToken();
    _activeCancel = cancel;
    state = state.copyWith(phase: ImportPhase.importing, progress: null);
    try {
      final result = await job.run(
        scan,
        cancel: cancel,
        onProgress: (progress) =>
            state = state.copyWith(progress: progress),
      );
      state = state.copyWith(phase: ImportPhase.finished, result: result);
    } catch (error, stackTrace) {
      // 任务层已兜底单文件异常；此处只处理不可预见的整体失败。
      AppLogger.error('导入任务异常终止', error, stackTrace);
      state = state.copyWith(
        phase: ImportPhase.finished,
        result: ImportResult(
          status: ImportStatus.aborted,
          total: scan.candidates.length,
          succeeded: 0,
          skipped: 0,
          failures: const [],
        ),
      );
    }
  }

  /// 取消当前任务；幂等（任务已在结束时调用无副作用）。
  void cancel() {
    _activeCancel?.cancel();
  }

  /// 重试可重试的失败项；计数就地更新。
  Future<void> retryFailed() async {
    final result = state.result;
    if (result == null ||
        state.phase != ImportPhase.finished ||
        result.retryableCount == 0) {
      return;
    }
    final job = ref.read(importJobProvider);
    final cancel = CancelToken();
    _activeCancel = cancel;
    state = state.copyWith(phase: ImportPhase.importing, progress: null);
    final retried = await job.retryFailed(
      cancel: cancel,
      onProgress: (progress) =>
          state = state.copyWith(progress: progress),
    );
    state = state.copyWith(phase: ImportPhase.finished, result: retried);
  }

  /// 重置为初始状态；忙时忽略（关闭向导 = 最小化，不取消，D-P03）。
  void dismiss() {
    if (isBusy) {
      return;
    }
    _activeCancel = null;
    state = const ImportState.idle();
  }

  Future<void> _scan(ImportSource source) async {
    final scanner = ref.read(importScannerProvider);
    final cancel = CancelToken();
    _activeCancel = cancel;
    state = state.copyWith(
      phase: ImportPhase.scanning,
      source: source,
      scanError: null,
    );
    try {
      final scanResult = await scanner.scan(
        source,
        state.options,
        cancel,
      );
      if (cancel.isCanceled) {
        state = const ImportState.idle();
        return;
      }
      state = state.copyWith(
        phase: ImportPhase.confirming,
        scan: scanResult,
      );
    } on ImportCanceledException {
      state = const ImportState.idle();
    } catch (error, stackTrace) {
      AppLogger.error('扫描失败: $source', error, stackTrace);
      state = state.copyWith(
        phase: ImportPhase.idle,
        scanError: '扫描失败：$error',
      );
    }
  }
}

final importScannerProvider = Provider<ImportScanner>(
  (ref) => const ImportScanner(),
);

final importPipelineProvider = Provider<ImportPipeline>((ref) {
  return ImportPipeline(
    dao: ref.watch(memeDaoProvider),
    storage: ref.watch(memeStorageProvider),
    now: DateTime.now,
  );
});

final importJobProvider = Provider<ImportJob>((ref) {
  // 每张成功入库后入队缩略图（单并发，与导入并行，导入结果不等待）。
  final queue = ref.watch(thumbnailQueueProvider);
  return ImportJob(
    pipeline: ref.watch(importPipelineProvider),
    onImported: (meme) async => queue.enqueue(meme),
  );
});

final importControllerProvider =
    NotifierProvider<ImportController, ImportState>(ImportController.new);
