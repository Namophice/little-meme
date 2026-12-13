import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../../../app/l10n/generated/app_localizations.dart';
import '../domain/import_models.dart';

/// 导入进度视图（纯状态注入；关闭 = 最小化，不取消，D-P03）。
class ImportProgressView extends StatelessWidget {
  const ImportProgressView({
    super.key,
    required this.progress,
    required this.onCancel,
    required this.onMinimize,
  });

  final ImportProgress? progress;
  final VoidCallback onCancel;
  final VoidCallback onMinimize;

  /// 取消前需要二次确认（设计 §7.4）。
  Future<void> _confirmCancel(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showFloatingDialog<bool>(
      context: context,
      child: AlertDialog(
        title: l10n.importCancelConfirmTitle,
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.importCancel),
          ),
        ],
        child: Text(l10n.importCancelConfirmBody),
      ),
    );
    if (confirmed == true) {
      onCancel();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final progress = this.progress;
    final textStyle = AppTextStyle.body.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LinearProgressIndicator(value: progress?.ratio),
          const SizedBox(height: 16),
          if (progress != null) ...[
            Text(l10n.importProgressCount(progress.processed, progress.total), style: textStyle),
            const SizedBox(height: 4),
            Text(
              l10n.importProgressDetail(
                progress.succeeded,
                progress.skipped,
                progress.failed,
              ),
              style: AppTextStyle.footnote.of(context),
            ),
          ],
          if (progress?.currentName != null) ...[
            const SizedBox(height: 8),
            Text(
              progress!.currentName!,
              style: AppTextStyle.footnote.of(context),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: onMinimize,
                child: Text(l10n.importBackground),
              ),
              const SizedBox(width: 12),
              OutlinedButton(
                onPressed: () => _confirmCancel(context),
                child: Text(l10n.importCancel),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
