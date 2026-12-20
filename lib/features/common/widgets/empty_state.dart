import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

/// 通用空状态：图形 + 标题 + 说明 + 可选主按钮 + 可选次按钮。
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.actionIcon,
    this.onAction,
    this.secondaryActionLabel,
    this.onSecondaryAction,
  });

  final Glyph icon;
  final String title;
  final String message;
  final String? actionLabel;
  final Glyph? actionIcon;
  final VoidCallback? onAction;
  final String? secondaryActionLabel;
  final VoidCallback? onSecondaryAction;

  @override
  Widget build(BuildContext context) {
    final actionLabel = this.actionLabel;
    final onAction = this.onAction;
    final status = NullStatus(
      label: title,
      description: message,
      illustration: _GlyphIllustration(icon),
      action: actionLabel == null || onAction == null
          ? null
          : FilledButton.icon(
              onPressed: onAction,
              icon: GlyphIcon(actionIcon ?? Glyphs.search),
              label: Text(actionLabel),
            ),
    );
    final secondaryActionLabel = this.secondaryActionLabel;
    final onSecondaryAction = this.onSecondaryAction;
    if (secondaryActionLabel == null || onSecondaryAction == null) {
      return status;
    }
    // NullStatus 仅支持单 action，次按钮在主按钮下方外层组合
    // （interaction-refine §2.1 空库空态线框）。
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        status,
        const SizedBox(height: 8),
        TextButton(
          onPressed: onSecondaryAction,
          child: Text(secondaryActionLabel),
        ),
      ],
    );
  }
}

class _GlyphIllustration implements Illustration {
  const _GlyphIllustration(this.glyph);

  @override
  final Glyph glyph;

  @override
  bool get isError => false;
}
