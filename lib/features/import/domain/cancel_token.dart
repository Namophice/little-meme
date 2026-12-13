/// 任务被取消时抛出。
class ImportCanceledException implements Exception {
  const ImportCanceledException();

  @override
  String toString() => 'ImportCanceledException';
}

/// 协作式取消令牌；同一任务内共享，跨阶段传递。
class CancelToken {
  bool _canceled = false;

  bool get isCanceled => _canceled;

  /// 幂等；已完成后调用无副作用。
  void cancel() {
    _canceled = true;
  }

  /// 已取消时抛出 [ImportCanceledException]，供扫描 / 流水线检查点调用。
  void throwIfCanceled() {
    if (_canceled) {
      throw const ImportCanceledException();
    }
  }
}
