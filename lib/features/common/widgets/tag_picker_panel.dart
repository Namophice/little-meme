import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../../app/l10n/generated/app_localizations.dart';
import '../../../app/shell/navigation_destinations.dart';
import '../../../core/db/daos/tag_dao.dart';
import '../../../core/db/database_providers.dart';
import '../../library/application/meme_actions.dart';
import '../../tags/application/tag_management_controller.dart';
import '../../tags/presentation/tag_chip.dart';
import 'banner_feedback.dart';

/// 批量标签面板入口（T-M3-05 / §2.4）：对 [memeIds] 追加 / 移除标签，
/// 单事务提交；提交成功保留多选与选中集（A-M3-13）。
Future<void> showTagPickerPanel(BuildContext context, List<int> memeIds) {
    return showFormSheet<void>(
        context: context,
        builder: (context) => _TagPickerPanel(
            key: const ValueKey('tag_picker_panel'),
            memeIds: memeIds,
        ),
    );
}

/// 针对选中集的标签三态（§2.4）。
enum _TagCoverage { none, partial, included }

class _TagPickerPanel extends ConsumerStatefulWidget {
    const _TagPickerPanel({super.key, required this.memeIds});

    final List<int> memeIds;

    @override
    ConsumerState<_TagPickerPanel> createState() => _TagPickerPanelState();
}

class _TagPickerPanelState extends ConsumerState<_TagPickerPanel> {
    final TextEditingController _searchController = TextEditingController();
    String _search = '';
    bool _removeMode = false;
    final Set<int> _pendingAdd = {};
    final Set<int> _pendingRemove = {};
    Map<int, int> _memeTagCounts = const {};
    String? _nameError;
    bool _submitting = false;

    int get _count => widget.memeIds.length;

    @override
    void initState() {
        super.initState();
        unawaited(_loadCounts());
    }

    @override
    void dispose() {
        _searchController.dispose();
        super.dispose();
    }

    /// 选中集命中各标签的数量，供三态计算（§2.4）。
    Future<void> _loadCounts() async {
        final counts = await ref
            .read(tagDaoProvider)
            .tagCountsForMemes(widget.memeIds);
        if (!mounted) {
            return;
        }
        setState(() => _memeTagCounts = counts);
    }

    _TagCoverage _coverageOf(int tagId) {
        final hit = _memeTagCounts[tagId] ?? 0;
        if (hit == 0) {
            return _TagCoverage.none;
        }
        return hit >= _count ? _TagCoverage.included : _TagCoverage.partial;
    }

    /// 点击标签：追加模式标记待追加，移除模式标记待移除（互斥累积，D-M3-13）。
    void _toggleTag(int tagId) {
        final coverage = _coverageOf(tagId);
        setState(() {
            if (_removeMode) {
                if (coverage == _TagCoverage.none) {
                    return; // 移除模式下「未包含」不可操作。
                }
                if (!_pendingRemove.remove(tagId)) {
                    _pendingRemove.add(tagId);
                    _pendingAdd.remove(tagId);
                }
            } else {
                if (coverage == _TagCoverage.included) {
                    return; // 追加模式下「已含」不可操作。
                }
                if (!_pendingAdd.remove(tagId)) {
                    _pendingAdd.add(tagId);
                    _pendingRemove.remove(tagId);
                }
            }
        });
    }

    /// 回车 / 新建项：精确匹配命中已有标签直接标记，否则二次确认后创建。
    Future<void> _submitNewTag() async {
        final l10n = AppLocalizations.of(context);
        final name = _searchController.text.trim();
        if (name.isEmpty) {
            setState(() => _nameError = l10n.tagsNameEmpty);
            return;
        }
        if (name.length > 64) {
            setState(() => _nameError = l10n.tagsNameTooLong);
            return;
        }
        final all = _allTags(ref.read(tagSummariesProvider));
        TagWithCount? existing;
        for (final item in all) {
            if (item.tag.name == name) {
                existing = item;
                break;
            }
        }
        if (existing != null) {
            // 重名直接命中已有标签不新建（A-M3-05）。
            setState(() {
                _nameError = null;
                _pendingAdd.add(existing!.tag.id);
                _pendingRemove.remove(existing.tag.id);
            });
            return;
        }

        final confirmed = await showFloatingDialog<bool>(
            context: context,
            child: AlertDialog(
                title: l10n.tagPanelCreateConfirm(name),
                actions: [
                    TextButton(
                        onPressed: () => Navigator.of(context).pop(false),
                        child: Text(l10n.commonCancel),
                    ),
                    TextButton(
                        onPressed: () => Navigator.of(context).pop(true),
                        child: Text(l10n.commonConfirm),
                    ),
                ],
            ),
        );
        if (confirmed != true || !mounted) {
            return;
        }
        try {
            final id = await ref.read(tagManagementProvider).createTag(name);
            if (!mounted) {
                return;
            }
            setState(() {
                _nameError = null;
                _searchController.clear();
                _search = '';
                _pendingAdd.add(id);
            });
        } on TagNameException catch (error) {
            if (!mounted) {
                return;
            }
            setState(() => _nameError = _tagNameErrorText(l10n, error));
        } catch (_) {
            if (!mounted) {
                return;
            }
            showAppBanner(
                context,
                l10n.commonErrorMessage,
                BannerLevel.error,
            );
        }
    }

    /// 确定：单事务先追加后移除（D-M3-13）；成功关面板保留多选，失败留在面板。
    Future<void> _submit() async {
        if (_submitting) {
            return;
        }
        if (_pendingAdd.isEmpty && _pendingRemove.isEmpty) {
            Navigator.of(context).pop();
            return;
        }
        setState(() => _submitting = true);
        try {
            await ref.read(memeActionsProvider).applyTagChanges(
                memeIds: widget.memeIds,
                addTagIds: _pendingAdd,
                removeTagIds: _pendingRemove,
            );
            if (!mounted) {
                return;
            }
            final l10n = AppLocalizations.of(context);
            showAppBanner(context, l10n.tagPanelSuccess, BannerLevel.success);
            Navigator.of(context).pop();
        } catch (_) {
            if (!mounted) {
                return;
            }
            setState(() => _submitting = false);
            showAppBanner(
                context,
                AppLocalizations.of(context).commonErrorMessage,
                BannerLevel.error,
            );
        }
    }

    @override
    Widget build(BuildContext context) {
        final l10n = AppLocalizations.of(context);
        final scheme = Theme.of(context).colorScheme;
        final tags = _allTags(ref.watch(tagSummariesProvider));
        final keyword = _search.trim().toLowerCase();
        final visible = keyword.isEmpty
            ? tags
            : [
                for (final item in tags)
                    if (item.tag.name.toLowerCase().contains(keyword)) item,
              ];
        final exactMatch = keyword.isEmpty
            ? null
            : _findByName(tags, _search.trim());

        return Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                    Text(l10n.tagPanelTitle(_count)),
                    const SizedBox(height: 12),
                    SearchField(
                        controller: _searchController,
                        onChanged: (value) => setState(() => _search = value),
                        onSubmitted: () => unawaited(_submitNewTag()),
                        hintText: l10n.tagPanelSearchHint,
                    ),
                    if (_nameError != null)
                        Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                                _nameError!,
                                style: TextStyle(color: scheme.error),
                            ),
                        ),
                    if (keyword.isNotEmpty && exactMatch == null)
                        Card(
                            onPressed: () => unawaited(_submitNewTag()),
                            padding: EdgeInsets.zero,
                            child: ListRow(
                                leading: GlyphIcon(
                                    AppNavigationItem.importAction.glyph,
                                ),
                                title: Text(
                                    l10n.tagPanelCreateItem(_search.trim()),
                                ),
                            ),
                        ),
                    ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 320),
                        child: visible.isEmpty
                            ? Padding(
                                padding: const EdgeInsets.all(16),
                                child: Text(l10n.tagPanelNoTags),
                              )
                            : SingleChildScrollView(
                                // 胶囊流式换行（interaction-refine §2.3）：
                                // 仅标签区内滚动，底部开关与按钮固定。
                                child: Wrap(
                                    spacing: 10,
                                    // 移动端胶囊上下 4 px 热区 padding 抵消
                                    // runSpacing，行间视觉 8 px。
                                    runSpacing: ViewScope.isMobileOf(context)
                                        ? 0
                                        : 8,
                                    children: [
                                        for (final item in visible)
                                            _buildTagPill(item),
                                    ],
                                ),
                              ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                        children: [
                            Switch(
                                value: _removeMode,
                                semanticLabel: l10n.tagPanelRemoveMode,
                                onChanged: (value) =>
                                    setState(() => _removeMode = value),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                                child: Text(
                                    l10n.tagPanelRemoveMode,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                ),
                            ),
                            const Spacer(),
                            TextButton(
                                onPressed: () => Navigator.of(context).pop(),
                                child: Text(l10n.commonCancel),
                            ),
                            const SizedBox(width: 8),
                            // 提交中不把 onPressed 置空：prism 按钮在 enabled 翻转
                            // 的重建里会触发 !_dirty 断言；防重复提交由 _submitting
                            // 守卫完成。
                            FilledButton(
                                onPressed: _submit,
                                child: Text(l10n.commonConfirm),
                            ),
                        ],
                    ),
                ],
            ),
        );
    }

    Widget _buildTagPill(TagWithCount item) {
        final tagId = item.tag.id;
        final coverage = _coverageOf(tagId);
        // 「已含」在追加模式、「未包含」在移除模式不可操作（§2.4）。
        final enabled = _removeMode
            ? coverage != _TagCoverage.none
            : coverage != _TagCoverage.included;
        return _TagPill(
            key: ValueKey('tag_pill_$tagId'),
            item: item,
            coverage: coverage,
            pendingAdd: _pendingAdd.contains(tagId),
            pendingRemove: _pendingRemove.contains(tagId),
            enabled: enabled,
            onTap: () => _toggleTag(tagId),
        );
    }

    List<TagWithCount> _allTags(AsyncValue<List<TagWithCount>> asyncTags) {
        return switch (asyncTags) {
            AsyncData(:final value) => value,
            _ => const <TagWithCount>[],
        };
    }

    TagWithCount? _findByName(List<TagWithCount> tags, String name) {
        for (final item in tags) {
            if (item.tag.name == name) {
                return item;
            }
        }
        return null;
    }
}

/// 面板标签胶囊（interaction-refine §2.3）：几何与配色与标签管理 chip
/// 一致（[TagChip.fillFor] / [TagChip.outlineFor]），但语义为「单击切换
/// 标记」，不带 tooltip 与操作菜单（A-IR07），故不复用 [TagChip] 本体。
class _TagPill extends StatefulWidget {
    const _TagPill({
        super.key,
        required this.item,
        required this.coverage,
        required this.pendingAdd,
        required this.pendingRemove,
        required this.enabled,
        required this.onTap,
    });

    final TagWithCount item;
    final _TagCoverage coverage;
    final bool pendingAdd;
    final bool pendingRemove;

    /// 当前模式是否可操作；不可操作时整体降透明度且不响应点击。
    final bool enabled;
    final VoidCallback onTap;

    @override
    State<_TagPill> createState() => _TagPillState();
}

class _TagPillState extends State<_TagPill> {
    bool _hovered = false;
    bool _focused = false;
    bool _pressed = false;

    @override
    Widget build(BuildContext context) {
        final scheme = Theme.of(context).colorScheme;
        final l10n = AppLocalizations.of(context);
        final isMobile = ViewScope.isMobileOf(context);
        final item = widget.item;
        // 迁移后标签恒有颜色（interaction-refine §2.2），null 仅防御兜底。
        final argb = item.tag.color ?? scheme.primary.toARGB32();

        // 焦点环沿用 chip 口径（§2.3）：2 px primary 外环围绕胶囊本体。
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

        // 移动端上下各 4 px 透明 padding 把触控热区扩到 ≥ 44 px（§2.3）。
        final target = isMobile
            ? Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: ringed,
            )
            : ringed;

        final pressRegion = PressRegion(
            onTap: widget.onTap,
            onHover: (hovered) => setState(() => _hovered = hovered),
            onPressedChanged: (pressed) => setState(() => _pressed = pressed),
            onFocusChange: (focused) => setState(() => _focused = focused),
            excludeFromSemantics: true,
            // 不可操作胶囊不触发悬停 / 按下 / 点击（§2.3 状态矩阵）。
            child: IgnorePointer(ignoring: !widget.enabled, child: target),
        );

        // 读屏播报：标签名 + 覆盖态 + 待操作态，关联数量作 value（§2.3）。
        final stateLabel = switch (widget.coverage) {
            _TagCoverage.none => l10n.tagPanelStateNone,
            _TagCoverage.partial => l10n.tagPanelStatePartial,
            _TagCoverage.included => l10n.tagPanelStateIncluded,
        };
        final pendingLabel = widget.pendingRemove
            ? l10n.tagPanelPendingRemove
            : widget.pendingAdd
            ? l10n.tagPanelPendingAdd
            : null;
        return Semantics(
            container: true,
            button: true,
            enabled: widget.enabled,
            excludeSemantics: true,
            label: pendingLabel == null
                ? '${item.tag.name} $stateLabel'
                : '${item.tag.name} $stateLabel $pendingLabel',
            value: l10n.tagsCount(item.count),
            onTap: widget.enabled ? widget.onTap : null,
            child: Opacity(
                opacity: widget.enabled ? 1 : 0.45,
                child: pressRegion,
            ),
        );
    }

    /// 胶囊本体（§2.3）：与标签管理 chip 同几何——可视高度桌面 32 /
    /// 移动 36，色点 + 名称 + 状态标记 + 计数徽标。
    Widget _capsule(
        BuildContext context,
        ColorScheme scheme,
        AppLocalizations l10n,
        int argb,
        bool isMobile,
    ) {
        // 待操作态描边强调覆盖基础描边（§2.3 状态矩阵）。
        final side = widget.pendingRemove
            ? BorderSide(color: scheme.error, width: 1)
            : widget.pendingAdd
            ? BorderSide(color: scheme.primary, width: 1)
            : BorderSide(
                color: TagChip.outlineFor(scheme, argb, hovered: _hovered),
                width: 1,
            );
        return AnimatedScale(
            // 按下缩放 0.97（§2.3 沿用 chip 口径）。
            scale: _pressed ? 0.97 : 1,
            duration: const Duration(milliseconds: 100),
            child: Container(
                height: isMobile ? 36 : 32,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: ShapeDecoration(
                    color: TagChip.fillFor(
                        scheme,
                        argb,
                        hovered: _hovered,
                    ),
                    shape: AppShape.full.copyWith(side: side),
                ),
                child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                        Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                                color: Color(argb),
                                shape: BoxShape.circle,
                            ),
                        ),
                        const SizedBox(width: 6),
                        ConstrainedBox(
                            // 防止超长标签名独占整行（§2.3）。
                            constraints: const BoxConstraints(maxWidth: 220),
                            child: Text(
                                widget.item.tag.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                // 文字恒用主题前景（§2.2）。
                                style: AppTextStyle.subheadline.of(context)
                                    .copyWith(
                                        fontWeight: FontWeight.w500,
                                        color: scheme.onSurface,
                                    ),
                            ),
                        ),
                        if (_stateMark(scheme) case final mark?) ...[
                            const SizedBox(width: 6),
                            mark,
                        ],
                        const SizedBox(width: 6),
                        _countBadge(context, l10n, scheme),
                    ],
                ),
            ),
        );
    }

    /// 名称与计数之间的状态标记（§2.3）：待操作态覆盖三态标记。
    Widget? _stateMark(ColorScheme scheme) {
        if (widget.pendingRemove) {
            return GlyphIcon(Glyphs.close, size: 16, color: scheme.error);
        }
        if (widget.pendingAdd) {
            return GlyphIcon(Glyphs.check, size: 16, color: scheme.primary);
        }
        return switch (widget.coverage) {
            _TagCoverage.none => null,
            // 「部分已含」：主色半实心小圆点（约 10 px）。
            _TagCoverage.partial => Container(
                width: 10,
                height: 10,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: scheme.primary, width: 1),
                ),
                child: Row(
                    children: [
                        Expanded(child: ColoredBox(color: scheme.primary)),
                        const Expanded(child: SizedBox()),
                    ],
                ),
            ),
            _TagCoverage.included =>
                GlyphIcon(Glyphs.check, size: 16, color: scheme.primary),
        };
    }

    /// 计数徽标（§2.3）：与标签管理 chip 同款——高 18 胶囊、高一档表面底、
    /// 11 px Medium 等宽数字 + 「张」。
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

String _tagNameErrorText(AppLocalizations l10n, TagNameException error) {
    return switch (error.error) {
        TagNameError.empty => l10n.tagsNameEmpty,
        TagNameError.tooLong => l10n.tagsNameTooLong,
        TagNameError.duplicate => l10n.tagsNameDuplicate,
    };
}
