import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show VoidCallback, immutable;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tray_manager/tray_manager.dart';

/// 托盘菜单文案（应用层按 l10n 注入；platform 层不依赖本地化）。
@immutable
class TrayMenuLabels {
  const TrayMenuLabels({
    required this.tooltip,
    required this.openMain,
    required this.exit,
  });

  final String tooltip;
  final String openMain;
  final String exit;
}

/// 托盘服务（FR-M4-05）：图标 / 菜单 / 打开与退出回调。
abstract interface class TrayService {
  bool get isSupported;

  /// 初始化托盘（幂等）；[onOpenMain] / [onExit] 由托盘交互触发。
  Future<void> init({
    required TrayMenuLabels labels,
    required VoidCallback onOpenMain,
    required VoidCallback onExit,
  });

  /// 移除托盘图标与监听；未初始化时幂等。
  Future<void> dispose();
}

/// Windows 托盘图标资产（ICO，tray_manager 以 `LoadImage(IMAGE_ICON)` 加载）。
const String windowsTrayIconAsset = 'assets/branding/little_meme_tray.ico';

/// Linux 宿主托盘图标资产（深色面板用白色单色版，A-M4-05）。
const String linuxTrayIconAsset = 'assets/branding/little_meme_logo_mono_white.png';

/// macOS 宿主托盘图标资产（菜单栏用黑色模板图；未真机验证外观）。
const String macosTrayIconAsset = 'assets/branding/little_meme_logo_mono_black.png';

/// 桌面端实现：`tray_manager`（FR-M4-05 / D-M4-06）。
final class DesktopTrayService implements TrayService, TrayListener {
  DesktopTrayService({required this.iconAsset});

  /// 托盘图标资产路径（相对 `flutter_assets`，由 tray_manager 解析）。
  final String iconAsset;

  VoidCallback? _onOpenMain;
  VoidCallback? _onExit;
  bool _initialized = false;

  @override
  bool get isSupported => true;

  @override
  Future<void> init({
    required TrayMenuLabels labels,
    required VoidCallback onOpenMain,
    required VoidCallback onExit,
  }) async {
    if (_initialized) {
      _onOpenMain = onOpenMain;
      _onExit = onExit;
      return;
    }
    _onOpenMain = onOpenMain;
    _onExit = onExit;
    trayManager.addListener(this);
    try {
      await trayManager.setIcon(iconAsset);
      await trayManager.setToolTip(labels.tooltip);
      await trayManager.setContextMenu(
        Menu(
          items: [
            MenuItem(key: 'open_main', label: labels.openMain),
            MenuItem(key: 'exit', label: labels.exit),
          ],
        ),
      );
      _initialized = true;
    } catch (_) {
      trayManager.removeListener(this);
      rethrow;
    }
  }

  @override
  Future<void> dispose() async {
    if (!_initialized) {
      return;
    }
    _initialized = false;
    trayManager.removeListener(this);
    await trayManager.destroy();
  }

  @override
  void onTrayIconMouseDown() => _onOpenMain?.call();

  @override
  void onTrayIconMouseUp() {}

  @override
  void onTrayIconRightMouseDown() => unawaited(trayManager.popUpContextMenu());

  @override
  void onTrayIconRightMouseUp() {}

  @override
  void onTrayMenuItemClick(MenuItem menuItem) {
    switch (menuItem.key) {
      case 'open_main':
        _onOpenMain?.call();
      case 'exit':
        _onExit?.call();
    }
  }
}

/// 非桌面平台：不支持托盘。
final class UnsupportedTrayService implements TrayService {
  const UnsupportedTrayService();

  @override
  bool get isSupported => false;

  @override
  Future<void> init({
    required TrayMenuLabels labels,
    required VoidCallback onOpenMain,
    required VoidCallback onExit,
  }) async {}

  @override
  Future<void> dispose() async {}
}

/// 按平台选择实现；与 [trayServiceProvider] 分离以便单测。
TrayService trayServiceFor({
  required bool isWindows,
  required bool isLinux,
  bool isMacOS = false,
}) {
  if (isWindows) {
    return DesktopTrayService(iconAsset: windowsTrayIconAsset);
  }
  if (isLinux) {
    return DesktopTrayService(iconAsset: linuxTrayIconAsset);
  }
  if (isMacOS) {
    return DesktopTrayService(iconAsset: macosTrayIconAsset);
  }
  return const UnsupportedTrayService();
}

final trayServiceProvider = Provider<TrayService>(
  (ref) => trayServiceFor(
    isWindows: Platform.isWindows,
    isLinux: Platform.isLinux,
    isMacOS: Platform.isMacOS,
  ),
);
