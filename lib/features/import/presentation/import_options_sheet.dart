import 'package:material_ui/material_ui.dart';

import '../../../app/l10n/generated/app_localizations.dart';

enum ImportSource { folder, files }

/// 导入入口占位。实际流水线在 M2 接入。
Future<ImportSource?> showImportOptionsSheet(BuildContext context) {
  final l10n = AppLocalizations.of(context);

  return showModalBottomSheet<ImportSource>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  l10n.importTitle,
                  style: Theme.of(sheetContext).textTheme.titleLarge,
                ),
              ),
              const SizedBox(height: 8),
              ListTile(
                leading: const Icon(Icons.folder_open_outlined),
                title: Text(l10n.importFromFolder),
                subtitle: Text(l10n.importFromFolderHint),
                onTap: () =>
                    Navigator.of(sheetContext).pop(ImportSource.folder),
              ),
              ListTile(
                leading: const Icon(Icons.upload_file_outlined),
                title: Text(l10n.importFromFiles),
                subtitle: Text(l10n.importFromFilesHint),
                onTap: () => Navigator.of(sheetContext).pop(ImportSource.files),
              ),
            ],
          ),
        ),
      );
    },
  );
}
