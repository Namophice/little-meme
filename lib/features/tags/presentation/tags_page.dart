import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../../app/l10n/generated/app_localizations.dart';
import '../../../app/shell/empty_scaffold_bar.dart';
import '../../../app/shell/navigation_destinations.dart';
import '../../../app/theme/app_tokens.dart';
import '../../../app/widgets/app_glyphs.dart';
import '../../../core/db/daos/tag_dao.dart';
import '../../../core/db/database_providers.dart';
import '../../common/widgets/empty_state.dart';
import 'tag_chip.dart';
import 'tag_dialogs.dart';

/// 标签管理页（T-M3-10 / §2.8；tags-polish.md D-TP01–D-TP03）：新建、改色、
/// 重命名（同名合并）、删除、显式合并。页面头为固定工具条 + 内容区独立滚动
/// （D-TP01）；标签以胶囊 chip 流式排布（D-TP02），单击 / 右键弹操作菜单（D-TP03）。
class TagsPage extends ConsumerWidget {
  const TagsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final tags = ref.watch(tagSummariesProvider);
    final items = _itemsOf(tags);
    final isMobile = ViewScope.isMobileOf(context);

    return PrismScaffold(
      // 视觉标题移除（D-TP01）：零高度顶栏 + 页内 SafeArea 自管顶部 inset，
      // 工具条固定、内容区独立滚动，结构性消除标题与内容重叠（FR-TP01）。
      bar: const EmptyScaffoldBar(),
      body: SafeArea(
        top: true,
        left: false,
        right: false,
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildToolbar(context, l10n, items, isMobile),
            Expanded(child: _buildContent(context, ref, l10n, tags, isMobile)),
          ],
        ),
      ),
    );
  }

  /// 页面头工具条（D-TP01）：右侧「新建标签」「合并标签」，左侧无可见文案；
  /// 视觉标题移除后保留不可见语义标题「标签管理」（FR-TP01 可访问性）。
  Widget _buildToolbar(
    BuildContext context,
    AppLocalizations l10n,
    List<TagWithCount> items,
    bool isMobile,
  ) {
    final margin = isMobile ? 16.0 : 24.0;
    return Semantics(
      key: const ValueKey('tags_page_heading'),
      container: true,
      explicitChildNodes: true,
      header: true,
      namesRoute: true,
      label: l10n.tagsTitle,
      child: Padding(
        key: const ValueKey('tags_toolbar'),
        padding: EdgeInsets.fromLTRB(margin, 8, margin, 12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            if (isMobile)
              IconButton(
                key: const ValueKey('tags_create_button'),
                icon: GlyphIcon(AppNavigationItem.importAction.glyph),
                tooltip: l10n.tagsCreate,
                onPressed: () => unawaited(showCreateTagDialog(context)),
              )
            else
              TextButton(
                key: const ValueKey('tags_create_button'),
                style: _toolbarButtonStyle(context),
                onPressed: () => unawaited(showCreateTagDialog(context)),
                child: Text(l10n.tagsCreate),
              ),
            const SizedBox(width: 8),
            if (isMobile)
              IconButton(
                key: const ValueKey('tags_merge_button'),
                icon: const GlyphIcon(appMergeGlyph),
                tooltip: l10n.tagsMerge,
                // 标签少于 2 个时禁用合并（§2.8）。
                onPressed: items.length < 2
                    ? null
                    : () => unawaited(showMergeTagsDialog(context, items)),
              )
            else
              TextButton(
                key: const ValueKey('tags_merge_button'),
                style: _toolbarButtonStyle(context),
                onPressed: items.length < 2
                    ? null
                    : () => unawaited(showMergeTagsDialog(context, items)),
                child: Text(l10n.tagsMerge),
              ),
          ],
        ),
      ),
    );
  }

  /// 工具条按钮共用描边 + 控件圆角（D-L04）：hover / focus 切主色，宽度恒定。
  ButtonStyle _toolbarButtonStyle(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ButtonStyle(
      shape: AppShape.all(12),
      side: WidgetStateProperty.resolveWith(
        (states) => BorderSide(
          color:
              states.contains(WidgetState.hovered) ||
                  states.contains(WidgetState.focused)
              ? scheme.primary
              : AppTokens.toolbarOutline(scheme),
          width: 1,
        ),
      ),
    );
  }

  Widget _buildContent(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    AsyncValue<List<TagWithCount>> tags,
    bool isMobile,
  ) {
    return tags.when(
      data: (items) {
        if (items.isEmpty) {
          return EmptyState(
            icon: AppNavigationItem.tags.glyph,
            title: l10n.tagsEmptyTitle,
            message: l10n.tagsEmptyBody,
          );
        }
        return _buildChipFlow(context, l10n, items, isMobile);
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
    );
  }

  /// 标签 chip 流（D-TP02）：Wrap 流式换行，随内容区整体滚动；排序沿用
  /// `watchAllWithCounts` 倒序，count = 0 的空标签照常展示。
  Widget _buildChipFlow(
    BuildContext context,
    AppLocalizations l10n,
    List<TagWithCount> items,
    bool isMobile,
  ) {
    final margin = isMobile ? 16.0 : 24.0;
    return SingleChildScrollView(
      // chip 流从工具条下方 12 px 起排（§2.1）：工具条底距 12 + 此处顶部 0。
      padding: EdgeInsets.fromLTRB(margin, 0, margin, margin),
      child: TweenAnimationBuilder<double>(
        // chip 随内容区整体淡入 150 ms，不做单独入场动画（§2.2 动效）。
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 150),
        builder: (context, opacity, child) =>
            Opacity(opacity: opacity, child: child),
        child: Wrap(
          spacing: 10,
          // 移动端 chip 上下 4 px 热区 padding 抵消 runSpacing，行间视觉 8 px。
          runSpacing: isMobile ? 0 : 8,
          children: [
            for (final item in items)
              ContextMenuRegion(
                // 右键菜单与单击操作菜单共用改颜色 / 重命名 / 删除（§2.3）。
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
                child: TagChip(
                  key: ValueKey('tag_chip_${item.tag.id}'),
                  item: item,
                  onPressed: () =>
                      unawaited(_showTagActions(context, l10n, item)),
                ),
              ),
          ],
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

  /// 单击 chip 的操作菜单（D-TP03）：改颜色 / 重命名 / 删除，双端共用；
  /// 桌面右键走 [ContextMenuRegion] 等价菜单。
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
