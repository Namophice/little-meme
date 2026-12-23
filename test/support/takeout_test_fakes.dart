import 'package:flutter/foundation.dart' show VoidCallback;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:little_meme/platform/hotkey_service.dart';
import 'package:little_meme/platform/tray_service.dart';
import 'package:little_meme/platform/window_mode_service.dart';

/// 取用测试假件：热键 / 托盘 / 窗口形态三个平台服务（take-out T-M4-01）。

class FakeHotkeyService implements HotkeyService {
  FakeHotkeyService({this.isSupported = true});

  @override
  bool isSupported;

  /// 模拟被占用的组合（序列化串）；注册时返回 false。
  Set<String> conflictCombos = <String>{};

  /// 注册 / 注销调用记录（时序断言用）。
  final List<String> log = <String>[];

  HotkeyCombo? _active;

  @override
  HotkeyCombo? get activeCombo => _active;

  @override
  void Function()? onPressed;

  @override
  Future<bool> register(HotkeyCombo combo) async {
    if (conflictCombos.contains(combo.serialized)) {
      log.add('register-failed:${combo.serialized}');
      return false;
    }
    log.add('register:${combo.serialized}');
    _active = combo;
    return true;
  }

  @override
  Future<void> unregister() async {
    log.add('unregister:${_active?.serialized}');
    _active = null;
  }
}

class FakeTrayService implements TrayService {
  FakeTrayService({this.isSupported = true});

  @override
  bool isSupported;

  bool initialized = false;
  bool disposed = false;
  TrayMenuLabels? labels;
  VoidCallback? onOpenMain;
  VoidCallback? onExit;

  @override
  Future<void> init({
    required TrayMenuLabels labels,
    required VoidCallback onOpenMain,
    required VoidCallback onExit,
  }) async {
    initialized = true;
    this.labels = labels;
    this.onOpenMain = onOpenMain;
    this.onExit = onExit;
  }

  @override
  Future<void> dispose() async {
    disposed = true;
    initialized = false;
  }
}

class FakeWindowModeService implements WindowModeService {
  FakeWindowModeService({this.isSupported = true});

  @override
  bool isSupported;

  /// 窗口形态调用记录（时序断言用）。
  final List<String> log = <String>[];

  /// readBounds 返回的当前 bounds；null = 窗口不可用。
  WindowBounds? bounds;

  /// applyBounds 最近应用的值。
  WindowBounds? appliedBounds;

  @override
  Future<bool> Function()? onCloseRequested;

  @override
  Future<WindowBounds?> readBounds() async {
    log.add('readBounds');
    return bounds;
  }

  @override
  Future<void> applyBounds(WindowBounds bounds) async {
    log.add('applyBounds');
    appliedBounds = bounds;
  }

  @override
  Future<void> hideToTray() async {
    log.add('hideToTray');
  }

  @override
  Future<void> showWindow() async {
    log.add('showWindow');
  }

  @override
  Future<void> quit() async {
    log.add('quit');
  }
}

/// 标准平台服务覆盖；传入假件引用以便测试断言。
List<Override> takeoutTestOverrides({
  FakeHotkeyService? hotkey,
  FakeTrayService? tray,
  FakeWindowModeService? windowMode,
}) => [
  if (hotkey != null) hotkeyServiceProvider.overrideWithValue(hotkey),
  if (tray != null) trayServiceProvider.overrideWithValue(tray),
  if (windowMode != null)
    windowModeServiceProvider.overrideWithValue(windowMode),
];
