import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../../../app/l10n/generated/app_localizations.dart';
import '../domain/import_models.dart';

/// 失败项明细最多展示的行数（避免超大列表撑破弹层）。
const int _maxVisibleFailures = 5;

/// 错误码 → 用户文案的集中映射（设计 §6.4；码值稳定，文案走 ARB）。
String importFailureMessage(
  AppLocalizations l10n,
  ImportFailureCode code,
) {
  return switch (code) {
    ImportFailureCode.unsupportedFormat => l10n.importErrorUnsupportedFormat,
    ImportFailureCode.corruptedFile => l10n.importErrorCorruptedFile,
    ImportFailureCode.tooLarge => l10n.importErrorTooLarge,
    ImportFailureCode.permissionDenied => l10n.importErrorPermissionDenied,
    ImportFailureCode.notFound => l10n.importErrorNotFound,
    ImportFailureCode.sourceChanged => l10n.importErrorSourceChanged,
    ImportFailureCode.diskFull => l10n.importErrorDiskFull,
    ImportFailureCode.dbError => l10n.importErrorDbError,
    ImportFailureCode.unknown => l10n.importErrorUnknown,
  };
}

/// 导入结果视图（纯状态注入）。
class ImportResultView extends StatelessWidget {
  const ImportResultView({
    super.key,
    required this.result,
    required this.onRetry,
    required this.onViewLibrary,
    required this.onDone,
  });

  final ImportResult result;
  final VoidCallback onRetry;
  final VoidCallback onViewLibrary;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textStyle = AppTextStyle.body.of(context);
    final statusText = switch (result.status) {
      ImportStatus.completed => null,
      ImportStatus.canceled => l10n.importResultCanceled,
      ImportStatus.aborted => l10n.importResultAborted,
    };

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.importResultSummary(result.succeeded, result.skipped),
            style: AppTextStyle.headline.of(context),
          ),
          if (statusText != null) ...[
            const SizedBox(height: 8),
            Text(statusText, style: textStyle),
          ],
          if (result.hasFailures) ...[
            const SizedBox(height: 12),
            Text(
              l10n.importResultFailedCount(result.failed),
              style: AppTextStyle.footnote
                  .of(context)
                  .copyWith(color: Theme.of(context).colorScheme.error),
            ),
            const SizedBox(height: 8),
            ..._failureRows(context, l10n),
          ],
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (result.retryableCount > 0) ...[
                TextButton(
                  onPressed: onRetry,
                  child: Text(l10n.importRetryFailed(result.retryableCount)),
                ),
                const SizedBox(width: 12),
              ],
              OutlinedButton(
                onPressed: onViewLibrary,
                child: Text(l10n.importViewLibrary),
              ),
              const SizedBox(width: 12),
              FilledButton(
                onPressed: onDone,
                child: Text(l10n.importDone),
              ),
            ],
          ),
        ],
      ),
    );
  }

  List<Widget> _failureRows(BuildContext context, AppLocalizations l10n) {
    final visible = result.failures.take(_maxVisibleFailures).toList();
    final rows = <Widget>[
      for (final failure in visible)
        ListRow(
          title: Text(
            failure.displayName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Text(importFailureMessage(l10n, failure.code)),
        ),
    ];
    if (result.failures.length > _maxVisibleFailures) {
      rows.add(
        Text(
          l10n.importMoreFailures(result.failures.length - _maxVisibleFailures),
          style: AppTextStyle.footnote.of(context),
        ),
      );
    }
    return rows;
  }
}
