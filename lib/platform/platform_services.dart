import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'android/android_platform_services.dart';
import 'windows/windows_platform_services.dart';

/// 平台差异收敛在这一层；功能实现分散在 M4 完成。
abstract interface class PlatformServices {
  bool get supportsQuickPanel;

  bool get supportsSystemShare;

  /// 将图片写入系统剪贴板。
  Future<void> copyImage(String absolutePath);

  /// 调起系统分享面板。
  Future<void> shareImage(String absolutePath);
}

final class UnsupportedPlatformServices implements PlatformServices {
  const UnsupportedPlatformServices();

  @override
  bool get supportsQuickPanel => false;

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

final platformServicesProvider = Provider<PlatformServices>((ref) {
  if (Platform.isWindows) {
    return const WindowsPlatformServices();
  }
  if (Platform.isAndroid) {
    return const AndroidPlatformServices();
  }
  return const UnsupportedPlatformServices();
});
