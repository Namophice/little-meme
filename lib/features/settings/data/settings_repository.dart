import 'package:flutter/widgets.dart' show WidgetsBinding;
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/db/sort.dart';
import '../../../core/fonts/font_preference.dart';
import '../../../core/logging/app_logger.dart';
import '../domain/app_settings.dart';

/// 使用 `shared_preferences` 持久化轻量偏好。
///
/// 语言与字体选择只存这里，不进入业务数据库（D-F18）。
class SettingsRepository {
  SettingsRepository(this._preferences);

  final SharedPreferences _preferences;

  static const _themeModeKey = 'settings.theme_mode';
  static const _themeColorKey = 'settings.theme_color';
  static const _defaultSortKey = 'settings.default_sort';
  static const _animationPolicyKey = 'settings.animation_policy';
  static const _onboardingCompletedKey = 'onboarding.completed';
  static const _sidebarTagsCollapsedKey = 'settings.sidebar_tags_collapsed';
  static const _localeKey = 'settings.locale';
  static const _fontSourceKey = 'settings.font_source';
  static const _fontFamilyKey = 'settings.font_family';
  static const _fontLanguageKey = 'settings.font_language';
  static const _fontSelectedAtKey = 'settings.font_selected_at';
  static const _typographyCompletedKey = 'onboarding.typography_completed';

  /// [systemLanguageCode] 供测试注入；默认读取当前系统语言。
  AppSettings load({String? systemLanguageCode}) {
    final system =
        systemLanguageCode ??
        WidgetsBinding.instance.platformDispatcher.locale.languageCode;
    return AppSettings(
      themeMode: _readEnum(
        _themeModeKey,
        AppThemeMode.values,
        AppThemeMode.system,
      ),
      themeColorId: _readThemeColorId(),
      defaultSort: _readEnum(_defaultSortKey, MemeSort.values, MemeSort.newest),
      animationPolicy: _readEnum(
        _animationPolicyKey,
        AnimationPolicy.values,
        AnimationPolicy.autoplay,
      ),
      onboardingCompleted:
          _preferences.getBool(_onboardingCompletedKey) ?? false,
      sidebarTagsCollapsed: _readSidebarTagsCollapsed(),
      locale: resolveLocaleCode(
        saved: _preferences.getString(_localeKey),
        systemLanguageCode: system,
      ),
      fontSource: _readEnumOrNull(_fontSourceKey, FontSource.values),
      fontFamily: _preferences.getString(_fontFamilyKey),
      fontLanguage: _preferences.getString(_fontLanguageKey),
      fontSelectedAt: _preferences.getInt(_fontSelectedAtKey),
      typographyCompleted:
          _preferences.getBool(_typographyCompletedKey) ?? false,
    );
  }

  Future<void> saveThemeMode(AppThemeMode value) async {
    await _preferences.setString(_themeModeKey, value.name);
  }

  Future<void> saveThemeColor(String id) async {
    if (!AppSettings.supportedThemeColorIds.contains(id)) {
      throw ArgumentError.value(id, 'id', '参数 - 未知主题色预设 ID');
    }
    await _preferences.setString(_themeColorKey, id);
  }

  Future<void> saveDefaultSort(MemeSort value) async {
    await _preferences.setString(_defaultSortKey, value.name);
  }

  Future<void> saveAnimationPolicy(AnimationPolicy value) async {
    await _preferences.setString(_animationPolicyKey, value.name);
  }

  Future<void> saveOnboardingCompleted(bool value) async {
    await _preferences.setBool(_onboardingCompletedKey, value);
  }

  Future<void> saveSidebarTagsCollapsed(bool value) async {
    await _preferences.setBool(_sidebarTagsCollapsedKey, value);
  }

  Future<void> saveLocale(String value) async {
    await _preferences.setString(_localeKey, value);
  }

  /// [source] / [family] 为 null 时清除字体选择（恢复默认字体）。
  Future<void> saveFontSelection({
    FontSource? source,
    String? family,
    String? language,
    int? selectedAt,
  }) async {
    if (source == null || family == null) {
      await _preferences.remove(_fontSourceKey);
      await _preferences.remove(_fontFamilyKey);
      await _preferences.remove(_fontLanguageKey);
      await _preferences.remove(_fontSelectedAtKey);
      return;
    }
    await _preferences.setString(_fontSourceKey, source.name);
    await _preferences.setString(_fontFamilyKey, family);
    if (language != null) {
      await _preferences.setString(_fontLanguageKey, language);
    }
    if (selectedAt != null) {
      await _preferences.setInt(_fontSelectedAtKey, selectedAt);
    }
  }

  Future<void> saveTypographyCompleted(bool value) async {
    await _preferences.setBool(_typographyCompletedKey, value);
  }

  T _readEnum<T extends Enum>(String key, List<T> values, T fallback) {
    final raw = _preferences.getString(key);
    if (raw == null) {
      return fallback;
    }
    for (final value in values) {
      if (value.name == raw) {
        return value;
      }
    }
    return fallback;
  }

  String _readThemeColorId() {
    final raw = _preferences.getString(_themeColorKey);
    if (raw == null) {
      return AppSettings.defaultThemeColorId;
    }
    if (AppSettings.supportedThemeColorIds.contains(raw)) {
      return raw;
    }
    AppLogger.warning('主题色预设 $raw 不受支持，回退到默认暖橙。');
    return AppSettings.defaultThemeColorId;
  }

  bool _readSidebarTagsCollapsed() {
    final raw = _preferences.get(_sidebarTagsCollapsedKey);
    if (raw == null) {
      return false;
    }
    if (raw is bool) {
      return raw;
    }
    AppLogger.warning('侧栏折叠偏好类型损坏，回退为展开状态。');
    return false;
  }

  T? _readEnumOrNull<T extends Enum>(String key, List<T> values) {
    final raw = _preferences.getString(key);
    if (raw == null) {
      return null;
    }
    for (final value in values) {
      if (value.name == raw) {
        return value;
      }
    }
    return null;
  }
}
