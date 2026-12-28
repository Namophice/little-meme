import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:win32_registry/win32_registry.dart';

import '../core/logging/app_logger.dart';

/// 开机自启动服务契约（FR-UX22 / FR-UX23）：读 / 写 / 移除系统启动项。
///
/// [setEnabled] 返回 false 表示系统侧写入 / 移除失败（UI 回退开关并提示）；
/// 重复设置同一状态幂等。[isEnabled] 读取系统侧当前状态。
abstract interface class AutostartService {
  bool get isSupported;

  /// 写入 / 移除启动项；true = 系统侧已生效，false = 失败。
  Future<bool> setEnabled(bool enabled);

  /// 读取系统侧启动项是否存在（与偏好比对，不一致以系统侧为准）。
  Future<bool> isEnabled();
}

/// Windows：`HKCU\Software\Microsoft\Windows\CurrentVersion\Run` 下写
/// `LittleMeme` 字符串值（当前可执行文件路径）。
final class WindowsAutostartService implements AutostartService {
  static const _runKeyPath = r'Software\Microsoft\Windows\CurrentVersion\Run';
  static const _valueName = 'LittleMeme';

  @override
  bool get isSupported => true;

  @override
  Future<bool> setEnabled(bool enabled) async {
    try {
      final exePath = Platform.resolvedExecutable;
      final key = CURRENT_USER.create(_runKeyPath);
      try {
        if (enabled) {
          key.setValue(_valueName, RegistryValue.string(exePath));
        } else if (key.getValue(_valueName) != null) {
          key.removeValue(_valueName);
        }
      } finally {
        key.close();
      }
      return true;
    } catch (error, stackTrace) {
      AppLogger.error('写入开机自启动项失败', error, stackTrace);
      return false;
    }
  }

  @override
  Future<bool> isEnabled() async {
    try {
      final key = CURRENT_USER.open(_runKeyPath);
      try {
        return key.getValue(_valueName) != null;
      } finally {
        key.close();
      }
    } catch (_) {
      return false;
    }
  }
}

/// Linux：`~/.config/autostart/little-meme.desktop`（XDG autostart）。
final class LinuxAutostartService implements AutostartService {
  static const _desktopFileName = 'little-meme.desktop';

  File get _desktopFile {
    final home = Platform.environment['HOME'];
    final dir = (home != null && home.isNotEmpty)
        ? home
        : Directory.systemTemp.path;
    return File('$dir/.config/autostart/$_desktopFileName');
  }

  @override
  bool get isSupported => true;

  @override
  Future<bool> setEnabled(bool enabled) async {
    try {
      final file = _desktopFile;
      if (enabled) {
        final exePath = Platform.resolvedExecutable;
        await file.parent.create(recursive: true);
        await file.writeAsString(
          '[Desktop Entry]\n'
          'Type=Application\n'
          'Name=Little Meme\n'
          'Exec=$exePath\n'
          'X-GNOME-Autostart-enabled=true\n',
        );
      } else if (await file.exists()) {
        await file.delete();
      }
      return true;
    } catch (error, stackTrace) {
      AppLogger.error('写入开机自启动项失败', error, stackTrace);
      return false;
    }
  }

  @override
  Future<bool> isEnabled() async {
    try {
      return await _desktopFile.exists();
    } catch (_) {
      return false;
    }
  }
}

/// macOS：`~/Library/LaunchAgents/icu.namophice.littlememe.plist`（LaunchAgent）。
///
/// 未签名、未真机验证（D-PKG-02 / D-PKG-07）；LaunchAgent 由 launchd 在用户
/// 登录时加载。写入失败返回 false（沿用「开关回退为关 + 轻提示」语义）。
final class MacosAutostartService implements AutostartService {
  /// 可注入的 home 目录（默认读 `HOME`），供单测在临时目录下验证 plist 读写。
  MacosAutostartService({String? homeDirectory}) : _home = _resolveHome(homeDirectory);

  static const _label = 'icu.namophice.littlememe';
  static const _plistFileName = 'icu.namophice.littlememe.plist';

  final String _home;

  static String _resolveHome(String? injected) {
    if (injected != null && injected.isNotEmpty) {
      return injected;
    }
    final envHome = Platform.environment['HOME'];
    return (envHome != null && envHome.isNotEmpty)
        ? envHome
        : Directory.systemTemp.path;
  }

  File get _plistFile => File('$_home/Library/LaunchAgents/$_plistFileName');

  @override
  bool get isSupported => true;

  @override
  Future<bool> setEnabled(bool enabled) async {
    try {
      final file = _plistFile;
      if (enabled) {
        final exePath = Platform.resolvedExecutable;
        await file.parent.create(recursive: true);
        await file.writeAsString(_plistContent(exePath));
      } else if (await file.exists()) {
        await file.delete();
      }
      return true;
    } catch (error, stackTrace) {
      AppLogger.error('写入开机自启动项失败', error, stackTrace);
      return false;
    }
  }

  String _plistContent(String exePath) => '''
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>$_label</string>
  <key>ProgramArguments</key>
  <array>
    <string>$exePath</string>
  </array>
  <key>RunAtLoad</key>
  <true/>
  <key>KeepAlive</key>
  <false/>
</dict>
</plist>
''';

  @override
  Future<bool> isEnabled() async {
    try {
      return await _plistFile.exists();
    } catch (_) {
      return false;
    }
  }
}

/// 非桌面平台（Android 等）：不支持开机自启动（D-UX21，设置页不显示该项）。
final class UnsupportedAutostartService implements AutostartService {
  @override
  bool get isSupported => false;

  @override
  Future<bool> setEnabled(bool enabled) async => false;

  @override
  Future<bool> isEnabled() async => false;
}

/// 按平台标志选择实现；与 [autostartServiceProvider] 分离以便单测。
AutostartService autostartServiceFor({
  required bool isWindows,
  required bool isLinux,
  bool isMacOS = false,
}) {
  if (isWindows) {
    return WindowsAutostartService();
  }
  if (isLinux) {
    return LinuxAutostartService();
  }
  if (isMacOS) {
    return MacosAutostartService();
  }
  return UnsupportedAutostartService();
}

final autostartServiceProvider = Provider<AutostartService>(
  (ref) => autostartServiceFor(
    isWindows: Platform.isWindows,
    isLinux: Platform.isLinux,
    isMacOS: Platform.isMacOS,
  ),
);
