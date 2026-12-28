import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey, PlatformException;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hotkey_manager/hotkey_manager.dart';

import '../core/logging/app_logger.dart';

/// 修饰键 token（[HotkeyCombo] 的组成部分）；序列化用 [name]。
enum HotkeyModifierToken {
  ctrl,
  alt,
  shift,
  meta;

  /// 显示串片段（设置页与录制控件）；meta 在 Windows / Linux 显示 `Win`。
  String get displayLabel => displayLabelFor(isMacOS: false);

  /// 平台感知显示名：meta 在 macOS 显示 `Cmd`（Command），其余平台 `Win`。
  String displayLabelFor({required bool isMacOS}) => switch (this) {
    HotkeyModifierToken.ctrl => 'Ctrl',
    HotkeyModifierToken.alt => 'Alt',
    HotkeyModifierToken.shift => 'Shift',
    HotkeyModifierToken.meta => isMacOS ? 'Cmd' : 'Win',
  };
}

/// 支持的主键 token → [LogicalKeyboardKey]（FR-M4-02 录制白名单）。
///
/// token 全小写：单字符（字母 / 数字 / 标点）或语义名（`f1`、`space`…）。
const Map<String, LogicalKeyboardKey> hotkeyKeyTokens = {
  'a': LogicalKeyboardKey.keyA,
  'b': LogicalKeyboardKey.keyB,
  'c': LogicalKeyboardKey.keyC,
  'd': LogicalKeyboardKey.keyD,
  'e': LogicalKeyboardKey.keyE,
  'f': LogicalKeyboardKey.keyF,
  'g': LogicalKeyboardKey.keyG,
  'h': LogicalKeyboardKey.keyH,
  'i': LogicalKeyboardKey.keyI,
  'j': LogicalKeyboardKey.keyJ,
  'k': LogicalKeyboardKey.keyK,
  'l': LogicalKeyboardKey.keyL,
  'm': LogicalKeyboardKey.keyM,
  'n': LogicalKeyboardKey.keyN,
  'o': LogicalKeyboardKey.keyO,
  'p': LogicalKeyboardKey.keyP,
  'q': LogicalKeyboardKey.keyQ,
  'r': LogicalKeyboardKey.keyR,
  's': LogicalKeyboardKey.keyS,
  't': LogicalKeyboardKey.keyT,
  'u': LogicalKeyboardKey.keyU,
  'v': LogicalKeyboardKey.keyV,
  'w': LogicalKeyboardKey.keyW,
  'x': LogicalKeyboardKey.keyX,
  'y': LogicalKeyboardKey.keyY,
  'z': LogicalKeyboardKey.keyZ,
  '0': LogicalKeyboardKey.digit0,
  '1': LogicalKeyboardKey.digit1,
  '2': LogicalKeyboardKey.digit2,
  '3': LogicalKeyboardKey.digit3,
  '4': LogicalKeyboardKey.digit4,
  '5': LogicalKeyboardKey.digit5,
  '6': LogicalKeyboardKey.digit6,
  '7': LogicalKeyboardKey.digit7,
  '8': LogicalKeyboardKey.digit8,
  '9': LogicalKeyboardKey.digit9,
  'f1': LogicalKeyboardKey.f1,
  'f2': LogicalKeyboardKey.f2,
  'f3': LogicalKeyboardKey.f3,
  'f4': LogicalKeyboardKey.f4,
  'f5': LogicalKeyboardKey.f5,
  'f6': LogicalKeyboardKey.f6,
  'f7': LogicalKeyboardKey.f7,
  'f8': LogicalKeyboardKey.f8,
  'f9': LogicalKeyboardKey.f9,
  'f10': LogicalKeyboardKey.f10,
  'f11': LogicalKeyboardKey.f11,
  'f12': LogicalKeyboardKey.f12,
  'space': LogicalKeyboardKey.space,
  'tab': LogicalKeyboardKey.tab,
  'enter': LogicalKeyboardKey.enter,
  'escape': LogicalKeyboardKey.escape,
  'up': LogicalKeyboardKey.arrowUp,
  'down': LogicalKeyboardKey.arrowDown,
  'left': LogicalKeyboardKey.arrowLeft,
  'right': LogicalKeyboardKey.arrowRight,
  'home': LogicalKeyboardKey.home,
  'end': LogicalKeyboardKey.end,
  'pageup': LogicalKeyboardKey.pageUp,
  'pagedown': LogicalKeyboardKey.pageDown,
  'insert': LogicalKeyboardKey.insert,
  'delete': LogicalKeyboardKey.delete,
  'backquote': LogicalKeyboardKey.backquote,
  'minus': LogicalKeyboardKey.minus,
  'equal': LogicalKeyboardKey.equal,
  'bracketleft': LogicalKeyboardKey.bracketLeft,
  'bracketright': LogicalKeyboardKey.bracketRight,
  'backslash': LogicalKeyboardKey.backslash,
  'semicolon': LogicalKeyboardKey.semicolon,
  'quote': LogicalKeyboardKey.quote,
  'comma': LogicalKeyboardKey.comma,
  'period': LogicalKeyboardKey.period,
  'slash': LogicalKeyboardKey.slash,
};

/// 非单字符主键的显示名（`displayLabel` 用）。
const Map<String, String> _keyTokenDisplayNames = {
  'space': 'Space',
  'tab': 'Tab',
  'enter': 'Enter',
  'escape': 'Esc',
  'up': '↑',
  'down': '↓',
  'left': '←',
  'right': '→',
  'home': 'Home',
  'end': 'End',
  'pageup': 'PageUp',
  'pagedown': 'PageDown',
  'insert': 'Insert',
  'delete': 'Delete',
  'backquote': '`',
  'minus': '-',
  'equal': '=',
  'bracketleft': '[',
  'bracketright': ']',
  'backslash': r'\',
  'semicolon': ';',
  'quote': "'",
  'comma': ',',
  'period': '.',
  'slash': '/',
};

/// 全局快捷键组合值对象（FR-M4-01 / FR-M4-02）。
///
/// 序列化格式 `ctrl+shift+m`：修饰键固定 `ctrl < alt < shift < meta` 顺序、
/// 全小写；[displayLabel] 用 `Ctrl + Shift + M`。纯修饰键组合不合法。
@immutable
class HotkeyCombo {
  HotkeyCombo({
    required Set<HotkeyModifierToken> modifiers,
    required this.keyToken,
  }) : modifiers = _orderedModifiers(modifiers) {
    if (modifiers.isEmpty) {
      throw ArgumentError.value(
        modifiers,
        'modifiers',
        '参数 - 快捷键组合必须包含至少一个修饰键。',
      );
    }
    if (!hotkeyKeyTokens.containsKey(keyToken)) {
      throw ArgumentError.value(keyToken, 'keyToken', '参数 - 不支持的主键。');
    }
  }

  /// 修饰键按 [HotkeyModifierToken] 枚举顺序存储，保证序列化稳定。
  final Set<HotkeyModifierToken> modifiers;

  /// 主键 token（见 [hotkeyKeyTokens]）。
  final String keyToken;

  LogicalKeyboardKey get logicalKey => hotkeyKeyTokens[keyToken]!;

  /// 持久化串（`settings.hotkey_combo`），如 `ctrl+shift+m`。
  String get serialized =>
      [...modifiers.map((modifier) => modifier.name), keyToken].join('+');

  /// 设置页显示串，如 `Ctrl + Shift + M`；meta 在 macOS 显示 `Cmd`。
  String get displayLabel => displayLabelFor(
    isMacOS: defaultTargetPlatform == TargetPlatform.macOS,
  );

  /// 平台感知显示串；[isMacOS] 为 true 时 meta 显示 `Cmd`。
  String displayLabelFor({required bool isMacOS}) => [
    for (final modifier in modifiers)
      modifier.displayLabelFor(isMacOS: isMacOS),
    _keyTokenDisplayNames[keyToken] ?? keyToken.toUpperCase(),
  ].join(' + ');

  /// 解析 [serialized]；格式非法或主键不支持返回 null（不抛）。
  ///
  /// 空片段（如 `ctrl++m`）视为非法，保证持久化串严格可往返。
  static HotkeyCombo? tryParse(String raw) {
    final parts = raw
        .split('+')
        .map((part) => part.trim().toLowerCase())
        .toList(growable: false);
    if (parts.length < 2 || parts.any((part) => part.isEmpty)) {
      return null;
    }
    final keyToken = parts.last;
    if (!hotkeyKeyTokens.containsKey(keyToken)) {
      return null;
    }
    final modifiers = <HotkeyModifierToken>{};
    for (final part in parts.sublist(0, parts.length - 1)) {
      final modifier = HotkeyModifierToken.values.asNameMap()[part];
      if (modifier == null || !modifiers.add(modifier)) {
        return null;
      }
    }
    if (modifiers.isEmpty) {
      return null;
    }
    return HotkeyCombo(modifiers: modifiers, keyToken: keyToken);
  }

  /// 从按键事件构造：主键取 [logicalKey]，修饰键取当前按下的修饰键集合。
  ///
  /// 纯修饰键（主键本身是修饰键）与白名单外的主键返回 null（FR-M4-02）。
  static HotkeyCombo? fromLogicalKey(
    LogicalKeyboardKey key,
    Set<HotkeyModifierToken> pressedModifiers,
  ) {
    final keyToken = hotkeyKeyTokens.entries
        .where((entry) => entry.value == key)
        .map((entry) => entry.key)
        .firstOrNull;
    if (keyToken == null || pressedModifiers.isEmpty) {
      return null;
    }
    return HotkeyCombo(modifiers: pressedModifiers, keyToken: keyToken);
  }

  static Set<HotkeyModifierToken> _orderedModifiers(
    Set<HotkeyModifierToken> modifiers,
  ) {
    return {
      for (final modifier in HotkeyModifierToken.values)
        if (modifiers.contains(modifier)) modifier,
    };
  }

  @override
  bool operator ==(Object other) {
    return other is HotkeyCombo &&
        setEquals(other.modifiers, modifiers) &&
        other.keyToken == keyToken;
  }

  @override
  int get hashCode => Object.hash(Object.hashAllUnordered(modifiers), keyToken);

  @override
  String toString() => 'HotkeyCombo($serialized)';
}

/// 全局热键注册服务（take-out §5.3）：注册 / 注销 / 冲突语义。
///
/// [register] 返回 false 表示组合被占用或系统拒绝（UI 提示并保留旧键）；
/// 同一组合重复注册幂等。[onPressed] 由注册的热键触发（面板 toggle）。
abstract interface class HotkeyService {
  bool get isSupported;

  /// 当前已注册组合；null = 未注册。
  HotkeyCombo? get activeCombo;

  /// 热键按下回调（无参 → 面板 toggle）。
  void Function()? onPressed;

  /// 注册 [combo]；true = 成功（含同组合幂等），false = 冲突 / 失败。
  Future<bool> register(HotkeyCombo combo);

  /// 注销当前组合；未注册时幂等。
  Future<void> unregister();
}

/// 桌面端实现：`hotkey_manager` 系统级注册（Windows 验收，Linux 尽力注册，
/// A-M4-01）。
final class DesktopHotkeyService implements HotkeyService {
  HotKey? _registered;
  HotkeyCombo? _combo;

  @override
  bool get isSupported => true;

  @override
  HotkeyCombo? get activeCombo => _combo;

  @override
  void Function()? onPressed;

  @override
  Future<bool> register(HotkeyCombo combo) async {
    if (_combo == combo && _registered != null) {
      return true;
    }
    final hotKey = HotKey(
      key: combo.logicalKey,
      modifiers: [
        for (final modifier in combo.modifiers)
          switch (modifier) {
            HotkeyModifierToken.ctrl => HotKeyModifier.control,
            HotkeyModifierToken.alt => HotKeyModifier.alt,
            HotkeyModifierToken.shift => HotKeyModifier.shift,
            HotkeyModifierToken.meta => HotKeyModifier.meta,
          },
      ],
      scope: HotKeyScope.system,
    );
    try {
      await HotKeyManager.instance.register(
        hotKey,
        keyDownHandler: (_) => onPressed?.call(),
      );
    } on PlatformException catch (error) {
      // 冲突 / 系统拒绝：旧键保留（FR-M4-02），不抛不崩。
      AppLogger.warning('全局快捷键 ${combo.serialized} 注册失败：${error.message}');
      return false;
    }
    final previous = _registered;
    _registered = hotKey;
    _combo = combo;
    if (previous != null) {
      await HotKeyManager.instance.unregister(previous);
    }
    return true;
  }

  @override
  Future<void> unregister() async {
    final registered = _registered;
    if (registered == null) {
      return;
    }
    _registered = null;
    _combo = null;
    await HotKeyManager.instance.unregister(registered);
  }
}

/// 非桌面平台：不支持全局热键（Android 不涉及，take-out §4.1）。
final class UnsupportedHotkeyService implements HotkeyService {
  @override
  bool get isSupported => false;

  @override
  HotkeyCombo? get activeCombo => null;

  @override
  void Function()? onPressed;

  @override
  Future<bool> register(HotkeyCombo combo) async => false;

  @override
  Future<void> unregister() async {}
}

/// 按平台标志选择实现；与 [hotkeyServiceProvider] 分离以便单测。
HotkeyService hotkeyServiceFor({
  required bool isWindows,
  required bool isLinux,
  bool isMacOS = false,
}) {
  if (isWindows || isLinux || isMacOS) {
    return DesktopHotkeyService();
  }
  return UnsupportedHotkeyService();
}

final hotkeyServiceProvider = Provider<HotkeyService>(
  (ref) => hotkeyServiceFor(
    isWindows: Platform.isWindows,
    isLinux: Platform.isLinux,
    isMacOS: Platform.isMacOS,
  ),
);
