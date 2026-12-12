import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../../app/l10n/generated/app_localizations.dart';
import '../../../app/theme/theme_preset.dart';
import '../application/settings_controller.dart';

class ThemeColorPicker extends ConsumerWidget {
    const ThemeColorPicker({super.key});

    @override
    Widget build(BuildContext context, WidgetRef ref) {
        final l10n = AppLocalizations.of(context);
        final selectedId = ref.watch(
            settingsControllerProvider.select(
                (settings) => settings.themeColorId,
            ),
        );
        return Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
                for (final preset in ThemePreset.values)
                    _ThemeColorOption(
                        preset: preset,
                        label: themePresetName(l10n, preset),
                        selected: preset.id == selectedId,
                        onTap: () => ref
                            .read(settingsControllerProvider.notifier)
                            .setThemeColor(preset.id),
                    ),
            ],
        );
    }
}

class _ThemeColorOption extends StatelessWidget {
    const _ThemeColorOption({
        required this.preset,
        required this.label,
        required this.selected,
        required this.onTap,
    });

    final ThemePreset preset;
    final String label;
    final bool selected;
    final VoidCallback onTap;

    @override
    Widget build(BuildContext context) {
        final scheme = Theme.of(context).colorScheme;
        final luminance = preset.seedColor.computeLuminance();
        final whiteContrast = 1.05 / (luminance + 0.05);
        final blackContrast = (luminance + 0.05) / 0.05;
        final checkColor = whiteContrast >= blackContrast
            ? const Color(0xFFFFFFFF)
            : const Color(0xFF000000);
        return Semantics(
            button: true,
            selected: selected,
            label: label,
            child: PressRegion(
                onTap: onTap,
                shape: AppShape.all(12),
                overlay: PressRegion.pressOverlay,
                child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                            Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                    color: preset.seedColor,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                        color: selected
                                            ? scheme.primary
                                            : scheme.outlineVariant,
                                        width: selected ? 3 : 1,
                                    ),
                                ),
                                child: selected
                                    ? GlyphIcon(
                                        Glyphs.check,
                                        color: checkColor,
                                    )
                                    : null,
                            ),
                            const SizedBox(height: 6),
                            SizedBox(
                                width: 64,
                                child: Text(
                                    label,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                    style: AppTextStyle.caption2.of(context),
                                ),
                            ),
                        ],
                    ),
                ),
            ),
        );
    }
}

String themePresetName(AppLocalizations l10n, ThemePreset preset) {
    return switch (preset.nameKey) {
        'themeColorWarmOrange' => l10n.themeColorWarmOrange,
        'themeColorSakura' => l10n.themeColorSakura,
        'themeColorBerry' => l10n.themeColorBerry,
        'themeColorAmber' => l10n.themeColorAmber,
        'themeColorMint' => l10n.themeColorMint,
        'themeColorSky' => l10n.themeColorSky,
        'themeColorIris' => l10n.themeColorIris,
        'themeColorGraphite' => l10n.themeColorGraphite,
        _ => l10n.themeColorWarmOrange,
    };
}
