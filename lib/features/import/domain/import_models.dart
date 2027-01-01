import '../../../core/db/app_database.dart' show Meme;

/// 以「仅搜索缓存」身份入库时的缓存键与时间（I49 / D-I49-01 / DM-I49-02）。
///
/// 非 null 时导入流水线把新记录直接写成缓存行（`record_source` =
/// `search_cache`），该记录不进本地图库可见集；缓存落库路径必须传入本标记，
/// 否则新记录会以「用户导入」身份短暂出现在网格中。
class ImportCacheMark {
  const ImportCacheMark({
    required this.marketId,
    required this.sourceUrl,
    required this.lastUsedAtMs,
  });

  /// 缓存来源市场标识（如 `doutula`）。
  final String marketId;

  /// 缓存图片的原图地址。
  final String sourceUrl;

  /// 缓存最近使用时间（UTC epoch millis）。
  final int lastUsedAtMs;
}

/// 导入任务的状态机阶段。
enum ImportPhase {
  idle,
  scanning,
  confirming,
  importing,
  finished,

  /// 扫描期间确认取消后的终态结果态（D-PDG-02 / D-PDG-03）。
  scanCanceled,
}

/// 单个待导入文件的候选信息（扫描阶段产出，不读内容）。
class ImportCandidate {
  const ImportCandidate({
    required this.sourcePath,
    required this.displayName,
    required this.byteSize,
  });

  /// 源文件绝对路径。
  final String sourcePath;

  /// 文件名，用于 UI 与日志。
  final String displayName;

  final int byteSize;
}

/// 扫描阶段的非阻断问题（如子目录无权限）。
class ScanWarning {
  const ScanWarning(this.message);

  final String message;
}

/// 扫描结果：确认页展示并作为导入任务的输入。
class ImportScanResult {
  const ImportScanResult({
    required this.candidates,
    this.warnings = const [],
  });

  final List<ImportCandidate> candidates;
  final List<ScanWarning> warnings;

  int get totalBytes =>
      candidates.fold(0, (sum, candidate) => sum + candidate.byteSize);

  bool get isEmpty => candidates.isEmpty;
}

/// 扫描进度（条目数不确定，UI 显示不确定进度条）。
class ScanProgress {
  const ScanProgress({required this.scannedCount, this.currentName});

  final int scannedCount;
  final String? currentName;
}

/// 导入失败错误码（设计 §6.4）；文案走 ARB，码值稳定供测试与日志。
enum ImportFailureCode {
  unsupportedFormat(false),
  corruptedFile(false),
  tooLarge(false),
  permissionDenied(true),
  notFound(true),
  sourceChanged(true),
  diskFull(true),
  dbError(true),
  unknown(true);

  const ImportFailureCode(this.retryable);

  final bool retryable;

  bool get isRetryable => retryable;
}

/// 单个失败项；只保留文件名与错误码，原始异常写日志。
class ImportFailure {
  const ImportFailure({
    required this.sourcePath,
    required this.displayName,
    required this.code,
  });

  final String sourcePath;
  final String displayName;
  final ImportFailureCode code;
}

/// 单文件流水线的处理结果。
enum ImportItemStatus { succeeded, skipped, failed }

class ImportItemResult {
  const ImportItemResult.succeeded({this.meme})
    : status = ImportItemStatus.succeeded,
      failureCode = null;

  const ImportItemResult.skipped({this.meme})
    : status = ImportItemStatus.skipped,
      failureCode = null;

  const ImportItemResult.failed(this.failureCode)
    : status = ImportItemStatus.failed,
      meme = null;

  final ImportItemStatus status;
  final ImportFailureCode? failureCode;

  /// 入库后或哈希查重命中的本地表情记录（D-OS-14）；失败时恒为 null。
  final Meme? meme;
}

/// 导入进度（设计 §6.3；≤ 10 次/秒节流由任务层负责）。
class ImportProgress {
  const ImportProgress({
    required this.processed,
    required this.total,
    required this.succeeded,
    required this.skipped,
    required this.failed,
    this.currentName,
  });

  /// 已定局（成功 / 跳过 / 失败）的数量。
  final int processed;
  final int total;
  final int succeeded;
  final int skipped;
  final int failed;

  /// 正在处理的文件名，用于 UI 展示。
  final String? currentName;

  /// 0..1；total 为 0 时返回 null（不确定进度）。
  double? get ratio => total == 0 ? null : processed / total;
}

/// 任务结束状态：完成 / 取消 / 中止（设计 §6.3，以 status 区分）。
enum ImportStatus { completed, canceled, aborted }

/// 一次任务（含重试）的最终累计结果。
class ImportResult {
  const ImportResult({
    required this.status,
    required this.total,
    required this.succeeded,
    required this.skipped,
    required this.failures,
  });

  final ImportStatus status;
  final int total;
  final int succeeded;
  final int skipped;

  /// 剩余失败项（重试后就地更新）。
  final List<ImportFailure> failures;

  int get failed => failures.length;

  bool get hasFailures => failures.isNotEmpty;

  /// 可重试的失败项数量。
  int get retryableCount =>
      failures.where((failure) => failure.code.isRetryable).length;
}
