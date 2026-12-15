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
                            : ListView(
                                shrinkWrap: true,
                                children: [
                                    for (final item in visible)
                                        _buildTagRow(context, l10n, item),
                                ],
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

    Widget _buildTagRow(
        BuildContext context,
        AppLocalizations l10n,
        TagWithCount item,
    ) {
        final scheme = Theme.of(context).colorScheme;
        final tagId = item.tag.id;
        final coverage = _coverageOf(tagId);
        final pendingAdd = _pendingAdd.contains(tagId);
        final pendingRemove = _pendingRemove.contains(tagId);
        // 「已含」在追加模式、「未包含」在移除模式不可操作（§2.4）。
        final enabled = _removeMode
            ? coverage != _TagCoverage.none
            : coverage != _TagCoverage.included;
        final stateLabel = switch (coverage) {
            _TagCoverage.none => l10n.tagPanelStateNone,
            _TagCoverage.partial => l10n.tagPanelStatePartial,
            _TagCoverage.included => l10n.tagPanelStateIncluded,
        };

        return Semantics(
            container: true,
            label: stateLabel,
            child: Card(
                onPressed: enabled ? () => _toggleTag(tagId) : null,
                padding: EdgeInsets.zero,
                child: ListRow(
                    leading: Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                            color: item.tag.color == null
                                ? scheme.outline
                                : Color(item.tag.color!),
                            shape: BoxShape.circle,
                        ),
                    ),
                    title: Text(item.tag.name),
                    trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                            Text(l10n.tagsCount(item.count)),
                            if (pendingAdd) ...[
                                const SizedBox(width: 6),
                                GlyphIcon(
                                    Glyphs.check,
                                    size: 16,
                                    color: scheme.primary,
                                ),
                            ],
                            if (pendingRemove) ...[
                                const SizedBox(width: 6),
                                GlyphIcon(
                                    Glyphs.close,
                                    size: 16,
                                    color: scheme.error,
                                ),
                            ],
                        ],
                    ),
                ),
            ),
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

String _tagNameErrorText(AppLocalizations l10n, TagNameException error) {
    return switch (error.error) {
        TagNameError.empty => l10n.tagsNameEmpty,
        TagNameError.tooLong => l10n.tagsNameTooLong,
        TagNameError.duplicate => l10n.tagsNameDuplicate,
    };
}
