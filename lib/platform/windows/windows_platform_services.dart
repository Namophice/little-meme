import '../platform_services.dart';

/// Windows 端系统集成占位实现。
///
/// M4 计划：
/// - `hotkey_manager` 注册全局快捷键
/// - `window_manager` 切换快捷面板模式
/// - `super_clipboard` 写入 PNG + DIB
final class WindowsPlatformServices implements PlatformServices {
  const WindowsPlatformServices();

  @override
  bool get supportsQuickPanel => true;

  @override
  bool get supportsSystemShare => false;

  @override
  Future<void> copyImage(String absolutePath) async {
    throw UnimplementedError('Windows clipboard integration lands in M4.');
  }

  @override
  Future<void> shareImage(String absolutePath) async {
    throw UnsupportedError('Windows uses the clipboard, not system share.');
  }
}
