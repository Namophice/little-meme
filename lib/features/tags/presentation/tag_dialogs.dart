import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../../app/l10n/generated/app_localizations.dart';
import '../../../core/db/daos/tag_dao.dart';
import '../../../core/db/database_providers.dart';
import '../../common/widgets/banner_feedback.dart';
import '../application/tag_management_controller.dart';
import '../domain/tag_colors.dart';

/// 标签名校验错误文案（新建 / 重命名共用）。
String tagNameErrorText(AppLocalizations l10n, TagNameException error) {
    return switch (error.error) {
        TagNameError.empty => l10n.tagsNameEmpty,
        TagNameError.tooLong => l10n.tagsNameTooLong,
        TagNameError.duplicate => l10n.tagsNameDuplicate,
    };
}

/// 新建标签对话框（§2.8）：名称 + 固定色板（默认无颜色），inline 校验。
/// 返回是否创建成功。
Future<bool> showCreateTagDialog(BuildContext context) {
    return showFloatingDialog<bool>(
        context: context,
        child: const _CreateTagDialog(),
    ).then((created) => created ?? false);
}

/// 改色对话框（§2.8）：点击色板即保存，无二次确认。
Future<bool> showTagColorDialog(BuildContext context, TagWithCount tag) {
    return showFloatingDialog<bool>(
        context: context,
        child: _TagColorDialog(tag: tag),
    ).then((saved) => saved ?? false);
}

/// 重命名对话框（§2.8）：输入新名；与自身同名无操作；新名被占用时确认后
/// 合并到占用标签。返回是否变更成功。
Future<bool> showRenameTagDialog(
    BuildContext context,
    TagWithCount tag,
) async {
    final l10n = AppLocalizations.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final input = await showFloatingDialog<String>(
        context: context,
        child: InputDialog(
            title: l10n.tagsRename,
            value: tag.tag.name,
            labelText: l10n.tagsNameHint,
            maxLength: 64,
            selectAll: true,
            validator: (value) {
                final trimmed = value?.trim() ?? '';
                if (trimmed.isEmpty) {
                    return l10n.tagsNameEmpty;
                }
                if (trimmed.length > 64) {
                    return l10n.tagsNameTooLong;
                }
                return null;
            },
        ),
    );
    if (input == null || !context.mounted) {
        return false;
    }
    final name = input.trim();
    if (name == tag.tag.name) {
        // 与自身同名视为无操作（§2.8）。
        return false;
    }
    final tagManagement = container.read(tagManagementProvider);
    final existing = await container.read(tagDaoProvider).findByName(name);
    if (!context.mounted) {
        return false;
    }
    if (existing != null) {
        // 新名被占用：确认「将合并到「目标」，源标签会被删除」后合并（D-M3-11）。
        final confirmed = await showFloatingDialog<bool>(
            context: context,
            child: AlertDialog(
                title: l10n.tagsRenameMergeConfirm(existing.name),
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
        if (confirmed != true) {
            return false;
        }
        try {
            await tagManagement.mergeTags(tag.tag.id, existing.id);
            return true;
        } catch (_) {
            if (context.mounted) {
                showAppBanner(
                    context,
                    l10n.commonErrorMessage,
                    BannerLevel.error,
                );
            }
            return false;
        }
    }
    try {
        await tagManagement.renameTag(tag.tag.id, name);
        return true;
    } on TagNameException catch (error) {
        if (context.mounted) {
            showAppBanner(
                context,
                tagNameErrorText(l10n, error),
                BannerLevel.error,
            );
        }
        return false;
    } catch (_) {
        if (context.mounted) {
            showAppBanner(
                context,
                l10n.commonErrorMessage,
                BannerLevel.error,
            );
        }
        return false;
    }
}

/// 删除确认（§2.8）：「仅移除标签，表情不会被删除」。
Future<bool> showDeleteTagDialog(BuildContext context, TagWithCount tag) {
    return showFloatingDialog<bool>(
        context: context,
        child: _DeleteTagDialog(tag: tag),
    ).then((deleted) => deleted ?? false);
}

/// 显式合并对话框（§2.8）：选源 / 选目标，预览影响后单事务合并。
Future<bool> showMergeTagsDialog(
    BuildContext context,
    List<TagWithCount> tags,
) {
    return showFloatingDialog<bool>(
        context: context,
        child: _MergeTagsDialog(tags: tags),
    ).then((merged) => merged ?? false);
}

/// 固定色板（D-M3-07）：10 预设色 + 无颜色，点选即标记。
class TagColorPalette extends StatelessWidget {
    const TagColorPalette({
        super.key,
        required this.selected,
        required this.onSelect,
    });

    final TagColorOption selected;

    final ValueChanged<TagColorOption> onSelect;

    @override
    Widget build(BuildContext context) {
        final l10n = AppLocalizations.of(context);
        final scheme = Theme.of(context).colorScheme;
        return Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
                for (final option in TagColorOption.values)
                    Semantics(
                        button: true,
                        selected: option == selected,
                        label: option.label(l10n),
                        child: GestureDetector(
                            onTap: () => onSelect(option),
                            child: ExcludeSemantics(
                                child: Container(
                                    width: 28,
                                    height: 28,
                                    decoration: BoxDecoration(
                                        color: option.argb == null
                                            ? scheme.surfaceContainerHighest
                                            : Color(option.argb!),
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                            color: option == selected
                                                ? scheme.primary
                                                : scheme.outlineVariant,
                                            width: option == selected ? 2 : 1,
                                        ),
                                    ),
                                    child: option == selected
                                        ? GlyphIcon(
                                            Glyphs.check,
                                            size: 14,
                                            color: option.argb == null
                                                ? scheme.onSurface
                                                : const Color(0xFFFFFFFF),
                                        )
                                        : null,
                                ),
                            ),
                        ),
                    ),
            ],
        );
    }
}

class _CreateTagDialog extends ConsumerStatefulWidget {
    const _CreateTagDialog();

    @override
    ConsumerState<_CreateTagDialog> createState() => _CreateTagDialogState();
}

class _CreateTagDialogState extends ConsumerState<_CreateTagDialog> {
    final TextEditingController _nameController = TextEditingController();
    TagColorOption _color = TagColorOption.none;
    String? _error;
    bool _submitting = false;

    @override
    void dispose() {
        _nameController.dispose();
        super.dispose();
    }

    Future<void> _submit() async {
        if (_submitting) {
            return;
        }
        final l10n = AppLocalizations.of(context);
        final name = _nameController.text.trim();
        if (name.isEmpty) {
            setState(() => _error = l10n.tagsNameEmpty);
            return;
        }
        if (name.length > 64) {
            setState(() => _error = l10n.tagsNameTooLong);
            return;
        }
        setState(() => _submitting = true);
        try {
            await ref
                .read(tagManagementProvider)
                .createTag(name, color: _color.argb);
            if (!mounted) {
                return;
            }
            Navigator.of(context).pop(true);
        } on TagNameException catch (error) {
            if (!mounted) {
                return;
            }
            setState(() {
                _submitting = false;
                _error = tagNameErrorText(l10n, error);
            });
        } catch (_) {
            if (!mounted) {
                return;
            }
            setState(() => _submitting = false);
            showAppBanner(
                context,
                l10n.commonErrorMessage,
                BannerLevel.error,
            );
        }
    }

    @override
    Widget build(BuildContext context) {
        final l10n = AppLocalizations.of(context);
        return AlertDialog(
            title: l10n.tagsCreate,
            hasFields: true,
            actions: [
                TextButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    child: Text(l10n.commonCancel),
                ),
                // 提交中不置空 onPressed（prism 按钮 enabled 翻转会触发
                // !_dirty 断言），防重复提交由 _submitting 守卫完成。
                TextButton(
                    onPressed: _submit,
                    child: Text(l10n.commonConfirm),
                ),
            ],
            child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                    TextField(
                        controller: _nameController,
                        autofocus: true,
                        maxLength: 64,
                        onSubmitted: (_) => unawaited(_submit()),
                        decoration: InputDecoration(hintText: l10n.tagsNameHint),
                    ),
                    if (_error != null)
                        Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                                _error!,
                                style: TextStyle(
                                    color: Theme.of(context).colorScheme.error,
                                ),
                            ),
                        ),
                    const SizedBox(height: 12),
                    TagColorPalette(
                        selected: _color,
                        onSelect: (option) => setState(() => _color = option),
                    ),
                ],
            ),
        );
    }
}

class _TagColorDialog extends ConsumerStatefulWidget {
    const _TagColorDialog({required this.tag});

    final TagWithCount tag;

    @override
    ConsumerState<_TagColorDialog> createState() => _TagColorDialogState();
}

class _TagColorDialogState extends ConsumerState<_TagColorDialog> {
    bool _saving = false;

    Future<void> _save(TagColorOption option) async {
        if (_saving) {
            return;
        }
        setState(() => _saving = true);
        try {
            // 点击即保存（§2.8），无二次确认。
            await ref
                .read(tagManagementProvider)
                .setTagColor(widget.tag.tag.id, option.argb);
            if (!mounted) {
                return;
            }
            Navigator.of(context).pop(true);
        } catch (_) {
            if (!mounted) {
                return;
            }
            setState(() => _saving = false);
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
        return AlertDialog(
            title: l10n.tagsChangeColor,
            child: TagColorPalette(
                selected: TagColorOption.fromArgb(widget.tag.tag.color),
                onSelect: (option) => unawaited(_save(option)),
            ),
        );
    }
}

class _DeleteTagDialog extends ConsumerStatefulWidget {
    const _DeleteTagDialog({required this.tag});

    final TagWithCount tag;

    @override
    ConsumerState<_DeleteTagDialog> createState() => _DeleteTagDialogState();
}

class _DeleteTagDialogState extends ConsumerState<_DeleteTagDialog> {
    bool _deleting = false;

    Future<void> _confirm() async {
        if (_deleting) {
            return;
        }
        setState(() => _deleting = true);
        try {
            await ref
                .read(tagManagementProvider)
                .deleteTag(widget.tag.tag.id);
            if (!mounted) {
                return;
            }
            Navigator.of(context).pop(true);
        } catch (_) {
            if (!mounted) {
                return;
            }
            setState(() => _deleting = false);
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
        return AlertDialog(
            title: l10n.tagsDeleteConfirmTitle(widget.tag.tag.name),
            destructive: true,
            actions: [
                TextButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    child: Text(l10n.commonCancel),
                ),
                // 同 _CreateTagDialog：不自禁用，重复点击由 _deleting 守卫。
                TextButton(
                    onPressed: _confirm,
                    child: Text(l10n.tagsDelete),
                ),
            ],
            child: Text(l10n.tagsDeleteConfirmBody),
        );
    }
}

class _MergeTagsDialog extends ConsumerStatefulWidget {
    const _MergeTagsDialog({required this.tags});

    final List<TagWithCount> tags;

    @override
    ConsumerState<_MergeTagsDialog> createState() => _MergeTagsDialogState();
}

class _MergeTagsDialogState extends ConsumerState<_MergeTagsDialog> {
    TagWithCount? _source;
    TagWithCount? _target;
    bool _merging = false;

    Future<void> _pickSource() async {
        final picked = await _pickTag(exclude: _target);
        if (picked != null) {
            setState(() => _source = picked);
        }
    }

    Future<void> _pickTarget() async {
        final picked = await _pickTag(exclude: _source);
        if (picked != null) {
            setState(() => _target = picked);
        }
    }

    /// 选择源 / 目标标签；排除 [exclude]（源 ≠ 目标）。
    Future<TagWithCount?> _pickTag({TagWithCount? exclude}) {
        return showFloatingDialog<TagWithCount>(
            context: context,
            child: AlertDialog(
                title: AppLocalizations.of(context).tagsMerge,
                child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                        for (final item in widget.tags)
                            if (item.tag.id != exclude?.tag.id)
                                Card(
                                    onPressed: () =>
                                        Navigator.of(context).pop(item),
                                    padding: EdgeInsets.zero,
                                    child: ListRow(
                                        title: Text(item.tag.name),
                                        trailing: Text(
                                            AppLocalizations.of(
                                                context,
                                            ).tagsCount(item.count),
                                        ),
                                    ),
                                ),
                    ],
                ),
            ),
        );
    }

    Future<void> _confirm() async {
        final source = _source;
        final target = _target;
        if (source == null || target == null || source.tag.id == target.tag.id) {
            return;
        }
        if (_merging) {
            return;
        }
        setState(() => _merging = true);
        try {
            await ref
                .read(tagManagementProvider)
                .mergeTags(source.tag.id, target.tag.id);
            if (!mounted) {
                return;
            }
            Navigator.of(context).pop(true);
        } catch (_) {
            if (!mounted) {
                return;
            }
            setState(() => _merging = false);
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
        final source = _source;
        final target = _target;
        final canMerge =
            source != null && target != null && source.tag.id != target.tag.id;
        return AlertDialog(
            title: l10n.tagsMerge,
            actions: [
                TextButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    child: Text(l10n.commonCancel),
                ),
                // 仅按「是否选全」禁用；重复合并由 _merging 守卫。
                TextButton(
                    onPressed: canMerge ? () => unawaited(_confirm()) : null,
                    child: Text(l10n.tagsMerge),
                ),
            ],
            child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                    _pickerRow(
                        label: l10n.tagsMergeSourceLabel,
                        value: source?.tag.name,
                        onTap: () => unawaited(_pickSource()),
                    ),
                    const SizedBox(height: 8),
                    _pickerRow(
                        label: l10n.tagsMergeTargetLabel,
                        value: target?.tag.name,
                        onTap: () => unawaited(_pickTarget()),
                    ),
                    if (canMerge) ...[
                        const SizedBox(height: 12),
                        // 预览影响面（§2.8）：把源关联数合并到目标。
                        Text(
                            l10n.tagsMergeConfirm(
                                source.count,
                                target.tag.name,
                            ),
                        ),
                    ],
                ],
            ),
        );
    }

    Widget _pickerRow({
        required String label,
        required String? value,
        required VoidCallback onTap,
    }) {
        return Card(
            onPressed: onTap,
            padding: EdgeInsets.zero,
            child: ListRow(
                title: Text(label),
                trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                        Text(value ?? '—'),
                        const SizedBox(width: 4),
                        const GlyphIcon(Glyphs.chevronDown, size: 16),
                    ],
                ),
            ),
        );
    }
}
