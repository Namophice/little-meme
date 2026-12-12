import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../../app/l10n/generated/app_localizations.dart';

enum ImportSource { folder, files }

/// 导入入口占位。实际流水线在 M2 接入。
Future<ImportSource?> showImportOptionsSheet(BuildContext context) {
  return showFormSheet<ImportSource>(
    context: context,
    builder: (sheetContext) {
      final l10n = AppLocalizations.of(sheetContext);
      return PrismScaffold(
        bar: ScaffoldBar(
          isCompact: ScaffoldSurface.of(sheetContext).isCompact,
          listenable: kAlwaysDismissedAnimation,
          loading: const AlwaysStoppedAnimation<bool>(false),
          builder: (context) => AppBar(title: Text(l10n.importTitle)),
        ),
        body: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              onPressed: () =>
                  Navigator.of(sheetContext).pop(ImportSource.folder),
              padding: EdgeInsets.zero,
              child: ListRow(
                leading: const GlyphIcon(Glyphs.paste),
                title: Text(l10n.importFromFolder),
                subtitle: Text(l10n.importFromFolderHint),
              ),
            ),
            const SizedBox(height: 8),
            Card(
              onPressed: () => Navigator.of(sheetContext).pop(ImportSource.files),
              padding: EdgeInsets.zero,
              child: ListRow(
                leading: const GlyphIcon(Glyphs.copy),
                title: Text(l10n.importFromFiles),
                subtitle: Text(l10n.importFromFilesHint),
              ),
            ),
          ],
        ),
      );
    },
  );
}
