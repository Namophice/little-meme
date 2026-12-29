/// 备份 / 恢复错误分类（cloud-sync FR-SYNC-06 / R-SYNC-04）。
///
/// 数据层把可预期的失败（凭据缺失、认证失败、归档损坏、版本不兼容等）映射为
/// 这些分类；UI 据此选择文案。不可恢复错误仍直接抛出由上层兜底。
enum BackupErrorCode {
  /// 未完成 WebDAV 配置（地址 / 凭据 / 备份目录缺失或非法）。
  invalidConfig,

  /// WebDAV 服务地址非法。
  invalidAddress,

  /// 认证失败（401 / 403）。
  authFailed,

  /// 目标不存在（404）。
  notFound,

  /// 冲突（409，如目标已存在）。
  conflict,

  /// 请求体过大（413）。
  requestTooLarge,

  /// 远端存储不足（507）。
  insufficientStorage,

  /// 请求超时。
  timeout,

  /// DNS / 连接失败等网络错误。
  networkError,

  /// 归档损坏或不是合法 ZIP。
  invalidArchive,

  /// 归档不是本应用备份文件（format 不匹配）或 formatVersion 不受支持。
  unsupportedFormat,

  /// 备份的 schema 版本高于当前应用可处理版本。
  schemaTooNew,

  /// 归档内路径不安全（绝对路径 / `..` 穿越）。
  pathTraversal,

  /// manifest 记录唯一性被破坏（重复哈希 / 文件名 / 标签名）。
  duplicateEntry,

  /// 原图内容哈希与 manifest 记录不一致。
  hashMismatch,

  /// 备份时引用的原图文件在磁盘上缺失。
  missingSourceFile,

  /// 备份时引用的原图内容与数据库 / manifest 记录不一致（大小或哈希不符）。
  sourceFileCorrupted,

  /// 本地写入失败。
  writeFailed,

  /// 用户取消。
  cancelled,

  /// 未分类错误。
  unknown,
}

/// 携带分类错误码的异常，供数据层抛出、由服务层捕获转为 [BackupOpResult]。
class BackupException implements Exception {
  const BackupException(this.code, this.message);

  final BackupErrorCode code;
  final String message;

  @override
  String toString() => 'BackupException($code): $message';
}
