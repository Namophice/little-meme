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
        final labels = [
            for (final preset in ThemePreset.values)
                themePresetName(l10n, preset),
        ];
        final labelStyle = AppTextStyle.caption2.of(context);
        // 8 套主题色单行等分铺满容器可用宽度，桌面与移动统一（D-V20-01 / FR-V20-02）。
        return LayoutBuilder(
            builder: (context, constraints) {
                final optionWidth =
                    constraints.maxWidth / ThemePreset.values.length;
                final innerLabelWidth = (optionWidth - 4).clamp(
                    12.0,
                    double.infinity,
                );
                // 按当前语言与实际列宽测量 8 个标签的最大行高，确保同行等高对齐且无多余纵向留白。
                final uniformLabelHeight = _measureMaxLabelHeight(
                    context,
                    labels: labels,
                    maxWidth: innerLabelWidth,
                    style: labelStyle,
                );
                return Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                        for (var index = 0; index < ThemePreset.values.length; index++)
                            Expanded(
                                child: _ThemeColorOption(
                                    preset: ThemePreset.values[index],
                                    label: labels[index],
                                    labelStyle: labelStyle,
                                    labelMinHeight: uniformLabelHeight,
                                    selected:
                                        ThemePreset.values[index].id == selectedId,
                                    onTap: () => ref
                                        .read(settingsControllerProvider.notifier)
                                        .setThemeColor(
                                            ThemePreset.values[index].id,
                                        ),
                                ),
                            ),
                    ],
                );
            },
        );
    }
}

/// 测量一组标签在给定宽度下（最多两行）的最大渲染高度，保证各选项垂直尺寸一致。
double _measureMaxLabelHeight(
    BuildContext context, {
    required List<String> labels,
    required double maxWidth,
    required TextStyle style,
}) {
    var maxHeight = 0.0;
    final textDirection = Directionality.of(context);
    final textScaler = MediaQuery.textScalerOf(context);
    for (final text in labels) {
        final painter = TextPainter(
            text: TextSpan(text: text, style: style),
            maxLines: 2,
            textDirection: textDirection,
            textScaler: textScaler,
        )..layout(maxWidth: maxWidth);
        if (painter.height > maxHeight) {
            maxHeight = painter.height;
        }
        painter.dispose();
    }
    return maxHeight;
}

class _ThemeColorOption extends StatelessWidget {
    const _ThemeColorOption({
        required this.preset,
        required this.label,
        required this.labelStyle,
        required this.labelMinHeight,
        required this.selected,
        required this.onTap,
    });

    final ThemePreset preset;
    final String label;
    final TextStyle labelStyle;
    final double labelMinHeight;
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
            child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: PressRegion(
                    onTap: onTap,
                    shape: AppShape.all(12),
                    overlay: PressRegion.pressOverlay,
                    child: LayoutBuilder(
                        builder: (context, constraints) {
                            final columnWidth = constraints.maxWidth;
                            // 色块随列宽自适应缩放，下限 24 dp、上限 44 dp，避免窄屏溢出（R-V20-01）。
                            final swatchDiameter = (columnWidth - 8).clamp(24.0, 44.0);
                            final checkSize = (swatchDiameter * 0.56).clamp(12.0, 22.0);
                            return Padding(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 2,
                                    vertical: 4,
                                ),
                                child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                        Container(
                                            width: swatchDiameter,
                                            height: swatchDiameter,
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
                                                    size: checkSize,
                                                    color: checkColor,
                                                )
                                                : null,
                                        ),
                                        const SizedBox(height: 6),
                                        SizedBox(
                                            width: double.infinity,
                                            child: ConstrainedBox(
                                                constraints: BoxConstraints(
                                                    minHeight: labelMinHeight,
                                                ),
                                                child: Center(
                                                    child: Text(
                                                        label,
                                                        maxLines: 2,
                                                        overflow: TextOverflow.ellipsis,
                                                        textAlign: TextAlign.center,
                                                        style: labelStyle,
                                                    ),
                                                ),
                                            ),
                                        ),
                                    ],
                                ),
                            );
                        },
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
        _ => l10n.themeColorSky,
    };
}
