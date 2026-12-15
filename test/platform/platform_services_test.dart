import 'dart:io' show FileSystemException;

import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/platform/android/android_platform_services.dart';
import 'package:little_meme/platform/platform_services.dart';
import 'package:little_meme/platform/windows/windows_platform_services.dart';

void main() {
  group('platformServicesFor（D-C04 平台矩阵）', () {
    test('Windows → WindowsPlatformServices，剪贴板可用', () {
      final services = platformServicesFor(
        isWindows: true,
        isAndroid: false,
        isLinux: false,
      );
      expect(services, isA<WindowsPlatformServices>());
      expect(services.supportsQuickPanel, isTrue);
    });

    test('Android → AndroidPlatformServices，剪贴板可用', () {
      final services = platformServicesFor(
        isWindows: false,
        isAndroid: true,
        isLinux: false,
      );
      expect(services, isA<AndroidPlatformServices>());
      expect(services.supportsSystemShare, isTrue);
    });

    test('Android shareImage：文件不存在抛 FileSystemException（M4 分享口径）', () async {
      final services = platformServicesFor(
        isWindows: false,
        isAndroid: true,
        isLinux: false,
      );
      expect(
        () => services.shareImage('/nonexistent/meme.png'),
        throwsA(isA<FileSystemException>()),
      );
    });

    test('Linux → LinuxPlatformServices（Q55：开发/测试宿主一并落地）', () {
      final services = platformServicesFor(
        isWindows: false,
        isAndroid: false,
        isLinux: true,
      );
      expect(services, isA<LinuxPlatformServices>());
      expect(services.supportsQuickPanel, isFalse);
      expect(services.supportsSystemShare, isFalse);
    });

    test('其他平台 → UnsupportedPlatformServices', () {
      final services = platformServicesFor(
        isWindows: false,
        isAndroid: false,
        isLinux: false,
      );
      expect(services, isA<UnsupportedPlatformServices>());
    });
  });
}
