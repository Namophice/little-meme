import 'package:flutter/foundation.dart';

import '../../../app/app_config.dart';
import '../../../core/db/sort.dart';
import '../../../core/fonts/font_preference.dart';
import '../../../platform/hotkey_service.dart';

enum AppThemeMode { system, light, dark }

enum AnimationPolicy { autoplay, hover, staticOnly }

/// 表情库主界面筛选偏好（D-TS-04）：仅持久化「全部 / 仅收藏」选中状态；
/// 不放进 [AppSettings]，避免任意设置变更导致筛选控制器重建并重置排序与随机种子。
enum LibraryFilterPreference { all, favorites }

/// 预览图片框尺寸档位（FR-UX19 / D-UX18）：五档单选，只改瓦片边长，
/// 圆角 / 描边 / 棋盘格 / 斜线框 / cover 均不随档位变化。
enum PreviewTileSize {
  extraSmall(96, 'xs', favoriteButtonSize: 20, favoriteIconSize: 12, favoriteInset: 3),
  small(128, 's', favoriteButtonSize: 22, favoriteIconSize: 13, favoriteInset: 4),
  medium(160, 'm', favoriteButtonSize: 28, favoriteIconSize: 16, favoriteInset: 4),
  large(208, 'l', favoriteButtonSize: 28, favoriteIconSize: 16, favoriteInset: 4),
  extraLarge(264, 'xl', favoriteButtonSize: 28, favoriteIconSize: 16, favoriteInset: 4);

  const PreviewTileSize(
    this.extent,
    this.storageKey, {
    required this.favoriteButtonSize,
    required this.favoriteIconSize,
    required this.favoriteInset,
  });

  /// 目标瓦片边长（逻辑 px）。
  final double extent;

  /// 持久化键值（`settings.preview_tile_size`）。
  final String storageKey;

  /// 收藏按钮圆形热区边长（逻辑 px，B2 / FR-I49-02 / D-I49-06）。
  ///
  /// 五档唯一映射点：档位越小按钮越收敛，最小档明显缩小以免遮挡图片主体；
  /// 标准及以上档位保持现有可点尺寸（28 dp，与升级前一致）。
  final double favoriteButtonSize;

  /// 收藏按钮图标边长（逻辑 px，B2 / FR-I49-02）。
  final double favoriteIconSize;

  /// 收藏按钮距瓦片右下角的偏移（逻辑 px，B2 / FR-I49-02）。
  ///
  /// 与按钮尺寸同比例收敛，避免小档位下按钮贴边或压住描边。
  final double favoriteInset;

  /// 默认档位（标准，与升级前实现尺寸一致，D-UX18）。
  static const defaultSize = medium;

  /// 解析持久化值；缺键 / 非法值回退标准（D-UX20）。
  static PreviewTileSize parse(String? key) {
    for (final size in values) {
      if (size.storageKey == key) {
        return size;
      }
    }
    return defaultSize;
  }
}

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
    this.locale = 'zh',
    this.fontSource,
    this.fontFamily,
    this.fontLanguage,
    this.fontSelectedAt,
    this.typographyCompleted = false,
    this.previewTileSize = PreviewTileSize.defaultSize,
    this.launchAtLogin = false,
    this.ongoingNotification = true,
    this.memeDir,
    this.hideFromRecents = false,
    HotkeyCombo? hotkeyCombo,
  }) : hotkeyCombo = hotkeyCombo ?? defaultHotkeyCombo;

  /// 默认全局快捷键（D-023）；单一来源 [AppConfig.defaultHotkeyCombo]。
  static final HotkeyCombo defaultHotkeyCombo =
      HotkeyCombo.tryParse(AppConfig.defaultHotkeyCombo)!;

  final AppThemeMode themeMode;
  final String themeColorId;
  final MemeSort defaultSort;
  final AnimationPolicy animationPolicy;
  final bool onboardingCompleted;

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

  /// 预览图片框尺寸档位（FR-UX19；持久化 `settings.preview_tile_size`）。
  final PreviewTileSize previewTileSize;

  /// 是否开机自启动（FR-UX22；持久化 `settings.launch_at_login`，默认关）。
  final bool launchAtLogin;

  /// Android 常驻通知栏开关（FR-UX24；持久化 `settings.ongoing_notification`，
  /// 默认开，A-UX22；非 Android 平台不生效）。
  final bool ongoingNotification;

  /// 全局快捷键组合（FR-M4-02；持久化 `settings.hotkey_combo`）。
  final HotkeyCombo hotkeyCombo;

  /// 自定义表情包文件目录（FR-UX33；持久化 `settings.meme_dir`，null / 空 = 默认
  /// `<数据目录>/memes/`）。仅桌面端提供设置入口。
  final String? memeDir;

  /// 是否隐藏程序后台界面（FR-UX41；持久化 `settings.hide_from_recents`，
  /// 默认关；仅 Android 生效）。
  final bool hideFromRecents;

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
    String? locale,
    Object? fontSource = _unset,
    Object? fontFamily = _unset,
    Object? fontLanguage = _unset,
    Object? fontSelectedAt = _unset,
    bool? typographyCompleted,
    PreviewTileSize? previewTileSize,
    bool? launchAtLogin,
    bool? ongoingNotification,
    Object? memeDir = _unset,
    bool? hideFromRecents,
    HotkeyCombo? hotkeyCombo,
  }) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      themeColorId: themeColorId ?? this.themeColorId,
      defaultSort: defaultSort ?? this.defaultSort,
      animationPolicy: animationPolicy ?? this.animationPolicy,
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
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
      previewTileSize: previewTileSize ?? this.previewTileSize,
      launchAtLogin: launchAtLogin ?? this.launchAtLogin,
      ongoingNotification: ongoingNotification ?? this.ongoingNotification,
      memeDir: identical(memeDir, _unset) ? this.memeDir : memeDir as String?,
      hideFromRecents: hideFromRecents ?? this.hideFromRecents,
      hotkeyCombo: hotkeyCombo ?? this.hotkeyCombo,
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
