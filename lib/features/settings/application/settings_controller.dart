import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/db/sort.dart';
import '../../../core/fonts/font_preference.dart';
import '../../../core/logging/app_logger.dart';
import '../../../platform/autostart_service.dart';
import '../../../platform/hotkey_service.dart';
import '../../../platform/notification_service.dart';
import '../data/settings_repository.dart';
import '../domain/app_settings.dart';

/// 在 `main()` 中通过 `overrideWithValue` 注入。
final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError(
    'sharedPreferencesProvider must be overridden in main().',
  );
});

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => SettingsRepository(ref.watch(sharedPreferencesProvider)),
);

final settingsControllerProvider =
    NotifierProvider<SettingsController, AppSettings>(SettingsController.new);

class SettingsController extends Notifier<AppSettings> {
  @override
  AppSettings build() => ref.watch(settingsRepositoryProvider).load();

  void setThemeMode(AppThemeMode mode) {
    state = state.copyWith(themeMode: mode);
    unawaited(ref.read(settingsRepositoryProvider).saveThemeMode(mode));
  }

  void setThemeColor(String id) {
    final supported = AppSettings.supportedThemeColorIds.contains(id);
    if (!supported) {
      AppLogger.warning('拒绝写入未知主题色 $id，回退到默认暖橙。');
    }
    final presetId = supported ? id : AppSettings.defaultThemeColorId;
    if (presetId == state.themeColorId) {
      return;
    }
    state = state.copyWith(themeColorId: presetId);
    unawaited(ref.read(settingsRepositoryProvider).saveThemeColor(presetId));
  }

  void setDefaultSort(MemeSort sort) {
    state = state.copyWith(defaultSort: sort);
    unawaited(ref.read(settingsRepositoryProvider).saveDefaultSort(sort));
  }

  void setAnimationPolicy(AnimationPolicy policy) {
    state = state.copyWith(animationPolicy: policy);
    unawaited(ref.read(settingsRepositoryProvider).saveAnimationPolicy(policy));
  }

  /// 预览图片框尺寸档位（FR-UX19）；即时生效并持久化。
  void setPreviewTileSize(PreviewTileSize size) {
    if (state.previewTileSize == size) {
      return;
    }
    state = state.copyWith(previewTileSize: size);
    unawaited(ref.read(settingsRepositoryProvider).savePreviewTileSize(size));
  }

  /// 开机自启动（FR-UX22 / FR-UX23）：先写系统启动项，成功才持久化；
  /// 失败返回 false 且不改变状态（UI 回退开关并轻提示）。
  Future<bool> setLaunchAtLogin(bool enabled) async {
    final service = ref.read(autostartServiceProvider);
    final ok = await service.setEnabled(enabled);
    if (!ok) {
      AppLogger.warning('开机自启动写入失败，开关回退。');
      return false;
    }
    state = state.copyWith(launchAtLogin: enabled);
    await ref.read(settingsRepositoryProvider).saveLaunchAtLogin(enabled);
    return true;
  }

  /// Android 常驻通知栏（FR-UX24 / FR-UX25）：同步通知与前台服务；
  /// 权限被拒 / 启动失败返回 false 且不改变状态（UI 回退开关并提示）。
  Future<bool> setOngoingNotification(bool enabled) async {
    final service = ref.read(notificationServiceProvider);
    final ok = await service.sync(enabled);
    if (!ok) {
      AppLogger.warning('常驻通知同步失败，开关回退。');
      return false;
    }
    state = state.copyWith(ongoingNotification: enabled);
    await ref.read(settingsRepositoryProvider).saveOngoingNotification(enabled);
    return true;
  }

  /// 启动同步失败时的偏好回退（FR-UX25：拒绝 → 开关回退为关）。
  void markOngoingNotificationOff() {
    if (!state.ongoingNotification) {
      return;
    }
    state = state.copyWith(ongoingNotification: false);
    unawaited(
      ref.read(settingsRepositoryProvider).saveOngoingNotification(false),
    );
  }

  void setOnboardingCompleted(bool completed) {
    state = state.copyWith(onboardingCompleted: completed);
    unawaited(
      ref.read(settingsRepositoryProvider).saveOnboardingCompleted(completed),
    );
  }

  void setSidebarTagsCollapsed(bool collapsed) {
    if (state.sidebarTagsCollapsed == collapsed) {
      return;
    }
    state = state.copyWith(sidebarTagsCollapsed: collapsed);
    unawaited(
      ref.read(settingsRepositoryProvider).saveSidebarTagsCollapsed(collapsed),
    );
  }

  /// 切换界面语言（立即生效，无需重启）。
  void setLocale(String code) {
    if (code == state.locale) {
      return;
    }
    state = state.copyWith(locale: code);
    unawaited(ref.read(settingsRepositoryProvider).saveLocale(code));
  }

  /// 保存字体选择；传 null 表示恢复默认字体。
  void setFontPreference(FontPreference? preference) {
    if (preference == null) {
      state = state.withoutFontSelection();
    } else {
      state = state.withFontSelection(
        preference,
        languageCode: state.locale,
        selectedAt: DateTime.now().millisecondsSinceEpoch,
      );
    }
    final effective = state.fontPreference;
    unawaited(
      ref
          .read(settingsRepositoryProvider)
          .saveFontSelection(
            source: effective?.source,
            family: effective?.family,
            language: state.fontLanguage,
            selectedAt: state.fontSelectedAt,
          ),
    );
  }

  void setTypographyCompleted(bool completed) {
    state = state.copyWith(typographyCompleted: completed);
    unawaited(
      ref.read(settingsRepositoryProvider).saveTypographyCompleted(completed),
    );
  }

  /// 保存全局快捷键组合（FR-M4-02）；实际注册结果由热键控制器另行处理。
  void setHotkeyCombo(HotkeyCombo combo) {
    if (state.hotkeyCombo == combo) {
      return;
    }
    state = state.copyWith(hotkeyCombo: combo);
    unawaited(ref.read(settingsRepositoryProvider).saveHotkeyCombo(combo));
  }
}
