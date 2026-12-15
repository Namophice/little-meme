import 'dart:io' show Platform;

import '../core/fonts/font_preference.dart';

/// 开发者可修改的应用级配置：默认语言与默认字体（D-F04）。
///
/// 用户已保存的选择不会被这里覆盖；本配置只作为“未选择时的默认值”
/// 与“恢复默认字体”的目标（D-F19）。
abstract final class AppConfig {
  /// 系统语言为 zh/en 时优先跟随系统语言。
  static const followSystemLocale = true;

  /// 系统语言不是 zh/en 时使用的回退语言。
  static const fallbackLocale = 'zh';

  /// 默认全局快捷键组合（D-023 / FR-M4-01）：`Ctrl+Shift+M`。
  ///
  /// 存储为序列化串（`ctrl+shift+m` 格式）；用户已保存的
  /// `settings.hotkey_combo` 不会被覆盖（Q39 口径）。
  static const defaultHotkeyCombo = 'ctrl+shift+m';

  /// 关闭主窗口默认最小化到托盘（FR-M4-05 / D-M4-06）。
  static const defaultCloseToTray = true;

  /// 用户未选择字体时的默认字体：随包 Noto Sans SC（D-F11，OFL-1.1）。
  ///
  /// `family` 必须与 `assets/fonts/fonts.json` 中登记的族名一致；
  /// 字体元数据（显示名、字重、许可证）由 fonts.json 提供。
  static const defaultFont = FontPreference(
    source: FontSource.bundled,
    family: 'Noto Sans SC',
    fallbackFamilies: ['Microsoft YaHei UI', 'sans-serif'],
  );

  /// 可选：按平台覆盖默认字体（key 为 `Platform.operatingSystem`）。
  ///
  /// 首版两端统一使用 [defaultFont]；留空表示不覆盖。
  static const defaultFontByPlatform = <String, FontPreference>{};

  /// 当前平台生效的默认字体。
  static FontPreference effectiveDefaultFont() {
    final override = defaultFontByPlatform[Platform.operatingSystem];
    return override ?? defaultFont;
  }
}
