import '../../../app/l10n/generated/app_localizations.dart';
import '../domain/backup_error_code.dart';

/// 把备份 / 恢复分类错误码映射为本地化文案（cloud-sync FR-SYNC-06）。
String backupErrorText(AppLocalizations l10n, BackupErrorCode code) {
  return switch (code) {
    BackupErrorCode.invalidConfig => l10n.backupErrInvalidConfig,
    BackupErrorCode.invalidAddress => l10n.backupErrInvalidAddress,
    BackupErrorCode.authFailed => l10n.backupErrAuthFailed,
    BackupErrorCode.notFound => l10n.backupErrNotFound,
    BackupErrorCode.conflict => l10n.backupErrConflict,
    BackupErrorCode.requestTooLarge => l10n.backupErrRequestTooLarge,
    BackupErrorCode.insufficientStorage => l10n.backupErrInsufficientStorage,
    BackupErrorCode.timeout => l10n.backupErrTimeout,
    BackupErrorCode.networkError => l10n.backupErrNetwork,
    BackupErrorCode.invalidArchive => l10n.backupErrInvalidArchive,
    BackupErrorCode.unsupportedFormat => l10n.backupErrUnsupportedFormat,
    BackupErrorCode.schemaTooNew => l10n.backupErrSchemaTooNew,
    BackupErrorCode.pathTraversal => l10n.backupErrPathTraversal,
    BackupErrorCode.duplicateEntry => l10n.backupErrDuplicate,
    BackupErrorCode.hashMismatch => l10n.backupErrHashMismatch,
    BackupErrorCode.missingSourceFile => l10n.backupErrMissingFile,
    BackupErrorCode.sourceFileCorrupted => l10n.backupErrSourceFileCorrupted,
    BackupErrorCode.writeFailed => l10n.backupErrWriteFailed,
    BackupErrorCode.cancelled => l10n.backupErrCancelled,
    BackupErrorCode.unknown => l10n.backupErrUnknown,
  };
}
