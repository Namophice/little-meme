import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../../app/l10n/generated/app_localizations.dart';
import '../../../platform/hotkey_service.dart';

/// 打开录制式快捷键对话框（FR-M4-02）；取消返回 null。
Future<HotkeyCombo?> showHotkeyRecorderDialog(BuildContext context) {
  return showFloatingDialog<HotkeyCombo>(
    context: context,
    child: const HotkeyRecorderDialog(),
  );
}

/// 录制式快捷键对话框：捕获「修饰键 + 主键」并回显（take-out §4.1）。
///
/// 纯修饰键不接受（等待主键）；无修饰键的主键给提示；Esc 无修饰键时取消。
/// 「确定」按钮回调保持非空 + 内部守卫（prism 按钮 enabled→disabled 自翻转
/// 会崩 `!_dirty`，见 tag_picker_panel 先例）。
class HotkeyRecorderDialog extends StatefulWidget {
  const HotkeyRecorderDialog({super.key});

  @override
  State<HotkeyRecorderDialog> createState() => _HotkeyRecorderDialogState();
}

class _HotkeyRecorderDialogState extends State<HotkeyRecorderDialog> {
  HotkeyCombo? _captured;
  bool _needsModifier = false;

  // LogicalKeyboardKey 重写 ==，不能进 const set。
  static final _modifierKeys = <LogicalKeyboardKey>{
    LogicalKeyboardKey.controlLeft,
    LogicalKeyboardKey.controlRight,
    LogicalKeyboardKey.shiftLeft,
    LogicalKeyboardKey.shiftRight,
    LogicalKeyboardKey.altLeft,
    LogicalKeyboardKey.altRight,
    LogicalKeyboardKey.metaLeft,
    LogicalKeyboardKey.metaRight,
    LogicalKeyboardKey.capsLock,
    LogicalKeyboardKey.fn,
  };

  Set<HotkeyModifierToken> _pressedModifiers() {
    final keyboard = HardwareKeyboard.instance;
    return {
      if (keyboard.isControlPressed) HotkeyModifierToken.ctrl,
      if (keyboard.isAltPressed) HotkeyModifierToken.alt,
      if (keyboard.isShiftPressed) HotkeyModifierToken.shift,
      if (keyboard.isMetaPressed) HotkeyModifierToken.meta,
    };
  }

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) {
      return KeyEventResult.handled;
    }
    final key = event.logicalKey;
    final pressed = _pressedModifiers();
    // Esc（无修饰键）= 取消录制。
    if (key == LogicalKeyboardKey.escape && pressed.isEmpty) {
      Navigator.of(context).pop();
      return KeyEventResult.handled;
    }
    if (_modifierKeys.contains(key)) {
      // 纯修饰键不接受：继续等待主键（FR-M4-02）。
      return KeyEventResult.handled;
    }
    final combo = HotkeyCombo.fromLogicalKey(key, pressed);
    setState(() {
      _captured = combo;
      _needsModifier = combo == null;
    });
    return KeyEventResult.handled;
  }

  void _confirm() {
    final combo = _captured;
    if (combo == null) {
      // 未录到有效组合：保持对话框打开（守卫替代按钮禁用，规避 prism 崩溃）。
      return;
    }
    Navigator.of(context).pop(combo);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      title: l10n.settingsHotkeyRecorderTitle,
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        TextButton(onPressed: _confirm, child: Text(l10n.commonConfirm)),
      ],
      child: Focus(
        autofocus: true,
        onKeyEvent: _handleKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.settingsHotkeyRecording),
            const SizedBox(height: 12),
            Text(
              _captured?.displayLabel ?? l10n.settingsHotkeyRecorderWaiting,
              style: AppTextStyle.subheadline.of(context, emphasized: true),
            ),
            if (_needsModifier) ...[
              const SizedBox(height: 8),
              Text(
                l10n.settingsHotkeyNeedModifier,
                style: TextStyle(color: scheme.error),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
