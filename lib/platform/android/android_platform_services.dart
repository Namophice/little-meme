import '../platform_services.dart';

/// Android 端系统集成占位实现。
///
/// M4 计划：通过 `FileProvider` 暴露缓存副本，使用 `share_plus` 调起系统分享；
/// 动图分享原文件以保留动画。
final class AndroidPlatformServices implements PlatformServices {
  const AndroidPlatformServices();

  @override
  bool get supportsQuickPanel => false;

  @override
  bool get supportsSystemShare => true;

  @override
  Future<void> copyImage(String absolutePath) async {
    throw UnimplementedError('Android clipboard integration lands in M4.');
  }

  @override
  Future<void> shareImage(String absolutePath) async {
    throw UnimplementedError('Android system share lands in M4.');
  }
}
