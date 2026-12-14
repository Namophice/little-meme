import '../platform_services.dart';
import '../super_clipboard_writer.dart';

/// Windows 端系统集成实现。
///
/// 剪贴板：`super_clipboard` 写入原文件字节 + PNG（DIB/DIBV5 由库合成）。
/// M4 计划：
/// - `hotkey_manager` 注册全局快捷键
/// - `window_manager` 切换快捷面板模式
final class WindowsPlatformServices implements PlatformServices {
  const WindowsPlatformServices();

  @override
  bool get supportsQuickPanel => true;

  @override
  bool get supportsSystemShare => false;

  @override
  Future<void> copyImage(String absolutePath) =>
      writeImageToClipboard(absolutePath);

  @override
  Future<void> shareImage(String absolutePath) async {
    throw UnsupportedError('Windows uses the clipboard, not system share.');
  }
}
