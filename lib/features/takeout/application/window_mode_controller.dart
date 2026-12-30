import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/logging/app_logger.dart';
import '../../common/progress_lock.dart';
import '../../../platform/hotkey_service.dart';
import '../../../platform/tray_service.dart';
import '../../../platform/window_mode_service.dart';
import '../../settings/application/settings_controller.dart';
import '../../settings/data/settings_repository.dart';

/// 窗口形态（D-UX03 状态机简化为 normal ↔ hidden，取代 M4 三态）。
enum WindowMode {
  /// 常规主窗口。
  normal,

  /// 隐藏到托盘驻留。
  hidden,
}

@immutable
class WindowModeState {
  const WindowModeState({this.mode = WindowMode.normal});

  final WindowMode mode;

  @override
  bool operator ==(Object other) =>
      other is WindowModeState && other.mode == mode;

  @override
  int get hashCode => mode.hashCode;
}

/// 窗口形态状态机：编排 normal ↔ hidden 的流转与生命周期出口。
///
/// 窗口机制（帧样式 / bounds / 置顶）由 [WindowModeService] 负责，本控制器
/// 负责形态语义、关窗分流、托盘 / 热键的行为编排与 bounds 跨重启持久化。
final windowModeControllerProvider =
    NotifierProvider<WindowModeController, WindowModeState>(
      WindowModeController.new,
    );

class WindowModeController extends Notifier<WindowModeState> {
  @override
  WindowModeState build() => const WindowModeState();

  WindowModeService get _windowMode => ref.read(windowModeServiceProvider);

  SettingsRepository get _repository => ref.read(settingsRepositoryProvider);

  /// 启动时恢复上次窗口位置 / 尺寸 / 最大化态（FR-UX05）；越界由服务回退默认。
  Future<void> restoreInitialBounds() async {
    if (!_windowMode.isSupported) {
      return;
    }
    final bounds = _repository.readWindowBounds();
    if (bounds == null) {
      return;
    }
    await _windowMode.applyBounds(bounds);
  }

  /// 关窗请求拦截（FR-UX06 固定托盘驻留）：托盘可用 → 驻留并取消关闭；
  /// 返回 false 取消关闭、true 放行退出（托盘不可用时始终放行）。
  Future<bool> handleCloseRequest() async {
    // 带进度弹框锁定期间不放行关闭：保持弹框显示、进度继续推进（D-PDG-01）。
    if (ref.read(progressLockProvider.notifier).isLocked) {
      AppLogger.info('进度锁定中，忽略关窗请求。');
      return false;
    }
    final trayUsable = ref.read(trayServiceProvider).isSupported;
    if (!trayUsable) {
      return true;
    }
    await hideToTray();
    return false;
  }

  /// 关窗 → 托盘驻留（保存 bounds，快捷键保持可用，AC-UX06）。
  Future<void> hideToTray() async {
    await _saveBounds();
    state = const WindowModeState(mode: WindowMode.hidden);
    await _windowMode.hideToTray();
  }

  /// 托盘「打开主窗口」。
  Future<void> openMainWindow() async {
    state = const WindowModeState(mode: WindowMode.normal);
    await _windowMode.showWindow();
  }

  /// 退出路径（take-out §4.3）：保存 bounds → 注销热键 → 销毁托盘 → 退出窗口。
  Future<void> quit() async {
    // 带进度弹框锁定期间拦截托盘「退出」强杀进程（D-PDG-01）。
    if (ref.read(progressLockProvider.notifier).isLocked) {
      AppLogger.info('进度锁定中，忽略托盘退出。');
      return;
    }
    await _saveBounds();
    await ref.read(hotkeyServiceProvider).unregister();
    await ref.read(trayServiceProvider).dispose();
    await _windowMode.quit();
  }

  /// 关窗 / 退出前持久化当前窗口 bounds；失败记日志不阻塞（R-M4-03 口径）。
  Future<void> _saveBounds() async {
    if (!_windowMode.isSupported) {
      return;
    }
    final bounds = await _windowMode.readBounds();
    if (bounds == null) {
      return;
    }
    await _repository.saveWindowBounds(bounds);
  }
}
