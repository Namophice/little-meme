import '../platform_services.dart';
import '../super_clipboard_writer.dart';

/// Android 端系统集成实现。
///
/// 剪贴板：`super_clipboard` 写入原文件字节 + PNG（D-C04）。
/// M4 计划：通过 `FileProvider` 暴露缓存副本，使用 `share_plus` 调起系统分享；
/// 动图分享原文件以保留动画。
final class AndroidPlatformServices implements PlatformServices {
  const AndroidPlatformServices();

  @override
  bool get supportsQuickPanel => false;

  @override
  bool get supportsSystemShare => true;

  @override
  Future<void> copyImage(String absolutePath) =>
      writeImageToClipboard(absolutePath);

  @override
  Future<void> shareImage(String absolutePath) async {
    throw UnimplementedError('Android system share lands in M4.');
  }
}
