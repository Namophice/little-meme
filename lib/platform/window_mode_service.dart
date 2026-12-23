import 'dart:async' show unawaited;
import 'dart:convert' show jsonDecode, jsonEncode;
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter/widgets.dart' show Offset, Rect;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:screen_retriever/screen_retriever.dart';
import 'package:window_manager/window_manager.dart';

import '../core/logging/app_logger.dart';

/// 窗口几何（x/y/宽/高 + 最大化态）值对象，用于跨重启持久化（FR-UX05）。
@immutable
class WindowBounds {
  const WindowBounds({
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    required this.maximized,
  });

  final double x;
  final double y;
  final double width;
  final double height;
  final bool maximized;

  Rect get rect => Rect.fromLTWH(x, y, width, height);

  @override
  bool operator ==(Object other) {
    return other is WindowBounds &&
        other.x == x &&
        other.y == y &&
        other.width == width &&
        other.height == height &&
        other.maximized == maximized;
  }

  @override
  int get hashCode => Object.hash(x, y, width, height, maximized);

  String toJson() => jsonEncode({
    'x': x,
    'y': y,
    'width': width,
    'height': height,
    'maximized': maximized,
  });

  /// 解析持久化串；缺字段 / 类型不对 / 尺寸非法返回 null（不抛）。
  static WindowBounds? tryParse(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return null;
      }
      final x = decoded['x'];
      final y = decoded['y'];
      final width = decoded['width'];
      final height = decoded['height'];
      if (x is! num || y is! num || width is! num || height is! num) {
        return null;
      }
      if (width <= 0 || height <= 0) {
        return null;
      }
      return WindowBounds(
        x: x.toDouble(),
        y: y.toDouble(),
        width: width.toDouble(),
        height: height.toDouble(),
        maximized: decoded['maximized'] == true,
      );
    } catch (_) {
      return null;
    }
  }
}

/// 窗口形态服务（D-UX03 状态机简化为 normal ↔ hidden）。
///
/// 提供隐藏 / 显示 / 退出与跨重启 bounds 读写；关窗拦截通过回调上抛，
/// 形态流转由应用层编排。
abstract interface class WindowModeService {
  bool get isSupported;

  /// 关闭请求拦截：返回 true 允许关闭、false 取消（关窗 → 托盘分流由调用方
  /// 决定，FR-UX06）。
  Future<bool> Function()? onCloseRequested;

  /// 读取当前窗口几何与最大化态；窗口不可用返回 null。
  Future<WindowBounds?> readBounds();

  /// 应用持久化 bounds：目标越界回退默认（不设置）；失败记日志不阻塞。
  Future<void> applyBounds(WindowBounds bounds);

  /// 隐藏到托盘（关窗但进程驻留）。
  Future<void> hideToTray();

  /// 显示并聚焦主窗口。
  Future<void> showWindow();

  /// 退出应用（绕过 [onCloseRequested] 拦截）。
  Future<void> quit();
}

/// 桌面端实现：`window_manager`（nativeapi）+ `screen_retriever`。
final class DesktopWindowModeService implements WindowModeService {
  Window? _window;
  bool _quitRequested = false;

  @override
  bool get isSupported => true;

  @override
  Future<bool> Function()? onCloseRequested;

  Window? get _resolveOrNull {
    final existing = _window;
    if (existing != null) {
      return existing;
    }
    final current = WindowManager.instance.getCurrent();
    if (current == null) {
      return null;
    }
    // 监听随服务与应用同生命周期，不单独注销。
    current.addListener(_handleWindowEvent);
    return _window = current;
  }

  Window get _resolve {
    final window = _resolveOrNull;
    if (window == null) {
      throw StateError('状态异常 - 当前窗口不可用，无法执行窗口操作。');
    }
    return window;
  }

  void _handleWindowEvent(WindowEvent event) {
    switch (event) {
      case WindowCloseRequestedEvent(:final request):
        unawaited(_handleCloseRequested(request));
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
    // 同步先行取消默认关闭：handler 内部会 await 保存 bounds / 隐藏窗口，期间
    // request 会转为非 pending，若放到 await 之后再 cancel 会被无声丢弃，导致
    // 关窗 → 托盘驻留退化成真正关窗（托盘消失）。
    if (request.isCancelable && request.isPending) {
      request.cancel();
    }
    bool allowClose;
    try {
      allowClose = await handler();
    } catch (error, stackTrace) {
      AppLogger.error('关闭回调失败，按允许关闭处理', error, stackTrace);
      allowClose = true;
    }
    if (allowClose) {
      // 托盘不可用等场景：已取消默认关闭，此处显式放行退出。
      await quit();
    }
  }

  @override
  Future<WindowBounds?> readBounds() async {
    final window = _resolveOrNull;
    if (window == null) {
      return null;
    }
    try {
      final rect = window.bounds.toRect();
      return WindowBounds(
        x: rect.left,
        y: rect.top,
        width: rect.width,
        height: rect.height,
        maximized: window.isMaximized,
      );
    } catch (error, stackTrace) {
      AppLogger.error('读取窗口 bounds 失败', error, stackTrace);
      return null;
    }
  }

  @override
  Future<void> applyBounds(WindowBounds bounds) async {
    final window = _resolveOrNull;
    if (window == null) {
      return;
    }
    try {
      if (bounds.maximized) {
        window.maximize();
        return;
      }
      final rect = bounds.rect;
      if (!await _isOnVisibleArea(rect)) {
        AppLogger.warning('窗口 bounds 越界，回退默认位置。');
        return;
      }
      window.bounds = rect.toNative();
    } catch (error, stackTrace) {
      AppLogger.error('应用窗口 bounds 失败', error, stackTrace);
    }
  }

  /// 校验目标矩形与任一显示器的可见区域有交集（R-UX02 越界回退）。
  Future<bool> _isOnVisibleArea(Rect rect) async {
    try {
      final displays = await ScreenRetriever.instance.getAllDisplays();
      for (final display in displays) {
        final size = display.visibleSize ?? display.size;
        final origin = display.visiblePosition ?? Offset.zero;
        final area = Rect.fromLTWH(
          origin.dx,
          origin.dy,
          size.width,
          size.height,
        );
        if (rect.overlaps(area)) {
          return true;
        }
      }
      return false;
    } catch (error, stackTrace) {
      AppLogger.error('读取屏幕布局失败，按可见处理', error, stackTrace);
      return true;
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

/// 非桌面平台：无窗口形态概念。
final class UnsupportedWindowModeService implements WindowModeService {
  @override
  bool get isSupported => false;

  @override
  Future<bool> Function()? onCloseRequested;

  @override
  Future<WindowBounds?> readBounds() async => null;

  @override
  Future<void> applyBounds(WindowBounds bounds) async {}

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
