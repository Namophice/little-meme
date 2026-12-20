import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../platform/hotkey_service.dart';
import '../../../platform/tray_service.dart';
import '../../../platform/window_mode_service.dart';
import '../../settings/application/settings_controller.dart';

/// 窗口形态（D-M4-07 单窗口形态切换，take-out §4.2 状态图）。
enum WindowMode {
  /// 常规主窗口。
  normal,

  /// 无边框置顶快捷面板。
  panel,

  /// 隐藏到托盘驻留。
  hidden,
}

@immutable
class WindowModeState {
  const WindowModeState({
    this.mode = WindowMode.normal,
    this.wasNormalBeforePanel = true,
  });

  final WindowMode mode;

  /// 唤起面板前主窗口是否可见（面板关闭后回常规形态还是回托盘隐藏）。
  final bool wasNormalBeforePanel;

  @override
  bool operator ==(Object other) {
    return other is WindowModeState &&
        other.mode == mode &&
        other.wasNormalBeforePanel == wasNormalBeforePanel;
  }

  @override
  int get hashCode => Object.hash(mode, wasNormalBeforePanel);
}

/// 窗口形态状态机：编排 normal ↔ panel ↔ hidden 的流转与生命周期出口。
///
/// 窗口机制（帧样式 / bounds / 置顶）由 [WindowModeService] 负责，本控制器
/// 负责形态语义、唤起前形态记忆与关窗 / 失焦 / 托盘 / 热键的行为编排。
final windowModeControllerProvider =
    NotifierProvider<WindowModeController, WindowModeState>(
      WindowModeController.new,
    );

class WindowModeController extends Notifier<WindowModeState> {
  @override
  WindowModeState build() => const WindowModeState();

  WindowModeService get _windowMode => ref.read(windowModeServiceProvider);

  /// 全局快捷键按下 → 面板 toggle（FR-M4-03；再按一次 = 隐藏回唤起前形态）。
  Future<void> togglePanel() async {
    if (state.mode == WindowMode.panel) {
      await dismissPanel();
      return;
    }
    final wasNormal = state.mode == WindowMode.normal;
    state = WindowModeState(
      mode: WindowMode.panel,
      wasNormalBeforePanel: wasNormal,
    );
    await _windowMode.enterPanel();
  }

  /// 面板收盘（Esc / 失焦 / 复制完成）：回唤起前形态（AC-M4-05）。
  Future<void> dismissPanel() async {
    if (state.mode != WindowMode.panel) {
      return;
    }
    final restoreNormal = state.wasNormalBeforePanel;
    await _windowMode.exitPanel();
    if (restoreNormal) {
      state = const WindowModeState(mode: WindowMode.normal);
      await _windowMode.showWindow();
    } else {
      state = const WindowModeState(mode: WindowMode.hidden);
      await _windowMode.hideToTray();
    }
  }

  /// 窗口失焦：仅面板形态响应（R-M4-05）。
  void onWindowBlur() {
    if (state.mode == WindowMode.panel) {
      unawaited(dismissPanel());
    }
  }

  /// 关窗请求拦截（FR-M4-05 / D-M4-06）：托盘开关开且托盘可用 → 驻留；
  /// 返回 false 取消关闭、true 放行退出。
  ///
  /// 托盘不可用时始终放行，避免应用无法退出。
  Future<bool> handleCloseRequest() async {
    final closeToTray = ref.read(settingsControllerProvider).closeToTray;
    final trayUsable = ref.read(trayServiceProvider).isSupported;
    if (!closeToTray || !trayUsable) {
      return true;
    }
    await hideToTray();
    return false;
  }

  /// 关窗 → 托盘驻留（快捷键保持可用，AC-M4-06）。
  Future<void> hideToTray() async {
    if (state.mode == WindowMode.panel) {
      await _windowMode.exitPanel();
    }
    state = const WindowModeState(mode: WindowMode.hidden);
    await _windowMode.hideToTray();
  }

  /// 托盘「打开主窗口」。
  Future<void> openMainWindow() async {
    if (state.mode == WindowMode.panel) {
      await _windowMode.exitPanel();
    }
    state = const WindowModeState(mode: WindowMode.normal);
    await _windowMode.showWindow();
  }

  /// 退出路径（take-out §4.3）：注销热键 → 销毁托盘 → 退出窗口。
  Future<void> quit() async {
    await ref.read(hotkeyServiceProvider).unregister();
    await ref.read(trayServiceProvider).dispose();
    await _windowMode.quit();
  }
}
