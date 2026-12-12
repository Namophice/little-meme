import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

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

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520, maxHeight: 560),
          child: SizedBox.expand(
            child: Surface(
              color: SurfaceLevel.floatingOf(
                Theme.of(context).colorScheme,
              ).colorOf(Theme.of(context).colorScheme),
              shape: AppShape.all(AppCorner.alert),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.fontPickerTitle,
                      style: AppTextStyle.title3.of(context),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.fontPickerSubtitle,
                      style: AppTextStyle.footnote.of(context),
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: FontPickerPanel(
                        onSelectionChanged: (info) =>
                            setState(() => _selected = info),
                        initialPreference: active,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: Text(l10n.commonCancel),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          onPressed: confirmItem == null
                              ? null
                              : () => Navigator.of(context).pop(confirmItem),
                          child: Text(l10n.fontUseThisFont),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
