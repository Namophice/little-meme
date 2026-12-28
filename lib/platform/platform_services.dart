import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'android/android_platform_services.dart';
import 'super_clipboard_writer.dart';
import 'windows/windows_platform_services.dart';

/// 平台差异收敛在这一层；剪贴板写入已落地（D-C04），系统分享仍在 M4。
abstract interface class PlatformServices {
  bool get supportsSystemShare;

  /// 将图片写入系统剪贴板（原文件字节 + PNG 兜底，见 click-copy.md §3）。
  Future<void> copyImage(String absolutePath);

  /// 调起系统分享面板。
  Future<void> shareImage(String absolutePath);
}

/// Linux 端实现（Q55 / D-C04）：Linux 非目标平台，但作为开发与测试宿主
/// 一并落地剪贴板写入。
final class LinuxPlatformServices implements PlatformServices {
  const LinuxPlatformServices();

  @override
  bool get supportsSystemShare => false;

  @override
  Future<void> copyImage(String absolutePath) =>
      writeImageToClipboard(absolutePath);

  @override
  Future<void> shareImage(String absolutePath) async {
    throw UnsupportedError('Linux uses the clipboard, not system share.');
  }
}

/// macOS 端实现：剪贴板复用 `writeImageToClipboard`（实验性支持，未经真机
/// 验证）；系统分享未支持（对标 Linux 口径）。
final class MacosPlatformServices implements PlatformServices {
  const MacosPlatformServices();

  @override
  bool get supportsSystemShare => false;

  @override
  Future<void> copyImage(String absolutePath) =>
      writeImageToClipboard(absolutePath);

  @override
  Future<void> shareImage(String absolutePath) async {
    throw UnsupportedError('macOS uses the clipboard, not system share.');
  }
}

final class UnsupportedPlatformServices implements PlatformServices {
  const UnsupportedPlatformServices();

  @override
  bool get supportsSystemShare => false;

  @override
  Future<void> copyImage(String absolutePath) async {
    throw UnsupportedError(
      'Image clipboard is not supported on this platform.',
    );
  }

  @override
  Future<void> shareImage(String absolutePath) async {
    throw UnsupportedError('System share is not supported on this platform.');
  }
}

/// 按平台标志选择实现；与 [platformServicesProvider] 分离以便单测。
PlatformServices platformServicesFor({
  required bool isWindows,
  required bool isAndroid,
  required bool isLinux,
  bool isMacOS = false,
}) {
  if (isWindows) {
    return const WindowsPlatformServices();
  }
  if (isAndroid) {
    return const AndroidPlatformServices();
  }
  if (isLinux) {
    return const LinuxPlatformServices();
  }
  if (isMacOS) {
    return const MacosPlatformServices();
  }
  return const UnsupportedPlatformServices();
}

final platformServicesProvider = Provider<PlatformServices>(
  (ref) => platformServicesFor(
    isWindows: Platform.isWindows,
    isAndroid: Platform.isAndroid,
    isLinux: Platform.isLinux,
    isMacOS: Platform.isMacOS,
  ),
);
