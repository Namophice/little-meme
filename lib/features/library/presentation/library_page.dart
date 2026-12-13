import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../../app/l10n/generated/app_localizations.dart';
import '../../../app/shell/navigation_destinations.dart';
import '../../../core/db/daos/tag_dao.dart';
import '../../../core/db/database_providers.dart';
import '../../../core/db/sort.dart';
import '../../common/widgets/empty_state.dart';
import '../../import/presentation/import_wizard.dart';
import '../application/library_filter_controller.dart';
import '../application/library_grid.dart';
import 'meme_grid.dart';

class LibraryPage extends ConsumerStatefulWidget {
  const LibraryPage({super.key});

  @override
  ConsumerState<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends ConsumerState<LibraryPage> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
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
    _searchController.clear();
    ref.read(libraryFilterControllerProvider.notifier).clearFilters();
  }

  Future<void> _handleImport() async {
    final result = await pickSourceAndShowWizard(context, ref);
    if (!mounted || result != ImportWizardResult.viewLibrary) {
      return;
    }
    // 最新导入优先，保证刚入库的内容立即可见（AC-IM-08）。
    ref
        .read(libraryFilterControllerProvider.notifier)
        .setSort(MemeSort.newest);
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(libraryFilterControllerProvider);
    final l10n = AppLocalizations.of(context);
    final tags = ref.watch(tagSummariesProvider);
    final count = ref.watch(memeCountProvider);
    final isDesktop = MediaQuery.sizeOf(context).width >= 1080;

    return PrismScaffold(
      bar: ScaffoldBar(
        isCompact: ViewScope.isMobileOf(context),
        listenable: kAlwaysDismissedAnimation,
        loading: const AlwaysStoppedAnimation<bool>(false),
        builder: (context) => AppBar(
          title: Text(l10n.navLibrary),
          actions: [
            FilledButton.icon(
              onPressed: _handleImport,
              icon: GlyphIcon(AppNavigationItem.importAction.glyph),
              label: Text(l10n.importTitle),
            ),
          ],
        ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHeader(context, l10n, count, isDesktop),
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
          Expanded(child: _buildContent(context, l10n, count)),
        ],
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context,
    AppLocalizations l10n,
    AsyncValue<int> count,
    bool isDesktop,
  ) {
    final countLabel = switch (count) {
      AsyncData(:final value) =>
        _hasActiveFilters
            ? l10n.libraryFilteredCount(value)
            : l10n.libraryCount(value),
      AsyncError() => l10n.commonLoadError,
      _ => '…',
    };

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(countLabel, style: AppTextStyle.footnote.of(context)),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _buildSearchField(l10n)),
              const SizedBox(width: 12),
              _buildSortMenu(context, l10n),
            ],
          ),
          if (isDesktop) ...[
            const SizedBox(height: 12),
            Chip(
              selected: _onlyFavorites,
              onPressed: _onlyFavorites ? _selectAll : _selectFavorites,
              label: l10n.libraryOnlyFavorites,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSearchField(AppLocalizations l10n) {
    return SearchField(
      controller: _searchController,
      onChanged: (query) =>
          ref.read(libraryFilterControllerProvider.notifier).setQuery(query),
      hintText: l10n.librarySearchHint,
    );
  }

  Widget _buildSortMenu(BuildContext context, AppLocalizations l10n) {
    return OutlinedButton.icon(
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
      label: Text(_sortLabel(l10n, _sort)),
    );
  }

  Widget _buildMobileFilterBar(
    BuildContext context,
    AppLocalizations l10n,
    AsyncValue<List<TagWithCount>> tags,
  ) {
    final tagItems = _tagItems(tags);

    return SizedBox(
      height: 52,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        children: [
          Chip(
            selected: _isAllSelected,
            onPressed: _selectAll,
            label: l10n.libraryAll,
          ),
          const SizedBox(width: 8),
          Chip(
            selected: _onlyFavorites,
            onPressed: _onlyFavorites ? _selectAll : _selectFavorites,
            label: l10n.libraryFavorites,
          ),
          const SizedBox(width: 8),
          Chip(
            selected: _onlyUntagged,
            onPressed: _onlyUntagged ? _selectAll : _selectUntagged,
            label: l10n.libraryUntagged,
          ),
          for (final item in tagItems) ...[
            const SizedBox(width: 8),
            Chip(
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
    final scheme = Theme.of(context).colorScheme;

    return count.when(
      data: (total) {
        if (total == 0) {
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
          );
        }

        // 只读最小网格（D-P07）；筛选接线在 M3。筛选激活时给出提示，
        // 避免网格内容与筛选状态不符造成误导（Q48 → B 选项）。
        final grid = ref.watch(libraryGridProvider);
        return grid.when(
          data: (memes) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_hasActiveFilters)
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                  child: Text(
                    l10n.importFiltersM3Hint,
                    style: AppTextStyle.footnote
                        .of(context)
                        .copyWith(color: scheme.outline),
                  ),
                ),
              Expanded(
                child: memes.isEmpty
                    ? Center(
                        child: Text(
                          l10n.libraryCount(total),
                          style: AppTextStyle.title3.of(context),
                        ),
                      )
                    : MemeGrid(memes: memes),
              ),
            ],
          ),
          loading: () => const Center(child: ActivityIndicator()),
          error: (error, stackTrace) => EmptyState(
            icon: Glyphs.more,
            title: l10n.commonLoadError,
            message: l10n.commonErrorMessage,
            actionLabel: l10n.commonRetry,
            actionIcon: Glyphs.arrowBack,
            onAction: () => ref.invalidate(libraryGridProvider),
          ),
        );
      },
      loading: () => const Center(child: ActivityIndicator()),
      error: (error, stackTrace) => EmptyState(
        icon: Glyphs.more,
        title: l10n.commonLoadError,
        message: l10n.commonErrorMessage,
        actionLabel: l10n.commonRetry,
        actionIcon: Glyphs.arrowBack,
        onAction: () => ref.invalidate(memeCountProvider),
      ),
    );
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
