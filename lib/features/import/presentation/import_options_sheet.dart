import 'package:flutter/foundation.dart' show defaultTargetPlatform, TargetPlatform;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../../app/l10n/generated/app_localizations.dart';
import '../domain/import_source.dart';

/// 来源选择弹层；返回用户选择的种类（路径随后由选择器获取）。
///
/// Android 仅多选文件（D-035），目录项隐藏。
Future<ImportSourceKind?> showImportOptionsSheet(BuildContext context) {
  return showFormSheet<ImportSourceKind>(
    context: context,
    builder: (sheetContext) {
      final l10n = AppLocalizations.of(sheetContext);
      final isAndroid = defaultTargetPlatform == TargetPlatform.android;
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
            if (!isAndroid) ...[
              Card(
                onPressed: () =>
                    Navigator.of(sheetContext).pop(ImportSourceKind.folder),
                padding: EdgeInsets.zero,
                child: ListRow(
                  leading: const GlyphIcon(Glyphs.paste),
                  title: Text(l10n.importFromFolder),
                  subtitle: Text(l10n.importFromFolderHint),
                ),
              ),
              const SizedBox(height: 8),
            ],
            Card(
              onPressed: () =>
                  Navigator.of(sheetContext).pop(ImportSourceKind.files),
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
