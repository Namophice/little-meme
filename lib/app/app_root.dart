import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/logging/app_logger.dart';
import '../platform/hotkey_service.dart';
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

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initDesktopServices());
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
    _initSingleInstance();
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
    return settings.onboardingCompleted
        ? const AppShell()
        : const OnboardingPage();
  }
}
