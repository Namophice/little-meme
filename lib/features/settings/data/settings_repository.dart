import 'package:flutter/widgets.dart' show WidgetsBinding;
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/db/sort.dart';
import '../../../core/fonts/font_preference.dart';
import '../../../core/logging/app_logger.dart';
import '../../../platform/hotkey_service.dart';
import '../../../platform/window_mode_service.dart';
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
  static const _libraryFilterKey = 'settings.library_filter';
  static const _localeKey = 'settings.locale';
  static const _fontSourceKey = 'settings.font_source';
  static const _fontFamilyKey = 'settings.font_family';
  static const _fontLanguageKey = 'settings.font_language';
  static const _fontSelectedAtKey = 'settings.font_selected_at';
  static const _typographyCompletedKey = 'onboarding.typography_completed';
  static const _previewTileSizeKey = 'settings.preview_tile_size';
  static const _launchAtLoginKey = 'settings.launch_at_login';
  static const _ongoingNotificationKey = 'settings.ongoing_notification';
  static const _hotkeyComboKey = 'settings.hotkey_combo';
  static const _windowBoundsKey = 'settings.window_bounds';
  static const _memeDirKey = 'settings.meme_dir';
  static const _hideFromRecentsKey = 'settings.hide_from_recents';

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
      previewTileSize: PreviewTileSize.parse(
        _preferences.getString(_previewTileSizeKey),
      ),
      launchAtLogin: _preferences.getBool(_launchAtLoginKey) ?? false,
      ongoingNotification:
          _preferences.getBool(_ongoingNotificationKey) ?? true,
      memeDir: _readMemeDir(),
      hideFromRecents: _preferences.getBool(_hideFromRecentsKey) ?? false,
      hotkeyCombo: _readHotkeyCombo(),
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

  /// 读取表情库筛选偏好（D-TS-04）；缺键或非法值回退「全部」。
  LibraryFilterPreference readLibraryFilter() {
    final raw = _preferences.get(_libraryFilterKey);
    if (raw == null) {
      return LibraryFilterPreference.all;
    }
    if (raw is String) {
      for (final value in LibraryFilterPreference.values) {
        if (value.name == raw) {
          return value;
        }
      }
    }
    AppLogger.warning('筛选偏好 $raw 不受支持，回退到「全部」。');
    return LibraryFilterPreference.all;
  }

  /// 持久化表情库筛选偏好（D-TS-04）。
  Future<void> saveLibraryFilter(LibraryFilterPreference value) async {
    await _preferences.setString(_libraryFilterKey, value.name);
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

  Future<void> savePreviewTileSize(PreviewTileSize value) async {
    await _preferences.setString(_previewTileSizeKey, value.storageKey);
  }

  Future<void> saveLaunchAtLogin(bool value) async {
    await _preferences.setBool(_launchAtLoginKey, value);
  }

  Future<void> saveOngoingNotification(bool value) async {
    await _preferences.setBool(_ongoingNotificationKey, value);
  }

  /// 保存表情包文件目录；null / 空串 = 恢复默认（移除键，避免数据目录变动后失效）。
  Future<void> saveMemeDir(String? path) async {
    if (path == null || path.trim().isEmpty) {
      await _preferences.remove(_memeDirKey);
      return;
    }
    await _preferences.setString(_memeDirKey, path);
  }

  /// 保存「隐藏程序后台界面」开关（FR-UX41）。
  Future<void> saveHideFromRecents(bool value) async {
    await _preferences.setBool(_hideFromRecentsKey, value);
  }

  Future<void> saveHotkeyCombo(HotkeyCombo value) async {
    await _preferences.setString(_hotkeyComboKey, value.serialized);
  }

  /// 持久化窗口 bounds（FR-UX05）；解析失败 / 越界回退由读取方与服务处理。
  Future<void> saveWindowBounds(WindowBounds value) async {
    await _preferences.setString(_windowBoundsKey, value.toJson());
  }

  /// 读取窗口 bounds；缺键或解析失败返回 null（回退默认位置）。
  WindowBounds? readWindowBounds() {
    final raw = _preferences.getString(_windowBoundsKey);
    if (raw == null) {
      return null;
    }
    return WindowBounds.tryParse(raw);
  }

  /// 缺键回退默认快捷键（Q39：不写入覆盖）；损坏值记日志后回退。
  HotkeyCombo _readHotkeyCombo() {
    final raw = _preferences.getString(_hotkeyComboKey);
    if (raw == null) {
      return AppSettings.defaultHotkeyCombo;
    }
    final combo = HotkeyCombo.tryParse(raw);
    if (combo == null) {
      AppLogger.warning('快捷键组合 $raw 不合法，回退到默认 Ctrl+Shift+M。');
      return AppSettings.defaultHotkeyCombo;
    }
    return combo;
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
    AppLogger.warning('主题色预设 $raw 不受支持，回退到默认天青。');
    return AppSettings.defaultThemeColorId;
  }

  /// 读取表情包文件目录；缺键 / 空串 = 默认（null）。
  String? _readMemeDir() {
    final raw = _preferences.getString(_memeDirKey);
    if (raw == null || raw.trim().isEmpty) {
      return null;
    }
    return raw;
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
