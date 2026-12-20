import 'package:flutter/widgets.dart' show Brightness, Color;
import 'package:prism_ui/prism_ui.dart';

import '../../core/logging/app_logger.dart';
import '../../features/settings/domain/app_settings.dart';
import 'app_tokens.dart';
import 'theme_preset.dart';

/// 视觉规范见 `docs/design/ui-design.md` §2。
abstract final class AppTheme {
  /// [fontFamily] 为用户选择的字体族；[fontFamilyFallback] 为缺字回退链。
  static ThemeData light({
    required ThemePreset preset,
    String? fontFamily,
    List<String> fontFamilyFallback = const [],
  }) => _build(
    preset,
    Brightness.light,
    fontFamily: fontFamily,
    fontFamilyFallback: fontFamilyFallback,
  );

  static ThemeData dark({
    required ThemePreset preset,
    String? fontFamily,
    List<String> fontFamilyFallback = const [],
  }) => _build(
    preset,
    Brightness.dark,
    fontFamily: fontFamily,
    fontFamilyFallback: fontFamilyFallback,
  );

  static ThemeData _build(
    ThemePreset preset,
    Brightness brightness, {
    String? fontFamily,
    List<String> fontFamilyFallback = const [],
  }) {
    final seededScheme = ColorScheme.fromSeed(
      seedColor: preset.seedColor,
      brightness: brightness,
      style: ColorStyle.vivid,
    );
    // vivid 对浅色主色固定使用白色前景，部分预设无法达到 4.5:1；
    // prism 的明暗估算采用固定阈值，不能直接保证黑白前景的对比度最优。
    final primaryLuminance = seededScheme.primary.computeLuminance();
    final whiteContrast = 1.05 / (primaryLuminance + 0.05);
    final blackContrast = (primaryLuminance + 0.05) / 0.05;
    final primaryForeground = whiteContrast >= blackContrast
        ? const Color(0xFFFFFFFF)
        : const Color(0xFF000000);
    final scheme = seededScheme.copyWith(onPrimary: primaryForeground);

    // 视觉令牌兜底只在主题构建期记录一次，避免每帧日志（library-polish §2.6）。
    if (AppTokens.of(scheme).usedFallback) {
      AppLogger.warning(
        '视觉令牌对比度不足，已混入兜底档：${preset.id}/${brightness.name}',
      );
    }

    return ThemeData(
      colorScheme: scheme,
      // 字体注入只读取当前选择，不写回偏好，避免主题切换覆盖字体。
      fontFamily: fontFamily,
      fontFamilyFallback: fontFamilyFallback,
      visualDensity: VisualDensity.standard,
      tapTargetSize: TapTargetSize.padded,
      scaffoldBackgroundColor: scheme.surfaceContainerLowest,
    );
  }
}

extension AppThemeModeX on AppThemeMode {
  ThemeMode get prismThemeMode => switch (this) {
    AppThemeMode.system => ThemeMode.system,
    AppThemeMode.light => ThemeMode.light,
    AppThemeMode.dark => ThemeMode.dark,
  };
}
