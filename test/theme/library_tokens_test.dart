import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/app/theme/app_theme.dart';
import 'package:little_meme/app/theme/app_tokens.dart';
import 'package:little_meme/app/theme/theme_preset.dart';
import 'package:prism_ui/prism_ui.dart';

double _contrastRatio(Color first, Color second) =>
    AppTokens.contrastRatio(first, second);

void main() {
  group('AppTokens', () {
    test('8 预设 × 明暗：三档令牌均满足对比度下限（library-polish §2.6）', () {
      for (final preset in ThemePreset.values) {
        for (final dark in [false, true]) {
          final theme = dark
              ? AppTheme.dark(preset: preset)
              : AppTheme.light(preset: preset);
          final scheme = theme.colorScheme;
          final canvas = scheme.surfaceContainerLowest;
          final chipSurface = SurfaceLevel.card.colorOf(scheme);
          final context = '${preset.id}/${dark ? 'dark' : 'light'}';

          expect(
            theme.scaffoldBackgroundColor,
            canvas,
            reason: '画布取色应与令牌背景一致：$context',
          );

          final tokens = AppTokens.of(scheme);
          expect(
            _contrastRatio(tokens.countForeground, canvas),
            greaterThanOrEqualTo(AppTokens.countMinContrast),
            reason: '计数前景对比度不足：$context',
          );
          expect(
            _contrastRatio(tokens.toolbarOutline, canvas),
            greaterThanOrEqualTo(AppTokens.toolbarMinContrast),
            reason: '工具条描边对画布对比度不足：$context',
          );
          expect(
            _contrastRatio(tokens.toolbarOutline, chipSurface),
            greaterThanOrEqualTo(AppTokens.toolbarMinContrast),
            reason: '工具条描边对控件表面对比度不足：$context',
          );
          expect(
            _contrastRatio(tokens.tileOutline, canvas),
            greaterThanOrEqualTo(AppTokens.tileMinContrast),
            reason: '瓦片描边对比度不足：$context',
          );
          expect(
            tokens.usedFallback,
            isFalse,
            reason: '常规预设不应触发兜底混合：$context',
          );
        }
      }
    });

    test('快捷方法与整组令牌一致', () {
      final scheme = AppTheme.light(preset: ThemePreset.sky).colorScheme;
      final tokens = AppTokens.of(scheme);
      expect(AppTokens.countForeground(scheme), tokens.countForeground);
      expect(AppTokens.toolbarOutline(scheme), tokens.toolbarOutline);
      expect(AppTokens.tileOutline(scheme), tokens.tileOutline);
    });

    test('低对比度描边色板走兜底混合后仍达标并标记（§2.6 兜底档）', () {
      final scheme = AppTheme.light(
        preset: ThemePreset.sky,
      ).colorScheme.copyWith(
        outline: const Color(0xFFEFEFEF),
        outlineVariant: const Color(0xFFFAFAFA),
      );
      final canvas = scheme.surfaceContainerLowest;
      final chipSurface = SurfaceLevel.card.colorOf(scheme);

      final tokens = AppTokens.of(scheme);
      expect(tokens.usedFallback, isTrue);
      expect(
        _contrastRatio(tokens.toolbarOutline, canvas),
        greaterThanOrEqualTo(AppTokens.toolbarMinContrast),
        reason: '兜底后工具条描边仍需达标',
      );
      expect(
        _contrastRatio(tokens.toolbarOutline, chipSurface),
        greaterThanOrEqualTo(AppTokens.toolbarMinContrast),
        reason: '兜底后工具条描边仍需对控件表面达标',
      );
      expect(
        _contrastRatio(tokens.tileOutline, canvas),
        greaterThanOrEqualTo(AppTokens.tileMinContrast),
        reason: '兜底后瓦片描边仍需达标',
      );
    });

    test('弱前景色板的计数兜底退向纯黑 / 纯白后达标', () {
      final scheme = AppTheme.light(
        preset: ThemePreset.sky,
      ).colorScheme.copyWith(onSurface: const Color(0xFFBFBFBF));
      final canvas = scheme.surfaceContainerLowest;

      final tokens = AppTokens.of(scheme);
      expect(tokens.usedFallback, isTrue);
      expect(
        _contrastRatio(tokens.countForeground, canvas),
        greaterThanOrEqualTo(AppTokens.countMinContrast),
        reason: '兜底后计数前景仍需达标',
      );
    });

    test('contrastRatio 自身满足对称性与已知值', () {
      const white = Color(0xFFFFFFFF);
      const black = Color(0xFF000000);
      expect(_contrastRatio(white, black), closeTo(21.0, 0.01));
      expect(_contrastRatio(black, white), closeTo(21.0, 0.01));
      expect(_contrastRatio(white, white), closeTo(1.0, 0.001));
    });
  });
}
