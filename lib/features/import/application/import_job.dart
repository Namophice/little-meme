import 'dart:async';

import '../../../core/db/app_database.dart' show Meme;
import '../../../core/logging/app_logger.dart';
import '../domain/cancel_token.dart';
import '../domain/import_models.dart';
import 'import_pipeline.dart';

/// 连续 [ImportFailureCode.diskFull] 达到该次数后中止任务（设计 §7.4）。
const int _maxConsecutiveDiskFull = 3;

/// 进度事件最小间隔（≤ 10 次/秒，设计 §6.3）。
const Duration _progressThrottle = Duration(milliseconds: 100);

/// 单文件在任务中的累计状态。
enum _ItemState { pending, succeeded, skipped, failed }

class _ImportItem {
  _ImportItem(this.candidate);

  final ImportCandidate candidate;
  _ItemState state = _ItemState.pending;
  ImportFailureCode? failureCode;
}

/// 任务编排（设计 §6.2，契约 D-P02：`Future + onProgress`）。
///
/// - 2 个 worker 并发（可调）；进度节流 ≤ 10 次/秒。
/// - 按 `sourcePath` 记录最终状态，重试时就地更新、不重复计数。
/// - `dbError` 立即中止取新任务；`diskFull` 连续 3 次中止；已完成项保留。
class ImportJob {
  ImportJob({
    required this.pipeline,
    this.workerCount = 2,
    this.onImported,
  });

  final ImportProcessor pipeline;
  final int workerCount;

  /// 单文件成功入库后回调（缩略图入队）；由宿主注入。
  final Future<void> Function(Meme meme)? onImported;

  final Map<String, _ImportItem> _items = {};
  int _total = 0;

  /// 用扫描结果启动导入；会重置此前的累计状态。
  Future<ImportResult> run(
    ImportScanResult scanResult, {
    required CancelToken cancel,
    void Function(ImportProgress progress)? onProgress,
  }) {
    _items.clear();
    for (final candidate in scanResult.candidates) {
      // 以 sourcePath 去重，同一路径重复选入只处理一次。
      _items[candidate.sourcePath] = _ImportItem(candidate);
    }
    _total = scanResult.candidates.length;
    return _execute(cancel: cancel, onProgress: onProgress);
  }

  /// 只重试可重试的失败项；成功 / 跳过项保留，计数就地更新。
  Future<ImportResult> retryFailed({
    required CancelToken cancel,
    void Function(ImportProgress progress)? onProgress,
  }) {
    for (final item in _items.values) {
      final code = item.failureCode;
      if (item.state == _ItemState.failed && code != null && code.isRetryable) {
        item.state = _ItemState.pending;
        item.failureCode = null;
      }
    }
    return _execute(cancel: cancel, onProgress: onProgress);
  }

  Future<ImportResult> _execute({
    required CancelToken cancel,
    required void Function(ImportProgress progress)? onProgress,
  }) async {
    final pending = _items.values
        .where((item) => item.state == _ItemState.pending)
        .toList(growable: false);
    var nextIndex = 0;
    var abortRequested = false;
    var consecutiveDiskFull = 0;
    var currentName = '';
    DateTime lastEmit = DateTime.fromMillisecondsSinceEpoch(0);

    void emit() {
      if (onProgress == null) {
        return;
      }
      final now = DateTime.now();
      if (now.difference(lastEmit) < _progressThrottle) {
        return;
      }
      lastEmit = now;
      onProgress(_snapshot(currentName));
    }

    Future<void> worker() async {
      while (true) {
        // 取消 / 中止后停止取新任务；在途项由流水线在单文件边界收尾。
        if (cancel.isCanceled || abortRequested) {
          return;
        }
        final index = nextIndex;
        nextIndex += 1;
        if (index >= pending.length) {
          return;
        }

        final item = pending[index];
        currentName = item.candidate.displayName;
        ImportItemResult result;
        try {
          result = await pipeline.process(
            item.candidate,
            cancel: cancel,
            onImported: onImported,
          );
        } on ImportCanceledException {
          cancel.cancel();
          return;
        } catch (error, stackTrace) {
          AppLogger.error('导入单文件失败: ${item.candidate.sourcePath}', error, stackTrace);
          result = const ImportItemResult.failed(ImportFailureCode.unknown);
        }

        switch (result.status) {
          case ImportItemStatus.succeeded:
            item.state = _ItemState.succeeded;
          case ImportItemStatus.skipped:
            item.state = _ItemState.skipped;
          case ImportItemStatus.failed:
            item.state = _ItemState.failed;
            item.failureCode = result.failureCode;
        }
        emit();

        final code = result.failureCode;
        if (code == ImportFailureCode.dbError) {
          abortRequested = true;
          return;
        }
        if (code == ImportFailureCode.diskFull) {
          consecutiveDiskFull += 1;
          if (consecutiveDiskFull >= _maxConsecutiveDiskFull) {
            abortRequested = true;
            return;
          }
        } else {
          consecutiveDiskFull = 0;
        }
      }
    }

    final count = workerCount.clamp(1, 8);
    await Future.wait(List.generate(count, (_) => worker()));

    final status = cancel.isCanceled
        ? ImportStatus.canceled
        : abortRequested
        ? ImportStatus.aborted
        : ImportStatus.completed;

    // 结束时强制补发一次最终进度（节流窗口内可能被吞）。
    final result = _aggregate(status);
    onProgress?.call(_snapshot(currentName));
    return result;
  }

  int get _succeededCount => _items.values
      .where((item) => item.state == _ItemState.succeeded)
      .length;

  int get _skippedCount => _items.values
      .where((item) => item.state == _ItemState.skipped)
      .length;

  int get _failedCount => _items.values
      .where((item) => item.state == _ItemState.failed)
      .length;

  ImportProgress _snapshot(String currentName) => ImportProgress(
    processed: _succeededCount + _skippedCount + _failedCount,
    total: _total,
    succeeded: _succeededCount,
    skipped: _skippedCount,
    failed: _failedCount,
    currentName: currentName.isEmpty ? null : currentName,
  );

  ImportResult _aggregate(ImportStatus status) {
    final failures = _items.values
        .where((item) => item.state == _ItemState.failed)
        .map(
          (item) => ImportFailure(
            sourcePath: item.candidate.sourcePath,
            displayName: item.candidate.displayName,
            code: item.failureCode!,
          ),
        )
        .toList(growable: false);
    return ImportResult(
      status: status,
      total: _total,
      succeeded: _succeededCount,
      skipped: _skippedCount,
      failures: failures,
    );
  }
}
