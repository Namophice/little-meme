import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/app/app_config.dart';
import 'package:little_meme/platform/hotkey_service.dart';

/// `HotkeyCombo` 编解码与校验契约（FR-M4-02 / take-out §4.1）。
void main() {
  group('序列化与解析', () {
    test('序列化按 ctrl < alt < shift < meta 固定顺序', () {
      final combo = HotkeyCombo(
        modifiers: {
          HotkeyModifierToken.shift,
          HotkeyModifierToken.ctrl,
        },
        keyToken: 'm',
      );
      expect(combo.serialized, 'ctrl+shift+m');
      expect(combo.displayLabel, 'Ctrl + Shift + M');
    });

    test('tryParse 往返：大小写、空格、修饰键乱序均规范化', () {
      final combo = HotkeyCombo.tryParse(' Shift +CTRL+ M ');
      expect(combo, isNotNull);
      expect(combo!.serialized, 'ctrl+shift+m');
    });

    test('tryParse 拒绝：空串、单段、纯修饰键、未知主键、重复修饰键', () {
      expect(HotkeyCombo.tryParse(''), isNull);
      expect(HotkeyCombo.tryParse('m'), isNull);
      expect(HotkeyCombo.tryParse('ctrl+shift'), isNull);
      expect(HotkeyCombo.tryParse('ctrl+unknown'), isNull);
      expect(HotkeyCombo.tryParse('ctrl+ctrl+m'), isNull);
      expect(HotkeyCombo.tryParse('ctrl++m'), isNull);
    });

    test('缺省组合为 Ctrl+Shift+M（D-023，单一来源 AppConfig）', () {
      expect(AppConfig.defaultHotkeyCombo, 'ctrl+shift+m');
      expect(
        HotkeyCombo.tryParse(AppConfig.defaultHotkeyCombo)!.serialized,
        'ctrl+shift+m',
      );
    });
  });

  group('构造校验', () {
    test('无修饰键抛 ArgumentError（纯主键不可作全局热键）', () {
      expect(
        () => HotkeyCombo(modifiers: const {}, keyToken: 'm'),
        throwsArgumentError,
      );
    });

    test('白名单外主键抛 ArgumentError', () {
      expect(
        () => HotkeyCombo(
          modifiers: {HotkeyModifierToken.ctrl},
          keyToken: 'nope',
        ),
        throwsArgumentError,
      );
    });

    test('白名单覆盖字母 / 数字 / F 键 / 方向键', () {
      for (final token in ['a', 'z', '0', '9', 'f1', 'f12', 'up', 'space']) {
        expect(hotkeyKeyTokens.containsKey(token), isTrue, reason: token);
      }
    });
  });

  group('按键事件构造', () {
    test('fromLogicalKey 映射主键与修饰键', () {
      final combo = HotkeyCombo.fromLogicalKey(
        LogicalKeyboardKey.keyM,
        {HotkeyModifierToken.ctrl, HotkeyModifierToken.shift},
      );
      expect(combo, isNotNull);
      expect(combo!.serialized, 'ctrl+shift+m');
      expect(combo.logicalKey, LogicalKeyboardKey.keyM);
    });

    test('纯修饰键 / 无修饰键 / 白名单外主键返回 null（FR-M4-02）', () {
      expect(
        HotkeyCombo.fromLogicalKey(LogicalKeyboardKey.controlLeft, {
          HotkeyModifierToken.ctrl,
        }),
        isNull,
      );
      expect(HotkeyCombo.fromLogicalKey(LogicalKeyboardKey.keyM, const {}), isNull);
      expect(
        HotkeyCombo.fromLogicalKey(LogicalKeyboardKey.f13, {
          HotkeyModifierToken.ctrl,
        }),
        isNull,
      );
    });
  });

  group('相等性', () {
    test('同组合等价、可作 map 键', () {
      final a = HotkeyCombo.tryParse('ctrl+shift+m')!;
      final b = HotkeyCombo.tryParse('shift+ctrl+m')!;
      expect(a, b);
      expect(a.hashCode, b.hashCode);
    });
  });
}
