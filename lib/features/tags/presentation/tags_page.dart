import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../../app/l10n/generated/app_localizations.dart';
import '../../../app/shell/navigation_destinations.dart';
import '../../../core/db/daos/tag_dao.dart';
import '../../../core/db/database_providers.dart';
import '../../common/widgets/empty_state.dart';
import 'tag_dialogs.dart';

/// 标签管理页（T-M3-10 / §2.8）：新建、改色、重命名（同名合并）、删除、显式合并。
class TagsPage extends ConsumerWidget {
  const TagsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final tags = ref.watch(tagSummariesProvider);
    final items = _itemsOf(tags);

    return PrismScaffold(
      bar: ScaffoldBar(
        isCompact: ViewScope.isMobileOf(context),
        listenable: kAlwaysDismissedAnimation,
        loading: const AlwaysStoppedAnimation<bool>(false),
        builder: (context) => AppBar(
          title: Text(l10n.tagsTitle),
          actions: [
            TextButton(
              onPressed: () => unawaited(showCreateTagDialog(context)),
              child: Text(l10n.tagsCreate),
            ),
            TextButton(
              // 标签少于 2 个时禁用合并（§2.8）。
              onPressed: items.length < 2
                  ? null
                  : () => unawaited(showMergeTagsDialog(context, items)),
              child: Text(l10n.tagsMerge),
            ),
          ],
        ),
      ),
      body: tags.when(
        data: (items) {
          if (items.isEmpty) {
            return EmptyState(
              icon: AppNavigationItem.tags.glyph,
              title: l10n.tagsEmptyTitle,
              message: l10n.tagsEmptyBody,
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(24),
            itemCount: items.length,
            separatorBuilder: (context, index) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final item = items[index];
              final color = item.tag.color == null
                  ? scheme.outline
                  : Color(item.tag.color!);
              // 右键菜单与「更多」/ 行点击动作列表共用改颜色 / 重命名 / 删除。
              return ContextMenuRegion(
                menuItems: [
                  PopupMenuItem(
                    label: l10n.tagsChangeColor,
                    onPressed: () =>
                        unawaited(showTagColorDialog(context, item)),
                  ),
                  PopupMenuItem(
                    label: l10n.tagsRename,
                    onPressed: () =>
                        unawaited(showRenameTagDialog(context, item)),
                  ),
                  PopupMenuItem(
                    label: l10n.tagsDelete,
                    danger: true,
                    onPressed: () =>
                        unawaited(showDeleteTagDialog(context, item)),
                  ),
                ],
                child: Card(
                  onPressed: () =>
                      unawaited(_showTagActions(context, l10n, item)),
                  padding: EdgeInsets.zero,
                  child: ListRow(
                    leading: Container(
                      width: 16,
                      height: 16,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                      ),
                    ),
                    title: Text(item.tag.name),
                    subtitle: Text(l10n.tagsCount(item.count)),
                    trailing: const GlyphIcon(Glyphs.more),
                  ),
                ),
              );
            },
          );
        },
        loading: () => const Center(child: ActivityIndicator()),
        error: (error, stackTrace) => EmptyState(
          icon: Glyphs.more,
          title: l10n.commonLoadError,
          message: l10n.commonErrorMessage,
          actionLabel: l10n.commonRetry,
          actionIcon: Glyphs.arrowBack,
          onAction: () => ref.invalidate(tagSummariesProvider),
        ),
      ),
    );
  }

  List<TagWithCount> _itemsOf(AsyncValue<List<TagWithCount>> tags) {
    return switch (tags) {
      AsyncData(:final value) => value,
      _ => const <TagWithCount>[],
    };
  }

  /// 行点击 / 「更多」按钮的动作列表（移动端可访问，§2.8）。
  Future<void> _showTagActions(
    BuildContext context,
    AppLocalizations l10n,
    TagWithCount item,
  ) async {
    final action = await showFloatingDialog<_TagAction>(
      context: context,
      child: AlertDialog(
        title: item.tag.name,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Card(
              onPressed: () => Navigator.of(context).pop(_TagAction.color),
              padding: EdgeInsets.zero,
              child: ListRow(title: Text(l10n.tagsChangeColor)),
            ),
            Card(
              onPressed: () => Navigator.of(context).pop(_TagAction.rename),
              padding: EdgeInsets.zero,
              child: ListRow(title: Text(l10n.tagsRename)),
            ),
            Card(
              onPressed: () => Navigator.of(context).pop(_TagAction.delete),
              padding: EdgeInsets.zero,
              child: ListRow(title: Text(l10n.tagsDelete)),
            ),
          ],
        ),
      ),
    );
    if (action == null || !context.mounted) {
      return;
    }
    switch (action) {
      case _TagAction.color:
        await showTagColorDialog(context, item);
      case _TagAction.rename:
        await showRenameTagDialog(context, item);
      case _TagAction.delete:
        await showDeleteTagDialog(context, item);
    }
  }
}

enum _TagAction { color, rename, delete }
