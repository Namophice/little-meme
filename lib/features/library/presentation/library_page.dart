import 'dart:async';

import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;
import 'package:flutter/services.dart';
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
import '../../../core/db/sort.dart';
import '../../../core/storage/storage_providers.dart';
import '../../../platform/platform_services.dart';
import '../../common/widgets/banner_feedback.dart';
import '../../common/widgets/delete_confirm_dialog.dart';
import '../../common/widgets/empty_state.dart';
import '../../common/widgets/outlined_shape.dart';
import '../../import/presentation/import_wizard.dart';
import '../application/library_filter_controller.dart';
import '../application/library_grid.dart';
import '../application/library_selection_controller.dart';
import '../application/meme_actions.dart';
import 'meme_grid.dart';
import 'multi_select_bar.dart';

/// 手机形态判定断点（A-UX38 / Q-UX33）：窗口短边 < 600 dp 视为手机（工具条第二
/// 行等分铺满），≥ 600 dp 视为 Pad / 宽屏（保持现状）。与 [ViewScope.isMobileOf]
/// 的宽度 < 840 口径不同，勿混用。
const double _kPhoneShortestSideBreakpoint = 600.0;

class LibraryPage extends ConsumerStatefulWidget {
  const LibraryPage({super.key});

  @override
  ConsumerState<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends ConsumerState<LibraryPage> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  final ScrollController _scrollController = ScrollController();

  /// 搜索防抖（§2.1）：输入 200 ms 后查询，清空立即生效。
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  LibraryFilterState get _filters => ref.read(libraryFilterControllerProvider);
  Set<int> get _selectedTagIds => _filters.selectedTagIds;
  MemeSort get _sort => _filters.sort;
  bool get _onlyFavorites => _filters.onlyFavorites;
  bool get _onlyUntagged => _filters.onlyUntagged;
  bool get _isAllSelected => _filters.isAllSelected;
  bool get _hasActiveFilters => _filters.hasActiveFilters;

  void _selectAll() {
    ref.read(libraryFilterControllerProvider.notifier).selectAll();
  }

  void _selectFavorites() {
    ref.read(libraryFilterControllerProvider.notifier).selectFavorites();
  }

  void _selectUntagged() {
    ref.read(libraryFilterControllerProvider.notifier).selectUntagged();
  }

  void _toggleTag(int tagId) {
    ref.read(libraryFilterControllerProvider.notifier).toggleTag(tagId);
  }

  void _clearFilters() {
    _searchDebounce?.cancel();
    _searchController.clear();
    ref.read(libraryFilterControllerProvider.notifier).clearFilters();
  }

  /// 搜索输入：200 ms 防抖后查询，清空立即生效（§2.1）。
  void _handleSearchChanged(String text) {
    _searchDebounce?.cancel();
    if (text.trim().isEmpty) {
      ref.read(libraryFilterControllerProvider.notifier).setQuery('');
      return;
    }
    _searchDebounce = Timer(const Duration(milliseconds: 200), () {
      if (!mounted) {
        return;
      }
      ref.read(libraryFilterControllerProvider.notifier).setQuery(text);
    });
  }

  Future<void> _handleImport() async {
    // 导入结束后的切库 / 排序由 AppRoot 统一处理（D-UX13）。
    await pickSourceAndShowWizard(context, ref);
  }

  /// 空库空态「从目录导入」（仅桌面，interaction-refine §2.1）。
  Future<void> _handleImportFromFolder() async {
    await pickFolderAndShowWizard(context, ref);
  }

  /// 滚动近底自动加载下一页（§2.2，距底约 320 px）。
  void _onScroll() {
    if (!_scrollController.hasClients) {
      return;
    }
    final position = _scrollController.position;
    if (position.pixels < position.maxScrollExtent - 320) {
      return;
    }
    final grid = ref.read(libraryGridProvider);
    final data = grid.value;
    final limit = ref.read(libraryGridLimitProvider);
    if (data == null ||
        !data.hasMore ||
        grid.isLoading ||
        grid.hasError ||
        // 已加载条数未追平 limit：上次加载尚未落地，不重复触发。
        data.memes.length < limit ||
        !data.filter.isSameQueryAs(_filters.toMemeFilter())) {
      return;
    }
    ref.read(libraryGridLimitProvider.notifier).loadMore();
  }

  /// 库页快捷键（§2.11）：输入框聚焦时除 Esc 外放行给文本编辑。
  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    // 库页非激活（IndexedStack 切页）时不拦截（A-M3-03）。
    if (!TickerMode.valuesOf(context).enabled) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape) {
      if (event is KeyDownEvent) {
        _handleEscape();
      }
      return KeyEventResult.handled;
    }
    if (_isEditingText()) {
      return KeyEventResult.ignored;
    }
    final isKeyDown = event is KeyDownEvent;
    final isControl = HardwareKeyboard.instance.isControlPressed;
    if (isControl && key == LogicalKeyboardKey.keyF) {
      if (isKeyDown) {
        _focusSearch();
      }
      return KeyEventResult.handled;
    }
    if (isControl && key == LogicalKeyboardKey.keyA) {
      if (isKeyDown) {
        _handleSelectAllLoaded();
      }
      return KeyEventResult.handled;
    }
    if (isControl && key == LogicalKeyboardKey.keyC) {
      if (isKeyDown) {
        unawaited(_handleCopySelected(context));
      }
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.delete) {
      if (isKeyDown) {
        unawaited(_handleDeleteSelected(context));
      }
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  /// 焦点是否位于可编辑文本（§2.11：输入框聚焦时仅 Esc 生效）。
  bool _isEditingText() {
    final focusContext = FocusManager.instance.primaryFocus?.context;
    if (focusContext == null) {
      return false;
    }
    return focusContext.widget is EditableText ||
        focusContext.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  void _focusSearch() {
    _searchFocus.requestFocus();
    _searchController.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _searchController.text.length,
    );
  }

  /// `Ctrl+A`：全选当前已加载的表情（A-M3-01）。
  void _handleSelectAllLoaded() {
    final data = ref.read(libraryGridProvider).value;
    final loadedIds = [
      if (data != null)
        for (final meme in data.memes) meme.id,
    ];
    ref.read(librarySelectionControllerProvider.notifier).selectAll(loadedIds);
  }

  /// `Ctrl+C`：恰好选中 1 张时复制该张原图（A-M3-02）。
  Future<void> _handleCopySelected(BuildContext context) async {
    final selection = ref.read(librarySelectionControllerProvider);
    if (selection.count != 1) {
      return;
    }
    final data = ref.read(libraryGridProvider).value;
    if (data == null) {
      return;
    }
    for (final meme in data.memes) {
      if (meme.id != selection.selectedIds.single) {
        continue;
      }
      await showCopyFeedback(context, () async {
        final original = ref
            .read(appPathsProvider)
            .memeFile(meme.fileName)
            .path;
        await ref.read(platformServicesProvider).copyImage(original);
        return true;
      });
      return;
    }
  }

  /// `Delete`：多选激活且选中非空时打开删除确认（§2.5）。
  Future<void> _handleDeleteSelected(BuildContext context) async {
    final selection = ref.read(librarySelectionControllerProvider);
    if (!selection.isActive) {
      return;
    }
    final ids = selection.selectedIds.toList(growable: false);
    final confirmed = await showDeleteConfirmDialog(context, count: ids.length);
    if (!confirmed) {
      return;
    }
    try {
      await ref.read(memeActionsProvider).deleteMemes(ids);
    } catch (_) {
      if (!context.mounted) {
        return;
      }
      showAppBanner(
        context,
        AppLocalizations.of(context).commonErrorMessage,
        BannerLevel.error,
      );
    }
  }

  /// `Esc`：无浮层时退出多选并清空选中（§2.11）。
  void _handleEscape() {
    final selection = ref.read(librarySelectionControllerProvider);
    if (selection.isActive) {
      ref.read(librarySelectionControllerProvider.notifier).clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    // 筛选 / 搜索 / 排序变化：清空选中集并回到网格顶部（§2.2 / A-M3-03）。
    ref.listen(libraryFilterControllerProvider, (previous, next) {
      ref.read(librarySelectionControllerProvider.notifier).clear();
      if (_scrollController.hasClients) {
        _scrollController.jumpTo(0);
      }
    });
    final l10n = AppLocalizations.of(context);
    final tags = ref.watch(tagSummariesProvider);
    final count = ref.watch(libraryResultCountProvider);
    final selection = ref.watch(librarySelectionControllerProvider);
    final isDesktop = MediaQuery.sizeOf(context).width >= 1080;
    // 840 以下底部 dock 与安全区已由 AppShell 在页面外预留，页面内不再叠加。
    final isMobile = ViewScope.isMobileOf(context);

    return Focus(
      autofocus: true,
      onKeyEvent: _handleKeyEvent,
      child: PrismScaffold(
        // 页面标题视觉移除（D-L03）：不再保留顶栏占位，顶部 inset 由页面自管。
        bar: const EmptyScaffoldBar(),
        body: SafeArea(
          top: true,
          left: false,
          right: false,
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildHeader(context, l10n),
              if (!isDesktop) _buildMobileFilterBar(context, l10n, tags),
              if (_selectedTagIds.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                  child: Text(
                    l10n.librarySelectedTags(_selectedTagIds.length),
                    style: AppTextStyle.footnote
                        .of(context)
                        .copyWith(color: Theme.of(context).colorScheme.primary),
                  ),
                ),
              Expanded(
                child: Stack(
                  children: [
                    Positioned.fill(child: _buildContent(context, l10n, count)),
                    // 结果计数固定内容区右下（D-L01 / D-L02）；多选激活时让位给
                    // 操作条避免重叠，退出多选恢复。
                    if (!selection.isActive)
                      Positioned(
                        right: 16,
                        bottom: isMobile ? 12 : 16,
                        child: IgnorePointer(
                          child: Text(
                            _countLabel(l10n, count),
                            key: const ValueKey('library_count_label'),
                            style: AppTextStyle.subheadline
                                .of(context)
                                .copyWith(
                                  fontWeight: FontWeight.w500,
                                  color: AppTokens.countForeground(
                                    Theme.of(context).colorScheme,
                                  ),
                                )
                                .toTabular,
                          ),
                        ),
                      ),
                    // 多选底部操作条（FR-UX39 / D-UX40）：底部居中悬浮胶囊，
                    // 左右各留 16 间距，移动位于 dock 上方。
                    Positioned(
                      left: 16,
                      right: 16,
                      bottom: 8,
                      child: MultiSelectBar(),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 结果计数文案（D-L02）：口径不变，展示移到内容区右下角。
  String _countLabel(AppLocalizations l10n, AsyncValue<int> count) {
    return switch (count) {
      AsyncData(:final value) =>
        _hasActiveFilters
            ? l10n.libraryFilteredCount(value)
            : l10n.libraryCount(value),
      AsyncError() => l10n.commonLoadError,
      _ => '…',
    };
  }

  Widget _buildHeader(BuildContext context, AppLocalizations l10n) {
    final isPhone = MediaQuery.sizeOf(context).shortestSide <
        _kPhoneShortestSideBreakpoint;
    return Semantics(
      // 视觉移除页面标题后保留不可见语义标题（FR-L02 可访问性）。
      key: const ValueKey('library_page_heading'),
      container: true,
      explicitChildNodes: true,
      header: true,
      namesRoute: true,
      label: l10n.navLibrary,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildSearchField(l10n),
            const SizedBox(height: 12),
            if (isPhone)
              _buildPhoneActionsRow(context, l10n)
            else
              SingleChildScrollView(
                key: const ValueKey('library_toolbar_actions_scroll'),
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _buildSortMenu(context, l10n),
                    const SizedBox(width: 8),
                    _buildRandomButton(context, l10n),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// 手机端工具条第二行（D-UX46）：排序控件与「随机一张」同行左右等分铺满，
  /// 各占一半宽度、中间保留 8 间距；不再横向滚动。
  Widget _buildPhoneActionsRow(BuildContext context, AppLocalizations l10n) {
    return Row(
      children: [
        Expanded(child: _buildSortMenu(context, l10n)),
        const SizedBox(width: 8),
        Expanded(child: _buildRandomButton(context, l10n)),
      ],
    );
  }

  /// 工具条 chip（D-L04）：胶囊圆角 + 1 px 描边；选中态描边与主色填充同色，避免杂边。
  Widget _outlinedChip({
    required bool selected,
    required VoidCallback onPressed,
    required String label,
  }) {
    return _ToolbarOutline(
      shape: AppShape.full,
      selected: selected,
      child: Chip(selected: selected, onPressed: onPressed, label: label),
    );
  }

  Widget _buildSearchField(AppLocalizations l10n) {
    // SearchField 本体不可配形状，用叠加描边补上控件圆角（D-L04）。
    return _ToolbarOutline(
      shape: AppShape.all(12),
      child: SearchField(
        key: const ValueKey('library_search_field'),
        controller: _searchController,
        focusNode: _searchFocus,
        onChanged: _handleSearchChanged,
        hintText: l10n.librarySearchHint,
      ),
    );
  }

  Widget _buildSortMenu(BuildContext context, AppLocalizations l10n) {
    return OutlinedButton.icon(
      key: const ValueKey('library_sort_button'),
      // 覆盖默认胶囊与 outline 描边：控件圆角 12 + 工具条描边令牌（D-L04）；
      // hover / focus 切主色，焦点环仍由控件自理。
      style: _toolbarButtonStyle(context),
      onPressed: () async {
        final selected = await showFloatingDialog<MemeSort>(
          context: context,
          child: AlertDialog(
            title: l10n.librarySortLabel,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final sort in MemeSort.values)
                  Card(
                    onPressed: () => Navigator.of(context).pop(sort),
                    padding: EdgeInsets.zero,
                    child: ListRow(
                      title: Text(_sortLabel(l10n, sort)),
                      trailing: sort == _sort
                          ? const GlyphIcon(Glyphs.check)
                          : null,
                    ),
                  ),
              ],
            ),
          ),
        );
        if (!mounted || selected == null) {
          return;
        }
        ref.read(libraryFilterControllerProvider.notifier).setSort(selected);
      },
      icon: const GlyphIcon(Glyphs.sort),
      label: Text(
        _sortLabel(l10n, _sort),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }

  /// 工具条按钮共用描边 + 圆角（D-L04）：hover / focus 切主色，宽度恒定。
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

  /// 「随机一张」（D-M3-03）：从当前筛选全量结果随机复制原图；无结果禁用。
  Widget _buildRandomButton(BuildContext context, AppLocalizations l10n) {
    final count = ref.watch(libraryResultCountProvider);
    final enabled = switch (count) {
      AsyncData(:final value) => value > 0,
      _ => false,
    };
    return Tooltip(
      message: l10n.libraryRandomMeme,
      child: OutlinedButton.icon(
        key: const ValueKey('library_random_button'),
        style: _toolbarButtonStyle(context),
        onPressed: enabled
            ? () => unawaited(
                showCopyFeedback(
                  context,
                  () => ref.read(memeActionsProvider).copyRandom(),
                ),
              )
            : null,
        icon: const GlyphIcon(appRandomGlyph),
        label: Text(
          l10n.libraryRandomMeme,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }

  Widget _buildMobileFilterBar(
    BuildContext context,
    AppLocalizations l10n,
    AsyncValue<List<TagWithCount>> tags,
  ) {
    final tagItems = _tagItems(tags);

    return SizedBox(
      key: const ValueKey('library_mobile_filter_bar'),
      height: 52,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        children: [
          _outlinedChip(
            selected: _isAllSelected,
            onPressed: _selectAll,
            label: l10n.libraryAll,
          ),
          const SizedBox(width: 8),
          // 仅收藏（D-UX38）：位于「全部」与「未打标签」之间；与 onlyFavorites 同源。
          _outlinedChip(
            selected: _onlyFavorites,
            onPressed: _onlyFavorites ? _selectAll : _selectFavorites,
            label: l10n.libraryOnlyFavorites,
          ),
          const SizedBox(width: 8),
          _outlinedChip(
            selected: _onlyUntagged,
            onPressed: _onlyUntagged ? _selectAll : _selectUntagged,
            label: l10n.libraryUntagged,
          ),
          for (final item in tagItems) ...[
            const SizedBox(width: 8),
            _outlinedChip(
              selected: _selectedTagIds.contains(item.tag.id),
              onPressed: () => _toggleTag(item.tag.id),
              label: item.tag.name,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildContent(
    BuildContext context,
    AppLocalizations l10n,
    AsyncValue<int> count,
  ) {
    return count.when(
      data: (total) {
        if (total == 0) {
          // 目录导入入口仅桌面（D-043 / A-IR03）；筛选无结果态不提供。
          final showFolderAction =
              !_hasActiveFilters &&
              defaultTargetPlatform != TargetPlatform.android;
          return EmptyState(
            icon: _hasActiveFilters
                ? Glyphs.search
                : AppNavigationItem.library.glyph,
            title: _hasActiveFilters
                ? l10n.libraryNoResultTitle
                : l10n.libraryEmptyTitle,
            message: _hasActiveFilters
                ? l10n.libraryNoResultBody
                : l10n.libraryEmptyBody,
            actionLabel: _hasActiveFilters
                ? l10n.libraryClearFilters
                : l10n.libraryEmptyAction,
            actionIcon: _hasActiveFilters
                ? Glyphs.close
                : AppNavigationItem.importAction.glyph,
            onAction: _hasActiveFilters ? _clearFilters : _handleImport,
            secondaryActionLabel: showFolderAction
                ? l10n.importFromFolder
                : null,
            onSecondaryAction: showFolderAction
                ? _handleImportFromFolder
                : null,
          );
        }
        return _buildGrid(context, l10n);
      },
      loading: () => const Center(child: ActivityIndicator()),
      error: (error, stackTrace) => EmptyState(
        icon: Glyphs.more,
        title: l10n.commonLoadError,
        message: l10n.commonErrorMessage,
        actionLabel: l10n.commonRetry,
        actionIcon: Glyphs.arrowBack,
        onAction: () => ref.invalidate(libraryResultCountProvider),
      ),
    );
  }

  /// 网格状态渲染（§2.2 / §2.12）：旧筛选数据视为加载中，不闪现旧结果；
  /// 同筛选保留列表，分页加载 / 失败走底部 footer。
  Widget _buildGrid(BuildContext context, AppLocalizations l10n) {
    final grid = ref.watch(libraryGridProvider);
    final currentFilter = _filters.toMemeFilter();
    final data = grid.value;
    // 过期判定忽略随机种子：种子只重排不改结果集（MemeFilter.isSameQueryAs）。
    final sameFilter = data != null && data.filter.isSameQueryAs(currentFilter);
    if (!sameFilter) {
      // 无匹配数据且报错时走全屏错误态（§2.12）。
      if (grid.hasError) {
        return EmptyState(
          icon: Glyphs.more,
          title: l10n.commonLoadError,
          message: l10n.commonErrorMessage,
          actionLabel: l10n.commonRetry,
          actionIcon: Glyphs.arrowBack,
          onAction: _retryGrid,
        );
      }
      return const Center(child: ActivityIndicator());
    }
    return MemeGrid(
      memes: data.memes,
      scrollController: _scrollController,
      footer: grid.isLoading
          ? const _GridLoadingFooter()
          : grid.hasError
          ? _GridRetryFooter(onRetry: _retryGrid)
          : null,
    );
  }

  void _retryGrid() {
    ref.invalidate(libraryGridProvider);
    ref.invalidate(libraryResultCountProvider);
  }

  List<TagWithCount> _tagItems(AsyncValue<List<TagWithCount>> asyncTags) {
    return switch (asyncTags) {
      AsyncData(:final value) => value,
      _ => const <TagWithCount>[],
    };
  }

  String _sortLabel(AppLocalizations l10n, MemeSort sort) {
    return switch (sort) {
      MemeSort.newest => l10n.sortNewest,
      MemeSort.oldest => l10n.sortOldest,
      MemeSort.random => l10n.sortRandom,
    };
  }
}

/// 分页加载指示行（§2.2）：小尺寸指示器居中，不重复触发加载。
class _GridLoadingFooter extends StatelessWidget {
  const _GridLoadingFooter();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 16),
      child: Center(child: ActivityIndicator()),
    );
  }
}

/// 分页加载失败重试行（§2.2）：已有内容保留，点击重新加载。
class _GridRetryFooter extends StatelessWidget {
  const _GridRetryFooter({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Center(
        child: TextButton(
          onPressed: onRetry,
          child: Text(AppLocalizations.of(context).commonRetry),
        ),
      ),
    );
  }
}

/// 工具条控件的 1 px 描边（D-L04）：hover / 聚焦切主色，宽度恒定避免布局抖动。
///
/// 参考 prism_ui `FocusRing`：外层 `Focus` 不可聚焦、不参与遍历，只观察子树焦点；
/// 内部控件自带的焦点环（SearchField / Chip / PressSurface）保持不动。
class _ToolbarOutline extends StatefulWidget {
  const _ToolbarOutline({
    required this.shape,
    required this.child,
    this.selected = false,
  });

  /// 胶囊类控件传 `AppShape.full`，其余控件传控件圆角 12。
  final OutlinedBorder shape;

  /// 选中态（主色填充）描边与填充同色，避免描边与填充之间出现杂边。
  final bool selected;

  final Widget child;

  @override
  State<_ToolbarOutline> createState() => _ToolbarOutlineState();
}

class _ToolbarOutlineState extends State<_ToolbarOutline> {
  bool _hovered = false;
  bool _focused = false;

  void _setHovered(bool hovered) {
    if (hovered != _hovered) {
      setState(() => _hovered = hovered);
    }
  }

  void _setFocused(bool focused) {
    if (focused != _focused) {
      setState(() => _focused = focused);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final emphasized = _hovered || _focused || widget.selected;
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      includeSemantics: false,
      onFocusChange: _setFocused,
      child: MouseRegion(
        onEnter: (_) => _setHovered(true),
        onExit: (_) => _setHovered(false),
        child: OutlinedShape(
          shape: widget.shape,
          color: emphasized ? scheme.primary : AppTokens.toolbarOutline(scheme),
          child: widget.child,
        ),
      ),
    );
  }
}
