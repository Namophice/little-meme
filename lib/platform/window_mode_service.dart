import 'dart:async' show unawaited;
import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/widgets.dart' show Offset, Rect, Size;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:screen_retriever/screen_retriever.dart';
import 'package:window_manager/window_manager.dart';

import '../core/logging/app_logger.dart';

/// 窗口形态服务（D-M4-07 单窗口形态切换）：normal ↔ panel ↔ hidden。
///
/// 进入面板前保存 bounds 与最大化态，退出时还原（R-M4-03：失败记日志不阻塞）。
/// 关闭拦截与失焦事件通过回调上抛，形态流转由应用层编排。
abstract interface class WindowModeService {
  bool get isSupported;

  /// 关闭请求拦截：返回 true 允许关闭、false 取消（关窗 → 托盘分流由调用方
  /// 决定，FR-M4-05）。
  Future<bool> Function()? onCloseRequested;

  /// 窗口失焦（面板形态下由调用方决定隐藏，R-M4-05）。
  void Function()? onBlur;

  /// 进入无边框置顶小面板形态（约 480×640、居中偏上）；重复调用幂等。
  Future<void> enterPanel();

  /// 恢复常规形态（还原边框 / 置顶 / 尺寸位置 / 最大化态）；幂等。
  Future<void> exitPanel();

  /// 隐藏到托盘（关窗但进程驻留）。
  Future<void> hideToTray();

  /// 显示并聚焦主窗口。
  Future<void> showWindow();

  /// 退出应用（绕过 [onCloseRequested] 拦截）。
  Future<void> quit();
}

/// 快捷面板默认尺寸（take-out §4.2）。
const Size _panelBaseSize = Size(480, 640);

/// 桌面端实现：`window_manager`（nativeapi）+ `screen_retriever`。
final class DesktopWindowModeService implements WindowModeService {
  Window? _window;
  Rect? _savedBounds;
  bool _wasMaximized = false;
  bool _inPanel = false;
  bool _quitRequested = false;

  @override
  bool get isSupported => true;

  @override
  Future<bool> Function()? onCloseRequested;

  @override
  void Function()? onBlur;

  Window get _resolve {
    final existing = _window;
    if (existing != null) {
      return existing;
    }
    final current = WindowManager.instance.getCurrent();
    if (current == null) {
      throw StateError('状态异常 - 当前窗口不可用，无法执行窗口形态切换。');
    }
    // 监听随服务与应用同生命周期，不单独注销。
    current.addListener(_handleWindowEvent);
    return _window = current;
  }

  void _handleWindowEvent(WindowEvent event) {
    switch (event) {
      case WindowCloseRequestedEvent(:final request):
        unawaited(_handleCloseRequested(request));
      case WindowBlurredEvent():
        onBlur?.call();
      default:
        break;
    }
  }

  Future<void> _handleCloseRequested(EventRequest request) async {
    if (_quitRequested) {
      return;
    }
    final handler = onCloseRequested;
    if (handler == null) {
      return;
    }
    bool allowClose;
    try {
      allowClose = await handler();
    } catch (error, stackTrace) {
      AppLogger.error('关闭回调失败，按允许关闭处理', error, stackTrace);
      allowClose = true;
    }
    if (!allowClose && request.isCancelable && request.isPending) {
      request.cancel();
    }
  }

  @override
  Future<void> enterPanel() async {
    final window = _resolve;
    if (_inPanel) {
      return;
    }
    _inPanel = true;
    try {
      _savedBounds = window.bounds.toRect();
      _wasMaximized = window.isMaximized;
      if (_wasMaximized) {
        window.unmaximize();
      }
      window
        ..setFrameless(true)
        ..isAlwaysOnTop = true
        ..isResizable = false;
      window.bounds = (await _panelBounds()).toNative();
      window
        ..show()
        ..focus();
    } catch (error, stackTrace) {
      // 面板形态切换失败不阻塞唤起（R-M4-03 口径：记日志）。
      AppLogger.error('进入快捷面板形态失败', error, stackTrace);
    }
  }

  /// 面板几何：约 480×640（按屏高自适应）、工作区居中偏上。
  Future<Rect> _panelBounds() async {
    try {
      final display = await ScreenRetriever.instance.getPrimaryDisplay();
      final area = display.visibleSize ?? display.size;
      final origin = display.visiblePosition ?? Offset.zero;
      final width = math.min(_panelBaseSize.width, area.width - 32);
      final height = math.min(_panelBaseSize.height, area.height * 0.8);
      return Rect.fromLTWH(
        origin.dx + (area.width - width) / 2,
        origin.dy + (area.height - height) * 0.25,
        width,
        height,
      );
    } catch (error, stackTrace) {
      AppLogger.error('读取屏幕尺寸失败，回退默认面板几何', error, stackTrace);
      return Rect.fromLTWH(0, 64, _panelBaseSize.width, _panelBaseSize.height);
    }
  }

  @override
  Future<void> exitPanel() async {
    final window = _resolve;
    if (!_inPanel) {
      return;
    }
    _inPanel = false;
    try {
      window
        ..setFrameless(false)
        ..isAlwaysOnTop = false
        ..isResizable = true;
      if (_wasMaximized) {
        window.maximize();
      } else {
        final saved = _savedBounds;
        if (saved != null) {
          window.bounds = saved.toNative();
        }
      }
    } catch (error, stackTrace) {
      AppLogger.error('退出快捷面板形态失败', error, stackTrace);
    }
  }

  @override
  Future<void> hideToTray() async {
    try {
      _resolve.hide();
    } catch (error, stackTrace) {
      AppLogger.error('隐藏窗口失败', error, stackTrace);
    }
  }

  @override
  Future<void> showWindow() async {
    try {
      _resolve
        ..show()
        ..focus();
    } catch (error, stackTrace) {
      AppLogger.error('显示窗口失败', error, stackTrace);
    }
  }

  @override
  Future<void> quit() async {
    _quitRequested = true;
    try {
      _resolve.close();
    } catch (error, stackTrace) {
      AppLogger.error('关闭窗口失败', error, stackTrace);
    }
  }
}

/// 非桌面平台：无窗口形态概念（Android 不涉及快捷面板）。
final class UnsupportedWindowModeService implements WindowModeService {
  @override
  bool get isSupported => false;

  @override
  Future<bool> Function()? onCloseRequested;

  @override
  void Function()? onBlur;

  @override
  Future<void> enterPanel() async {}

  @override
  Future<void> exitPanel() async {}

  @override
  Future<void> hideToTray() async {}

  @override
  Future<void> showWindow() async {}

  @override
  Future<void> quit() async {}
}

/// 按平台选择实现；与 [windowModeServiceProvider] 分离以便单测。
WindowModeService windowModeServiceFor({required bool isDesktop}) {
  if (isDesktop) {
    return DesktopWindowModeService();
  }
  return UnsupportedWindowModeService();
}

final windowModeServiceProvider = Provider<WindowModeService>(
  (ref) => windowModeServiceFor(isDesktop: Platform.isWindows || Platform.isLinux),
);
