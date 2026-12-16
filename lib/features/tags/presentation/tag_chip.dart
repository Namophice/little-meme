import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../../app/l10n/generated/app_localizations.dart';
import '../../../core/db/daos/tag_dao.dart';

/// 标签胶囊 chip（tags-polish.md §2.2 / D-TP02）：tint 底 + 1 px 描边 +
/// 8 px 色点 + 名称 + 计数徽标。悬停描边切主色、填充加深，按下缩放 0.97，
/// 均不改尺寸，避免流式排布抖动（R-TP03）。
class TagChip extends StatefulWidget {
    const TagChip({super.key, required this.item, required this.onPressed});

    /// 展示的标签与关联计数。
    final TagWithCount item;

    /// 单击 chip 打开操作菜单（§2.3 / D-TP03）。
    final VoidCallback onPressed;

    /// chip 填充（§2.2）：有颜色 = 固定色 14%（悬停 20%）叠加主题画布，
    /// 无颜色 = 主题默认表面。独立静态方法供对比度单测直接调用。
    static Color fillFor(ColorScheme scheme, int? argb, {bool hovered = false}) {
        if (argb == null) {
            return scheme.surfaceContainerLow;
        }
        return Color.alphaBlend(
            Color(argb).withValues(alpha: hovered ? 0.20 : 0.14),
            scheme.surfaceContainerLowest,
        );
    }

    /// chip 描边（§2.2）：有颜色 = 固定色 70%，无颜色 = 主题 outlineVariant；
    /// 悬停一律主题 primary。
    static Color outlineFor(
        ColorScheme scheme,
        int? argb, {
        bool hovered = false,
    }) {
        if (hovered) {
            return scheme.primary;
        }
        return argb == null
            ? scheme.outlineVariant
            : Color(argb).withValues(alpha: 0.7);
    }

    @override
    State<TagChip> createState() => _TagChipState();
}

class _TagChipState extends State<TagChip> {
    bool _hovered = false;
    bool _focused = false;
    bool _pressed = false;

    @override
    Widget build(BuildContext context) {
        final scheme = Theme.of(context).colorScheme;
        final l10n = AppLocalizations.of(context);
        final isMobile = ViewScope.isMobileOf(context);
        final argb = widget.item.tag.color;

        // 焦点环沿用现有规则（§2.2）：2 px primary 外环；围绕胶囊本体绘制，
        // 不随移动端热区 padding 外扩。
        final ringed = DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: ShapeDecoration(
                shape: AppShape.full.copyWith(
                    side: _focused
                        ? focusRingSide(scheme, standsOff: true)
                        : BorderSide.none,
                ),
            ),
            child: _capsule(context, scheme, l10n, argb, isMobile),
        );

        // 移动端上下各 4 px 透明 padding 把触控热区扩到 ≥ 44 px（§2.2）。
        final target = isMobile
            ? Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: ringed,
            )
            : ringed;

        final pressRegion = PressRegion(
            onTap: widget.onPressed,
            onHover: (hovered) => setState(() => _hovered = hovered),
            onPressedChanged: (pressed) => setState(() => _pressed = pressed),
            onFocusChange: (focused) => setState(() => _focused = focused),
            excludeFromSemantics: true,
            child: target,
        );

        final chip = Semantics(
            container: true,
            button: true,
            excludeSemantics: true,
            // 读屏播报「标签 猫，128 张」（§2.3）；名词复用现有文案键。
            label: '${l10n.multiSelectTag} ${widget.item.tag.name}',
            value: l10n.tagsCount(widget.item.count),
            onTap: widget.onPressed,
            child: pressRegion,
        );

        // tooltip 仅桌面提示可打开操作（§2.3）；挂在语义容器之外，
        // 避免提示语义被 excludeSemantics 吞掉。
        return isMobile
            ? chip
            : Tooltip(message: l10n.tagsActionsTooltip, child: chip);
    }

    /// 胶囊本体（§2.2）：可视高度桌面 32 / 移动 36，色点 + 名称 + 计数徽标。
    Widget _capsule(
        BuildContext context,
        ColorScheme scheme,
        AppLocalizations l10n,
        int? argb,
        bool isMobile,
    ) {
        return AnimatedScale(
            // 按下缩放 0.97（§2.2 状态）。
            scale: _pressed ? 0.97 : 1,
            duration: const Duration(milliseconds: 100),
            child: Container(
                height: isMobile ? 36 : 32,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: ShapeDecoration(
                    color: TagChip.fillFor(scheme, argb, hovered: _hovered),
                    shape: AppShape.full.copyWith(
                        side: BorderSide(
                            color: TagChip.outlineFor(
                                scheme,
                                argb,
                                hovered: _hovered,
                            ),
                            width: 1,
                        ),
                    ),
                ),
                child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                        Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                                color: argb == null
                                    ? scheme.outline
                                    : Color(argb),
                                shape: BoxShape.circle,
                            ),
                        ),
                        const SizedBox(width: 6),
                        ConstrainedBox(
                            // 防止超长标签名独占整行（§2.2）。
                            constraints: const BoxConstraints(maxWidth: 220),
                            child: Text(
                                widget.item.tag.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                // 文字恒用主题前景（§2.5）：固定 10 色只作
                                // 填充 / 色点，不作文字色。
                                style: AppTextStyle.subheadline.of(context)
                                    .copyWith(
                                        fontWeight: FontWeight.w500,
                                        color: scheme.onSurface,
                                    ),
                            ),
                        ),
                        const SizedBox(width: 6),
                        _countBadge(context, l10n, scheme),
                    ],
                ),
            ),
        );
    }

    /// 计数徽标（§2.2）：高 18 胶囊、比 chip 填充高一档的表面色作底，
    /// 11 px Medium 等宽数字 + 「张」，前景 onSurfaceVariant。
    Widget _countBadge(
        BuildContext context,
        AppLocalizations l10n,
        ColorScheme scheme,
    ) {
        return Container(
            height: 18,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            alignment: Alignment.center,
            decoration: BoxDecoration(
                color: SurfaceLevel.inset.colorOf(scheme),
                borderRadius: AppRadius.full,
            ),
            child: Text(
                l10n.tagsCount(widget.item.count),
                style: AppTextStyle.caption2.of(context).copyWith(
                    fontWeight: FontWeight.w500,
                    color: scheme.onSurfaceVariant,
                ).toTabular,
            ),
        );
    }
}
