import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../../../app/l10n/generated/app_localizations.dart';
import '../domain/import_models.dart';

/// 确认导入视图：展示扫描结果，用户确认后启动（纯状态注入）。
class ImportConfirmView extends StatelessWidget {
  const ImportConfirmView({
    super.key,
    required this.scan,
    required this.sourceLabel,
    required this.isDirectory,
    required this.includeSubdirectories,
    required this.onStart,
    required this.onReselect,
    required this.onIncludeSubdirectoriesChanged,
  });

  final ImportScanResult scan;
  final String sourceLabel;
  final bool isDirectory;
  final bool includeSubdirectories;
  final VoidCallback onStart;
  final VoidCallback onReselect;
  final ValueChanged<bool> onIncludeSubdirectoriesChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textStyle = AppTextStyle.body.of(context);

    if (scan.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.importNoImagesTitle, style: AppTextStyle.headline.of(context)),
            const SizedBox(height: 8),
            Text(l10n.importNoImagesBody, style: textStyle),
            const SizedBox(height: 24),
            FilledButton(onPressed: onReselect, child: Text(l10n.importReselect)),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.importConfirmPath(sourceLabel),
            style: AppTextStyle.footnote.of(context),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 16),
          Card(
            padding: EdgeInsets.zero,
            child: ListRow(
              title: Text(l10n.importFileCount(scan.candidates.length)),
              subtitle: Text(l10n.importTotalSize(_formatBytes(scan.totalBytes))),
            ),
          ),
          if (scan.warnings.isNotEmpty) ...[
            const SizedBox(height: 8),
            Card(
              padding: EdgeInsets.zero,
              child: ListRow(
                title: Text(l10n.importScanWarnings(scan.warnings.length)),
              ),
            ),
          ],
          if (isDirectory) ...[
            const SizedBox(height: 8),
            Card(
              padding: EdgeInsets.zero,
              child: ListRow(
                title: Text(l10n.importIncludeSubfolders),
                trailing: Checkbox(
                  value: includeSubdirectories,
                  onChanged: (value) =>
                      onIncludeSubdirectoriesChanged(value ?? false),
                ),
              ),
            ),
          ],
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              OutlinedButton(
                onPressed: onReselect,
                child: Text(l10n.importReselect),
              ),
              const SizedBox(width: 12),
              FilledButton(
                onPressed: onStart,
                child: Text(l10n.importStart),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static String _formatBytes(int bytes) {
    if (bytes < 1024) {
      return '$bytes B';
    }
    final kb = bytes / 1024;
    if (kb < 1024) {
      return '${kb.toStringAsFixed(1)} KB';
    }
    final mb = kb / 1024;
    if (mb < 1024) {
      return '${mb.toStringAsFixed(1)} MB';
    }
    return '${(mb / 1024).toStringAsFixed(1)} GB';
  }
}
