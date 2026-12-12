import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/fonts/font_app_providers.dart';
import '../../../app/l10n/generated/app_localizations.dart';
import '../../../core/fonts/font_family_info.dart';
import 'font_picker_panel.dart';

/// “选择字体”对话框（设置页入口，FR-F08）。
class FontPickerDialog extends ConsumerStatefulWidget {
  const FontPickerDialog({super.key});

  @override
  ConsumerState<FontPickerDialog> createState() => _FontPickerDialogState();
}

class _FontPickerDialogState extends ConsumerState<FontPickerDialog> {
  FontFamilyInfo? _selected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final active = ref.watch(activeFontControllerProvider).preference;
    final catalog = ref.watch(fontCatalogProvider);
    final activeItem = catalog.findBy(
      source: active.source,
      family: active.family,
    );
    final confirmItem = _selected ?? activeItem;

    return AlertDialog(
      title: Text(l10n.fontPickerTitle),
      content: SizedBox(
        width: 480,
        height: 560,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.fontPickerSubtitle,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            Expanded(
              child: FontPickerPanel(
                onSelectionChanged: (info) => setState(() => _selected = info),
                initialPreference: active,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          onPressed: confirmItem == null
              ? null
              : () => Navigator.of(context).pop(confirmItem),
          child: Text(l10n.fontUseThisFont),
        ),
      ],
    );
  }
}
