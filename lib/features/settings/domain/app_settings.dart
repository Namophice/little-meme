import 'package:flutter/foundation.dart';

import '../../../app/app_config.dart';
import '../../../core/db/sort.dart';
import '../../../core/fonts/font_preference.dart';
import '../../../platform/hotkey_service.dart';

enum AppThemeMode { system, light, dark }

enum AnimationPolicy { autoplay, hover, staticOnly }

/// 解析界面语言（FR-F02 默认语言取值优先级）：
/// 用户已保存的语言 > 系统语言（仅接受 zh/en）> 回退语言。
String resolveLocaleCode({
  String? saved,
  required String systemLanguageCode,
  bool followSystemLocale = true,
  String fallback = 'zh',
}) {
  if (saved != null && (saved == 'zh' || saved == 'en')) {
    return saved;
  }
  if (followSystemLocale &&
      (systemLanguageCode == 'zh' || systemLanguageCode == 'en')) {
    return systemLanguageCode;
  }
  return fallback;
}

/// 轻量用户偏好；业务数据（表情、标签）不放这里。
@immutable
class AppSettings {
  // 默认天青（D-V12）：与蓝白 Logo 同色系；存量用户的已保存值不迁移。
  static const defaultThemeColorId = 'sky';
  static const supportedThemeColorIds = <String>{
    'warmOrange',
    'sakura',
    'berry',
    'amber',
    'mint',
    'sky',
    'iris',
    'graphite',
  };

  AppSettings({
    this.themeMode = AppThemeMode.system,
    this.themeColorId = defaultThemeColorId,
    this.defaultSort = MemeSort.newest,
    this.animationPolicy = AnimationPolicy.autoplay,
    this.onboardingCompleted = false,
    this.sidebarTagsCollapsed = false,
    this.locale = 'zh',
    this.fontSource,
    this.fontFamily,
    this.fontLanguage,
    this.fontSelectedAt,
    this.typographyCompleted = false,
    HotkeyCombo? hotkeyCombo,
    this.closeToTray = AppConfig.defaultCloseToTray,
  }) : hotkeyCombo = hotkeyCombo ?? defaultHotkeyCombo;

  /// 默认全局快捷键（D-023）；单一来源 [AppConfig.defaultHotkeyCombo]。
  static final HotkeyCombo defaultHotkeyCombo =
      HotkeyCombo.tryParse(AppConfig.defaultHotkeyCombo)!;

  final AppThemeMode themeMode;
  final String themeColorId;
  final MemeSort defaultSort;
  final AnimationPolicy animationPolicy;
  final bool onboardingCompleted;
  final bool sidebarTagsCollapsed;

  /// 已解析的界面语言代码（'zh' / 'en'）。
  final String locale;

  /// 已保存的字体选择；null 表示未选择（使用配置默认字体）。
  final FontSource? fontSource;
  final String? fontFamily;

  /// 选择字体时的界面语言，用于切换语言后的缺字回退判断（FR-F09）。
  final String? fontLanguage;

  /// 字体选择时间（毫秒时间戳，便于排查）。
  final int? fontSelectedAt;

  /// 是否完成过“语言与字体”步骤（与 `onboarding.completed` 分开，D-F14）。
  final bool typographyCompleted;

  /// 全局快捷键组合（FR-M4-02；持久化 `settings.hotkey_combo`）。
  final HotkeyCombo hotkeyCombo;

  /// 关闭主窗口是否最小化到托盘（FR-M4-05 / D-M4-06，默认开）。
  final bool closeToTray;

  FontPreference? get fontPreference {
    final source = fontSource;
    final family = fontFamily;
    if (source == null || family == null) {
      return null;
    }
    return FontPreference(source: source, family: family);
  }

  static const _unset = Object();

  AppSettings copyWith({
    AppThemeMode? themeMode,
    String? themeColorId,
    MemeSort? defaultSort,
    AnimationPolicy? animationPolicy,
    bool? onboardingCompleted,
    bool? sidebarTagsCollapsed,
    String? locale,
    Object? fontSource = _unset,
    Object? fontFamily = _unset,
    Object? fontLanguage = _unset,
    Object? fontSelectedAt = _unset,
    bool? typographyCompleted,
    HotkeyCombo? hotkeyCombo,
    bool? closeToTray,
  }) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      themeColorId: themeColorId ?? this.themeColorId,
      defaultSort: defaultSort ?? this.defaultSort,
      animationPolicy: animationPolicy ?? this.animationPolicy,
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
      sidebarTagsCollapsed:
          sidebarTagsCollapsed ?? this.sidebarTagsCollapsed,
      locale: locale ?? this.locale,
      fontSource: identical(fontSource, _unset)
          ? this.fontSource
          : fontSource as FontSource?,
      fontFamily: identical(fontFamily, _unset)
          ? this.fontFamily
          : fontFamily as String?,
      fontLanguage: identical(fontLanguage, _unset)
          ? this.fontLanguage
          : fontLanguage as String?,
      fontSelectedAt: identical(fontSelectedAt, _unset)
          ? this.fontSelectedAt
          : fontSelectedAt as int?,
      typographyCompleted: typographyCompleted ?? this.typographyCompleted,
      hotkeyCombo: hotkeyCombo ?? this.hotkeyCombo,
      closeToTray: closeToTray ?? this.closeToTray,
    );
  }

  AppSettings withFontSelection(
    FontPreference preference, {
    required String languageCode,
    required int selectedAt,
  }) {
    return copyWith(
      fontSource: preference.source,
      fontFamily: preference.family,
      fontLanguage: languageCode,
      fontSelectedAt: selectedAt,
    );
  }

  AppSettings withoutFontSelection() => copyWith(
    fontSource: null,
    fontFamily: null,
    fontLanguage: null,
    fontSelectedAt: null,
  );
}
