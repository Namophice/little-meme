import 'package:material_ui/material_ui.dart';

import '../../features/settings/domain/app_settings.dart';

/// 视觉规范见 `docs/design/ui-design.md` §2。
abstract final class AppColors {
  static const brand = Color(0xFFFF7A45);
  static const brandSoft = Color(0xFFFF9F6B);

  static const lightBackground = Color(0xFFF7F7F8);
  static const lightSurface = Color(0xFFFFFFFF);
  static const lightDivider = Color(0xFFE8E8EC);
  static const lightText = Color(0xFF1F1F24);
  static const lightTextSecondary = Color(0xFF6B6B76);

  static const darkBackground = Color(0xFF141416);
  static const darkSurface = Color(0xFF1E1E22);
  static const darkDivider = Color(0xFF2C2C33);
}

abstract final class AppTheme {
  /// [fontFamily] 为用户选择的字体族；[fontFamilyFallback] 为缺字回退链。
  static ThemeData light({
    String? fontFamily,
    List<String> fontFamilyFallback = const [],
  }) => _build(
    Brightness.light,
    fontFamily: fontFamily,
    fontFamilyFallback: fontFamilyFallback,
  );

  static ThemeData dark({
    String? fontFamily,
    List<String> fontFamilyFallback = const [],
  }) => _build(
    Brightness.dark,
    fontFamily: fontFamily,
    fontFamilyFallback: fontFamilyFallback,
  );

  static ThemeData _build(
    Brightness brightness, {
    String? fontFamily,
    List<String> fontFamilyFallback = const [],
  }) {
    final isDark = brightness == Brightness.dark;
    final scheme =
        ColorScheme.fromSeed(
          seedColor: AppColors.brand,
          brightness: brightness,
        ).copyWith(
          primary: isDark ? const Color(0xFFFF8F62) : AppColors.brand,
          surface: isDark ? AppColors.darkSurface : AppColors.lightSurface,
          outlineVariant: isDark
              ? AppColors.darkDivider
              : AppColors.lightDivider,
        );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      // 字体注入：全局唯一字体（D-F15），不覆盖 Material Icons。
      fontFamily: fontFamily,
      fontFamilyFallback: fontFamilyFallback,
      scaffoldBackgroundColor: isDark
          ? AppColors.darkBackground
          : AppColors.lightBackground,
      visualDensity: VisualDensity.adaptivePlatformDensity,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: scheme.onSurface,
        ),
      ),
      dividerTheme: DividerThemeData(
        color: isDark ? AppColors.darkDivider : AppColors.lightDivider,
        space: 1,
        thickness: 1,
      ),
    );
  }
}

extension AppThemeModeX on AppThemeMode {
  ThemeMode get materialThemeMode => switch (this) {
    AppThemeMode.system => ThemeMode.system,
    AppThemeMode.light => ThemeMode.light,
    AppThemeMode.dark => ThemeMode.dark,
  };
}
