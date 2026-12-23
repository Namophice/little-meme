import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../../../app/l10n/generated/app_localizations.dart';
import '../domain/import_models.dart';

/// 确认导入视图（D-UX08 信息精简 + 按钮双排；D-UX11 高度自适应）。
///
/// 无 title、无来源路径；信息区仅「已选 N 个文件 + 总大小」两行居中；
/// 目录流程「包含子目录」开关在信息区下方；按钮上下双排、铺满内容区。
class ImportConfirmView extends StatelessWidget {
  const ImportConfirmView({
    super.key,
    required this.scan,
    required this.isDirectory,
    required this.includeSubdirectories,
    required this.onStart,
    required this.onReselect,
    required this.onIncludeSubdirectoriesChanged,
  });

  final ImportScanResult scan;
  final bool isDirectory;
  final bool includeSubdirectories;
  final VoidCallback onStart;
  final VoidCallback onReselect;
  final ValueChanged<bool> onIncludeSubdirectoriesChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    if (scan.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.importNoImagesTitle,
              style: AppTextStyle.headline.of(context),
            ),
            const SizedBox(height: 8),
            Text(l10n.importNoImagesBody, style: AppTextStyle.body.of(context)),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: onReselect,
              child: Text(l10n.importReselect),
            ),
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
          // 内容区：溢出时滚动，按钮区固定可见（D-UX11）。
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildInfo(context, l10n),
                  if (scan.warnings.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      l10n.importScanWarnings(scan.warnings.length),
                      style: AppTextStyle.footnote.of(context),
                      textAlign: TextAlign.center,
                    ),
                  ],
                  if (isDirectory) ...[
                    const SizedBox(height: 12),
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
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          OutlinedButton(
            onPressed: onReselect,
            child: Text(l10n.importReselect),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: onStart,
            child: Text(l10n.importStart),
          ),
        ],
      ),
    );
  }

  /// 信息区：两行居中（已选文件数 + 总大小）。
  Widget _buildInfo(BuildContext context, AppLocalizations l10n) {
    final textStyle = AppTextStyle.body.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.importFileCount(scan.candidates.length),
          style: textStyle,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 4),
        Text(
          l10n.importTotalSize(_formatBytes(scan.totalBytes)),
          style: AppTextStyle.footnote.of(context),
          textAlign: TextAlign.center,
        ),
      ],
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
