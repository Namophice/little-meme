import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/logging/app_logger.dart';
import '../core/db/sort.dart';
import '../features/common/widgets/banner_feedback.dart';
import '../features/import/application/import_controller.dart';
import '../features/import/domain/import_models.dart';
import '../features/import/presentation/import_wizard.dart';
import '../features/library/application/library_filter_controller.dart';
import '../platform/autostart_service.dart';
import '../platform/hide_from_recents_service.dart';
import '../platform/hotkey_service.dart';
import '../platform/notification_service.dart';
import '../platform/notification_watchdog.dart';
import '../platform/single_instance_service.dart';
import '../platform/tray_service.dart';
import '../platform/window_mode_service.dart';
import '../features/onboarding/presentation/onboarding_page.dart';
import '../features/settings/application/settings_controller.dart';
import '../features/takeout/application/hotkey_controller.dart';
import '../features/takeout/application/window_mode_controller.dart';
import 'app_info.dart';
import 'app_shell.dart';
import 'l10n/generated/app_localizations.dart';
import 'shell/navigation_controller.dart';

/// 应用根壳：桌面服务（热键 / 托盘 / 关窗拦截 / bounds 恢复）接线与内容编排。
///
/// 本壳负责生命周期：服务只在首帧后初始化一次（`initState` 不重复挂载）。
class AppRoot extends ConsumerStatefulWidget {
  const AppRoot({super.key});

  @override
  ConsumerState<AppRoot> createState() => _AppRootState();
}

class _AppRootState extends ConsumerState<AppRoot> {
  bool _servicesStarted = false;

  /// Android 常驻通知定时检测（FR-UX40）；仅 Android 且开关开启时运行。
  NotificationWatchdog? _watchdog;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initDesktopServices());
  }

  @override
  void dispose() {
    _watchdog?.stop();
    super.dispose();
  }

  void _initDesktopServices() {
    if (_servicesStarted || !mounted) {
      return;
    }
    _servicesStarted = true;
    final windowMode = ref.read(windowModeServiceProvider);
    if (windowMode.isSupported) {
      // 关窗固定进托盘（FR-UX06）；恢复上次窗口 bounds（FR-UX05）。
      windowMode.onCloseRequested = () => ref
          .read(windowModeControllerProvider.notifier)
          .handleCloseRequest();
      unawaited(
        ref.read(windowModeControllerProvider.notifier).restoreInitialBounds(),
      );
    }
    unawaited(_initHotkey());
    unawaited(_initTray());
    unawaited(_syncAutostart());
    unawaited(_syncOngoingNotification());
    unawaited(_syncHideFromRecents());
    _syncNotificationWatchdog();
    _initSingleInstance();
  }

  /// Android 常驻通知启动同步（FR-UX24 / D-UX22）：开关为开时确保前台服务与
  /// ongoing 通知常驻；权限被拒 / 启动失败时偏好回退为关（设置页可再次开启）。
  Future<void> _syncOngoingNotification() async {
    final service = ref.read(notificationServiceProvider);
    if (!service.isSupported) {
      return;
    }
    final settings = ref.read(settingsControllerProvider);
    if (!settings.ongoingNotification) {
      return;
    }
    final ok = await service.sync(true);
    if (!ok) {
      AppLogger.warning('常驻通知启动失败，开关回退为关闭。');
      ref.read(settingsControllerProvider.notifier).markOngoingNotificationOff();
    }
  }

  /// Android「隐藏程序后台界面」启动同步（FR-UX41 / D-UX42）：偏好为开时重新应用
  /// 系统设置；失败回退偏好为关（设置页可再次开启）。
  Future<void> _syncHideFromRecents() async {
    final service = ref.read(hideFromRecentsServiceProvider);
    if (!service.isSupported) {
      return;
    }
    final settings = ref.read(settingsControllerProvider);
    if (!settings.hideFromRecents) {
      return;
    }
    final ok = await service.setEnabled(true);
    if (!ok) {
      AppLogger.warning('隐藏后台界面启动同步失败，回退为关闭。');
      ref.read(settingsControllerProvider.notifier).markHideFromRecentsOff();
    }
  }

  /// 常驻通知定时检测生命周期（FR-UX40）：开关开启时启动，关闭时停止。
  void _syncNotificationWatchdog() {
    final service = ref.read(notificationServiceProvider);
    if (!service.isSupported) {
      return;
    }
    final enabled = ref.read(settingsControllerProvider).ongoingNotification;
    if (enabled) {
      _watchdog ??= NotificationWatchdog(service: service);
      _watchdog!.start();
    } else {
      _watchdog?.stop();
    }
  }

  /// 开机自启动启动项同步（FR-UX23）：偏好为开时按当前可执行路径重写，
  /// 覆盖便携版移动目录后的路径漂移；关闭则无动作。
  Future<void> _syncAutostart() async {
    final service = ref.read(autostartServiceProvider);
    if (!service.isSupported) {
      return;
    }
    final settings = ref.read(settingsControllerProvider);
    if (!settings.launchAtLogin) {
      return;
    }
    final ok = await service.setEnabled(true);
    if (!ok) {
      AppLogger.warning('开机自启动项重写失败，保留当前状态。');
    }
  }

  /// 单实例唤起（FR-UX02）：已有实例收到二次启动通知 → 显示并切到表情库页。
  void _initSingleInstance() {
    final service = ref.read(singleInstanceServiceProvider);
    service.onInvoked = () {
      ref.read(navigationControllerProvider.notifier).showLibrary();
      unawaited(
        ref.read(windowModeControllerProvider.notifier).openMainWindow(),
      );
    };
  }

  Future<void> _initHotkey() async {
    final hotkey = ref.read(hotkeyServiceProvider);
    if (!hotkey.isSupported) {
      return;
    }
    try {
      await ref.read(hotkeyControllerProvider.notifier).registerInitial();
    } catch (error, stackTrace) {
      // FR-M4-01：注册失败不崩溃、不阻塞启动。
      AppLogger.error('全局快捷键注册失败', error, stackTrace);
    }
  }

  Future<void> _initTray() async {
    final tray = ref.read(trayServiceProvider);
    if (!tray.isSupported) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    try {
      await tray.init(
        labels: TrayMenuLabels(
          tooltip: AppInfo.name,
          openMain: l10n.trayMenuOpenMain,
          exit: l10n.trayMenuExit,
        ),
        onOpenMain: () => unawaited(
          ref.read(windowModeControllerProvider.notifier).openMainWindow(),
        ),
        onExit: () => unawaited(
          ref.read(windowModeControllerProvider.notifier).quit(),
        ),
      );
    } catch (error, stackTrace) {
      AppLogger.error('托盘初始化失败', error, stackTrace);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsControllerProvider);

    // 导入结束统一处理（D-UX13）：Toast + 复位 + 切回库页最新优先。放在
    // 始终挂载的 AppRoot（而非 AppShell），覆盖引导期导入与最小化到进度条的
    // 场景。
    ref.listen(importControllerProvider, (previous, next) {
      if (next.phase == ImportPhase.finished) {
        _handleImportFinished(next.result);
      }
    });

    // 常驻通知开关联动：开 → 启动定时检测，关 → 停止（FR-UX40）。
    ref.listen(
      settingsControllerProvider.select((s) => s.ongoingNotification),
      (previous, next) => _syncNotificationWatchdog(),
    );

    return settings.onboardingCompleted
        ? const AppShell()
        : const OnboardingPage();
  }

  /// 导入结束：发一条 Toast，失败明细只写日志，复位控制器并切回库页
  /// （最新导入优先，AC-IM-08）。
  void _handleImportFinished(ImportResult? result) {
    final toast = importResultToast(AppLocalizations.of(context), result);
    if (toast != null) {
      showAppBanner(context, toast.text, toast.level);
    }
    // 失败明细只进日志（D-UX13）：文件名 + 错误码，不提供界面入口。
    for (final failure in result?.failures ?? const <ImportFailure>[]) {
      AppLogger.warning('导入失败：${failure.displayName}（${failure.code.name}）');
    }
    ref.read(importControllerProvider.notifier).dismiss();
    ref.read(navigationControllerProvider.notifier).showLibrary();
    ref
        .read(libraryFilterControllerProvider.notifier)
        .setSort(MemeSort.newest);
  }
}
