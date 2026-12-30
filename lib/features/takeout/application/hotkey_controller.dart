import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/shell/navigation_controller.dart';
import '../../common/progress_lock.dart';
import '../../../platform/hotkey_service.dart';
import '../../settings/application/settings_controller.dart';
import '../../settings/domain/app_settings.dart';
import 'window_mode_controller.dart';

@immutable
class HotkeyState {
  const HotkeyState({this.registeredCombo, this.conflictCombo});

  /// 当前已注册生效的组合；null = 未注册成功。
  final HotkeyCombo? registeredCombo;

  /// 最近一次注册失败的组合（设置页红字提示「被占用」）；null = 无冲突。
  final HotkeyCombo? conflictCombo;

  @override
  bool operator ==(Object other) {
    return other is HotkeyState &&
        other.registeredCombo == registeredCombo &&
        other.conflictCombo == conflictCombo;
  }

  @override
  int get hashCode => Object.hash(registeredCombo, conflictCombo);
}

/// 全局热键控制器（FR-M4-01 / FR-M4-02）：启动注册、录制改键、冲突保留旧键。
final hotkeyControllerProvider =
    NotifierProvider<HotkeyController, HotkeyState>(HotkeyController.new);

class HotkeyController extends Notifier<HotkeyState> {
  @override
  HotkeyState build() {
    // 热键按下 → 唤起主窗 + 切表情库页（FR-UX04，取代 M4 面板 toggle）。
    // 仅支持平台绑定回调（Android 为 UnsupportedHotkeyService，不绑定，
    // D-UX37）。
    final service = ref.read(hotkeyServiceProvider);
    if (service.isSupported) {
      service.onPressed = () {
        unawaited(_invokeHotkey());
      };
    }
    return const HotkeyState();
  }

  /// 唤起编排：切到表情库页 + 显示并前置主窗（重复按下幂等，不隐藏）。
  /// 带进度弹框锁定期间仅前置主窗，不强制切库页（D-PDG-01 / D-PDG-04）。
  Future<void> _invokeHotkey() async {
    if (!ref.read(progressLockProvider.notifier).isLocked) {
      ref.read(navigationControllerProvider.notifier).showLibrary();
    }
    await ref.read(windowModeControllerProvider.notifier).openMainWindow();
  }

  HotkeyService get _service => ref.read(hotkeyServiceProvider);

  /// 启动即注册持久化组合（FR-M4-01）：失败记状态，不崩溃不阻塞启动。
  Future<void> registerInitial() async {
    if (!_service.isSupported) {
      return;
    }
    final combo = ref.read(settingsControllerProvider).hotkeyCombo;
    final ok = await _service.register(combo);
    state = HotkeyState(
      registeredCombo: ok ? combo : null,
      conflictCombo: ok ? null : combo,
    );
  }

  /// 录制式改键（FR-M4-02）：先注册新键，成功才替换旧键并持久化；失败保留
  /// 旧键生效并暴露冲突状态。返回 true = 新键已生效。
  Future<bool> applyCombo(HotkeyCombo combo) async {
    if (!_service.isSupported) {
      return false;
    }
    final ok = await _service.register(combo);
    if (ok) {
      ref.read(settingsControllerProvider.notifier).setHotkeyCombo(combo);
      state = HotkeyState(registeredCombo: combo);
      return true;
    }
    state = HotkeyState(
      registeredCombo: state.registeredCombo,
      conflictCombo: combo,
    );
    return false;
  }

  /// 恢复默认 `Ctrl+Shift+M`（FR-M4-02）；与改键同路径。
  Future<bool> restoreDefault() => applyCombo(AppSettings.defaultHotkeyCombo);
}
