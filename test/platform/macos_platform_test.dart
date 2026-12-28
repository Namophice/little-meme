import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/platform/autostart_service.dart';
import 'package:little_meme/platform/font_service.dart';
import 'package:little_meme/platform/hotkey_service.dart';
import 'package:little_meme/platform/macos/macos_font_service.dart';
import 'package:little_meme/platform/tray_service.dart';

/// macOS 平台分支（D-PKG-01 / D-PKG-08，实验性支持）：工厂映射、LaunchAgent
/// 自启动 plist 读写、meta 修饰键显示名、通用字体族。真机行为（托盘 / 热键 /
/// 剪贴板粘贴 / LaunchAgent 加载）列为「未验证 / 待补」（D-PKG-07）。
void main() {
  group('工厂映射（isMacOS: true）', () {
    test('hotkeyServiceFor → DesktopHotkeyService', () {
      final service = hotkeyServiceFor(
        isWindows: false,
        isLinux: false,
        isMacOS: true,
      );
      expect(service, isA<DesktopHotkeyService>());
    });

    test('trayServiceFor → DesktopTrayService（macOS 托盘图标资产）', () {
      final service = trayServiceFor(
        isWindows: false,
        isLinux: false,
        isMacOS: true,
      );
      expect(service, isA<DesktopTrayService>());
      expect((service as DesktopTrayService).iconAsset, macosTrayIconAsset);
    });

    test('autostartServiceFor → MacosAutostartService', () {
      final service = autostartServiceFor(
        isWindows: false,
        isLinux: false,
        isMacOS: true,
      );
      expect(service, isA<MacosAutostartService>());
      expect(service.isSupported, isTrue);
    });

    test('macOS 字体服务通用族映射', () {
      const service = MacosSystemFontService();
      final families = service.genericFamilies();
      expect(
        families.map((family) => family.family),
        containsAll(['PingFang SC', 'Songti SC', 'Menlo']),
      );
      expect(service.platformDefaultFamily, 'PingFang SC');
      expect(service, isA<SystemFontService>());
    });
  });

  group('MacosAutostartService（LaunchAgent plist）', () {
    test('开启写 plist（含 Label / ProgramArguments）、关闭删除', () async {
      final temp = Directory.systemTemp.createTempSync('macos-autostart-');
      addTearDown(() {
        if (temp.existsSync()) {
          temp.deleteSync(recursive: true);
        }
      });

      final service = MacosAutostartService(homeDirectory: temp.path);
      expect(await service.isEnabled(), isFalse);

      expect(await service.setEnabled(true), isTrue);
      expect(await service.isEnabled(), isTrue);

      final plist = File(
        '${temp.path}/Library/LaunchAgents/icu.namophice.littlememe.plist',
      );
      expect(plist.existsSync(), isTrue);
      final content = plist.readAsStringSync();
      expect(content, contains('icu.namophice.littlememe'));
      expect(content, contains('ProgramArguments'));
      expect(content, contains('RunAtLoad'));

      expect(await service.setEnabled(false), isTrue);
      expect(await service.isEnabled(), isFalse);
      expect(plist.existsSync(), isFalse);
    });
  });

  group('HotkeyCombo meta 修饰键显示名', () {
    test('meta 在 macOS 显示 Cmd、其余平台显示 Win', () {
      expect(
        HotkeyModifierToken.meta.displayLabelFor(isMacOS: false),
        'Win',
      );
      expect(
        HotkeyModifierToken.meta.displayLabelFor(isMacOS: true),
        'Cmd',
      );
    });

    test('组合显示串平台感知（修饰键顺序 ctrl < alt < shift < meta）', () {
      final combo = HotkeyCombo(
        modifiers: {HotkeyModifierToken.meta, HotkeyModifierToken.ctrl},
        keyToken: 'm',
      );
      expect(combo.displayLabelFor(isMacOS: false), 'Ctrl + Win + M');
      expect(combo.displayLabelFor(isMacOS: true), 'Ctrl + Cmd + M');
    });
  });
}
