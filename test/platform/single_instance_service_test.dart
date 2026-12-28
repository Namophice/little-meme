import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/platform/single_instance_service.dart';

/// 单实例服务（FR-UX02）：平台工厂选择（Windows 命名事件 / Unix socket /
/// 其余不限制）。平台实现的真实行为需在对应系统上手工冒烟（R-UX / A-UX05）。
void main() {
  test('非桌面平台返回 Unsupported（始终按首实例）', () async {
    final service = singleInstanceServiceFor(
      isWindows: false,
      isLinux: false,
    );
    expect(service, isA<UnsupportedSingleInstanceService>());
    expect(await service.acquire(), isTrue);
  });

  test('Linux 返回 UnixSocketSingleInstanceService（实验性支持）', () {
    final service = singleInstanceServiceFor(
      isWindows: false,
      isLinux: true,
    );
    expect(service, isA<UnixSocketSingleInstanceService>());
  });

  test('macOS 返回 UnixSocketSingleInstanceService（实验性支持）', () {
    final service = singleInstanceServiceFor(
      isWindows: false,
      isLinux: false,
      isMacOS: true,
    );
    expect(service, isA<UnixSocketSingleInstanceService>());
  });

  test('Windows 返回 WindowsSingleInstanceService（命名事件）', () {
    final service = singleInstanceServiceFor(
      isWindows: true,
      isLinux: false,
    );
    expect(service, isA<WindowsSingleInstanceService>());
  });
}
