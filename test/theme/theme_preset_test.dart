import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/app/theme/app_theme.dart';
import 'package:little_meme/app/theme/theme_preset.dart';
import 'package:little_meme/features/settings/domain/app_settings.dart';

void main() {
    group('ThemePreset', () {
        test('包含 8 个唯一 ID 且只有一个默认项', () {
            expect(ThemePreset.values, hasLength(8));
            expect(
                ThemePreset.values.map((preset) => preset.id).toSet(),
                hasLength(8),
            );
            expect(
                ThemePreset.values.where((preset) => preset.isDefault),
                hasLength(1),
            );
            expect(
                ThemePreset.defaultPreset.id,
                AppSettings.defaultThemeColorId,
            );
            // 默认预设取天青（D-V12/D-V14），与蓝白 Logo 同色系。
            expect(ThemePreset.defaultPreset, ThemePreset.sky);
            expect(
                AppSettings.supportedThemeColorIds,
                ThemePreset.values.map((preset) => preset.id).toSet(),
            );
        });

        test('未知或空 ID 回退到默认天青', () {
            expect(ThemePreset.byId('missing'), ThemePreset.defaultPreset);
            expect(ThemePreset.byId(null), ThemePreset.defaultPreset);
            expect(ThemePreset.byId('sky'), ThemePreset.sky);
        });

        test('全部预设的明暗主题满足关键文本与图标对比度', () {
            for (final preset in ThemePreset.values) {
                for (final dark in [false, true]) {
                    final theme = dark
                        ? AppTheme.dark(preset: preset)
                        : AppTheme.light(preset: preset);
                    final scheme = theme.colorScheme;
                    final context = '${preset.id}/${dark ? 'dark' : 'light'}';

                    expect(
                        contrastRatio(scheme.onSurface, scheme.surface),
                        greaterThanOrEqualTo(4.5),
                        reason: '正文对比度不足：$context',
                    );
                    expect(
                        contrastRatio(scheme.onPrimary, scheme.primary),
                        greaterThanOrEqualTo(4.5),
                        reason: '主色按钮文本对比度不足：$context',
                    );
                    expect(
                        contrastRatio(scheme.primary, scheme.surface),
                        greaterThanOrEqualTo(3.0),
                        reason: '主色图标对比度不足：$context',
                    );
                }
            }
        });
    });
}

double contrastRatio(Color first, Color second) {
    final firstLuminance = first.computeLuminance();
    final secondLuminance = second.computeLuminance();
    final lighter = firstLuminance > secondLuminance
        ? firstLuminance
        : secondLuminance;
    final darker = firstLuminance > secondLuminance
        ? secondLuminance
        : firstLuminance;
    return (lighter + 0.05) / (darker + 0.05);
}
