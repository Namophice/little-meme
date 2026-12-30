import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

import '../progress_lock.dart';

/// 带进度弹框的统一关闭守卫（Issue #31 / PDG 系列）。
///
/// 在 [locked] 为 true 时同时阻断四条关闭路径：
/// 1. [PopScope] 拦截 Android 返回键与 [Navigator.maybePop]；
/// 2. [Focus] 拦截 ESC 的按下 / 长按，既阻止关闭弹框也防止事件穿透到底层页
///    （如 [LibraryPage] 的 ESC 处理）；
/// 3. `prism_ui` 的 `FormSheetRoute` / `SnapSheetRoute` 将 `barrierDismissible`
///    硬编码为 true，故读取 [SheetDismissScope] 注册空回调吞掉遮罩点击，解锁时
///    还原为 null；
/// 4. 生命周期内对 [progressLockProvider] 加锁 / 解锁，供桌面窗口关闭、托盘退出
///    与唤起切页等全局出口拦截。
///
/// 加锁经首帧后延迟执行、解锁经微任务延迟执行，避免在构建 / 卸载阶段同步修改
/// Provider 触发断言；`acquire` / `release` 本身幂等，重复调用无副作用。
class DialogCloseGuard extends ConsumerStatefulWidget {
  const DialogCloseGuard({
    super.key,
    required this.locked,
    required this.lockKey,
    required this.child,
  });

  final bool locked;
  final String lockKey;
  final Widget child;

  @override
  ConsumerState<DialogCloseGuard> createState() => _DialogCloseGuardState();
}

class _DialogCloseGuardState extends ConsumerState<DialogCloseGuard> {
  ValueNotifier<SheetDismissHandler?>? _dismissScope;

  /// 缓存 notifier 引用：`dispose` 阶段 `ref.read` 不安全，需在 initState 预取。
  late final ProgressLockController _lock;

  static Future<void> _swallowDismiss() async {}

  @override
  void initState() {
    super.initState();
    _lock = ref.read(progressLockProvider.notifier);
    if (widget.locked) {
      _defer(_acquire);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = SheetDismissScope.of(context);
    if (!identical(scope, _dismissScope)) {
      _dismissScope = scope;
      _applySheetDismiss();
    }
  }

  @override
  void didUpdateWidget(covariant DialogCloseGuard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.locked != widget.locked) {
      _defer(widget.locked ? _acquire : _release);
      _applySheetDismiss();
    }
  }

  @override
  void dispose() {
    if (widget.locked) {
      _release();
    }
    super.dispose();
  }

  void _defer(VoidCallback callback) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        callback();
      }
    });
  }

  void _acquire() {
    _lock.acquire(widget.lockKey);
  }

  void _release() {
    _lock.release(widget.lockKey);
  }

  void _applySheetDismiss() {
    final scope = _dismissScope;
    if (scope == null) {
      return;
    }
    if (widget.locked) {
      if (!identical(scope.value, _swallowDismiss)) {
        scope.value = _swallowDismiss;
      }
    } else if (identical(scope.value, _swallowDismiss)) {
      scope.value = null;
    }
  }

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    if (!widget.locked) {
      return KeyEventResult.ignored;
    }
    if (event is KeyDownEvent || event is KeyRepeatEvent) {
      if (event.logicalKey == LogicalKeyboardKey.escape) {
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !widget.locked,
      child: Focus(
        onKeyEvent: _onKeyEvent,
        child: widget.child,
      ),
    );
  }
}

/// 「进行中置灰 → 终态可用」的安全按钮（Issue #31 / PDG 系列）。
///
/// `prism_ui` 按钮在 `onPressed` 于 null ↔ 非空之间自翻转会在重建中触发
/// `!_dirty` 断言（见 `tag_picker_panel.dart` / `hotkey_recorder_dialog.dart`
/// 先例），故保持 `onPressed` 恒非空，改由 [Opacity] + [IgnorePointer] +
/// [Semantics] 实现置灰与不可点击，视觉、语义与交互三态一致且零崩溃。
class SafeEnabledButton extends StatelessWidget {
  const SafeEnabledButton({
    super.key,
    required this.enabled,
    required this.onPressed,
    required this.label,
    this.primary = false,
  });

  final bool enabled;
  final VoidCallback onPressed;
  final String label;

  /// true 用 [FilledButton]（主按钮），false 用 [OutlinedButton]。
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final button = primary
        ? FilledButton(onPressed: onPressed, child: Text(label))
        : OutlinedButton(onPressed: onPressed, child: Text(label));
    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: IgnorePointer(
        ignoring: !enabled,
        child: Semantics(
          enabled: enabled,
          button: true,
          child: button,
        ),
      ),
    );
  }
}

/// 打开一个「打开即锁定、终态也仅限按钮关闭」的带进度弹框。
///
/// 内部以 `dismissible: false` 关闭遮罩点击，再叠加 [DialogCloseGuard] 拦截 ESC、
/// Android 返回键并加全局进度锁；关闭由调用方在终态结果态经 `Navigator.pop`
/// 主动完成。
Future<T?> showLockedProgressDialog<T>({
  required BuildContext context,
  required String lockKey,
  required Widget child,
}) {
  return showFloatingDialog<T>(
    context: context,
    dismissible: false,
    child: DialogCloseGuard(
      locked: true,
      lockKey: lockKey,
      child: child,
    ),
  );
}
