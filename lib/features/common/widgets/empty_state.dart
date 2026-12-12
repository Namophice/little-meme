import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

/// 通用空状态：图形 + 标题 + 说明 + 可选主按钮。
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.actionIcon,
    this.onAction,
  });

  final Glyph icon;
  final String title;
  final String message;
  final String? actionLabel;
  final Glyph? actionIcon;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final actionLabel = this.actionLabel;
    final onAction = this.onAction;
    return NullStatus(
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
  }
}

class _GlyphIllustration implements Illustration {
  const _GlyphIllustration(this.glyph);

  @override
  final Glyph glyph;

  @override
  bool get isError => false;
}
