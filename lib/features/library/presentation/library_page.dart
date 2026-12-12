import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/l10n/generated/app_localizations.dart';
import '../../../core/db/daos/tag_dao.dart';
import '../../../core/db/database_providers.dart';
import '../../../core/db/sort.dart';
import '../../common/widgets/empty_state.dart';
import '../../import/presentation/import_options_sheet.dart';
import '../../settings/application/settings_controller.dart';

class LibraryPage extends ConsumerStatefulWidget {
  const LibraryPage({super.key});

  @override
  ConsumerState<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends ConsumerState<LibraryPage> {
  final Set<int> _selectedTagIds = <int>{};
  final TextEditingController _searchController = TextEditingController();

  late MemeSort _sort;
  bool _onlyFavorites = false;
  bool _onlyUntagged = false;

  @override
  void initState() {
    super.initState();
    _sort = ref.read(settingsControllerProvider).defaultSort;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool get _isAllSelected =>
      !_onlyFavorites && !_onlyUntagged && _selectedTagIds.isEmpty;

  bool get _hasActiveFilters =>
      !_isAllSelected || _searchController.text.trim().isNotEmpty;

  void _selectAll() {
    setState(() {
      _onlyFavorites = false;
      _onlyUntagged = false;
      _selectedTagIds.clear();
    });
  }

  void _selectFavorites() {
    setState(() {
      _onlyFavorites = true;
      _onlyUntagged = false;
      _selectedTagIds.clear();
    });
  }

  void _selectUntagged() {
    setState(() {
      _onlyFavorites = false;
      _onlyUntagged = true;
      _selectedTagIds.clear();
    });
  }

  void _toggleTag(int tagId) {
    setState(() {
      _onlyFavorites = false;
      _onlyUntagged = false;
      if (!_selectedTagIds.add(tagId)) {
        _selectedTagIds.remove(tagId);
      }
    });
  }

  void _clearFilters() {
    setState(() {
      _searchController.clear();
      _onlyFavorites = false;
      _onlyUntagged = false;
      _selectedTagIds.clear();
    });
  }

  Future<void> _handleImport() async {
    final l10n = AppLocalizations.of(context);
    final source = await showImportOptionsSheet(context);
    if (!mounted || source == null) {
      return;
    }
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(l10n.importComingSoon)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tags = ref.watch(tagSummariesProvider);
    final count = ref.watch(memeCountProvider);
    final isDesktop = MediaQuery.sizeOf(context).width >= 900;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildHeader(context, l10n, count, isDesktop),
        const Divider(height: 1),
        if (!isDesktop) _buildMobileFilterBar(context, l10n, tags),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (isDesktop) ...[
                SizedBox(
                  width: 240,
                  child: _buildTagSidebar(context, l10n, tags),
                ),
                const VerticalDivider(width: 1),
              ],
              Expanded(child: _buildContent(context, l10n, count)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildHeader(
    BuildContext context,
    AppLocalizations l10n,
    AsyncValue<int> count,
    bool isDesktop,
  ) {
    final theme = Theme.of(context);
    final countLabel = switch (count) {
      AsyncData(:final value) =>
        _hasActiveFilters
            ? l10n.libraryFilteredCount(value)
            : l10n.libraryCount(value),
      AsyncError() => l10n.commonLoadError,
      _ => '…',
    };

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.navLibrary,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      countLabel,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                onPressed: _handleImport,
                icon: const Icon(Icons.add_photo_alternate_outlined),
                label: Text(l10n.importTitle),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: _buildSearchField(l10n)),
              const SizedBox(width: 12),
              _buildSortMenu(context, l10n),
              if (isDesktop) ...[
                const SizedBox(width: 12),
                FilterChip(
                  selected: _onlyFavorites,
                  onSelected: (selected) {
                    if (selected) {
                      _selectFavorites();
                    } else {
                      _selectAll();
                    }
                  },
                  avatar: const Icon(Icons.star_outline, size: 18),
                  label: Text(l10n.libraryOnlyFavorites),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSearchField(AppLocalizations l10n) {
    return TextField(
      controller: _searchController,
      onChanged: (_) => setState(() {}),
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        isDense: true,
        hintText: l10n.librarySearchHint,
        prefixIcon: const Icon(Icons.search, size: 20),
        suffixIcon: _searchController.text.isEmpty
            ? null
            : IconButton(
                tooltip: l10n.libraryClearFilters,
                onPressed: () {
                  _searchController.clear();
                  setState(() {});
                },
                icon: const Icon(Icons.close, size: 18),
              ),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }

  Widget _buildSortMenu(BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);
    return PopupMenuButton<MemeSort>(
      tooltip: l10n.librarySortLabel,
      initialValue: _sort,
      onSelected: (value) => setState(() => _sort = value),
      itemBuilder: (context) => MemeSort.values
          .map(
            (sort) => PopupMenuItem<MemeSort>(
              value: sort,
              child: Text(_sortLabel(l10n, sort)),
            ),
          )
          .toList(growable: false),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          border: Border.all(color: theme.colorScheme.outlineVariant),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.sort, size: 18),
            const SizedBox(width: 6),
            Text(_sortLabel(l10n, _sort), style: theme.textTheme.bodyMedium),
            const SizedBox(width: 4),
            const Icon(Icons.arrow_drop_down, size: 18),
          ],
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
      height: 56,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        children: [
          FilterChip(
            selected: _isAllSelected,
            onSelected: (_) => _selectAll(),
            label: Text(l10n.libraryAll),
          ),
          const SizedBox(width: 8),
          FilterChip(
            selected: _onlyFavorites,
            onSelected: (selected) =>
                selected ? _selectFavorites() : _selectAll(),
            avatar: const Icon(Icons.star_outline, size: 18),
            label: Text(l10n.libraryFavorites),
          ),
          const SizedBox(width: 8),
          FilterChip(
            selected: _onlyUntagged,
            onSelected: (selected) =>
                selected ? _selectUntagged() : _selectAll(),
            label: Text(l10n.libraryUntagged),
          ),
          for (final item in tagItems) ...[
            const SizedBox(width: 8),
            FilterChip(
              selected: _selectedTagIds.contains(item.tag.id),
              onSelected: (_) => _toggleTag(item.tag.id),
              avatar: _TagDot(color: item.tag.color),
              label: Text(item.tag.name),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTagSidebar(
    BuildContext context,
    AppLocalizations l10n,
    AsyncValue<List<TagWithCount>> tags,
  ) {
    final theme = Theme.of(context);

    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      children: [
        if (_selectedTagIds.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
            child: Text(
              l10n.librarySelectedTags(_selectedTagIds.length),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
          ),
        _SidebarTile(
          icon: Icons.apps,
          label: l10n.libraryAll,
          selected: _isAllSelected,
          onTap: _selectAll,
        ),
        _SidebarTile(
          icon: Icons.star_outline,
          label: l10n.libraryFavorites,
          selected: _onlyFavorites,
          onTap: _selectFavorites,
        ),
        _SidebarTile(
          icon: Icons.label_off_outlined,
          label: l10n.libraryUntagged,
          selected: _onlyUntagged,
          onTap: _selectUntagged,
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Divider(),
        ),
        tags.when(
          data: (items) => Column(
            children: [
              for (final item in items)
                _SidebarTile(
                  icon: Icons.circle,
                  iconColor: item.tag.color == null
                      ? theme.colorScheme.outline
                      : Color(item.tag.color!),
                  iconSize: 12,
                  label: item.tag.name,
                  trailing: Text(
                    '${item.count}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  selected: _selectedTagIds.contains(item.tag.id),
                  onTap: () => _toggleTag(item.tag.id),
                ),
              if (items.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    l10n.tagsEmptyBody,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
            ],
          ),
          loading: () => const Padding(
            padding: EdgeInsets.all(16),
            child: LinearProgressIndicator(),
          ),
          error: (error, stackTrace) => Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.commonLoadError),
                TextButton(
                  onPressed: () => ref.invalidate(tagSummariesProvider),
                  child: Text(l10n.commonRetry),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildContent(
    BuildContext context,
    AppLocalizations l10n,
    AsyncValue<int> count,
  ) {
    final theme = Theme.of(context);

    return count.when(
      data: (total) {
        if (total == 0) {
          return EmptyState(
            icon: _hasActiveFilters
                ? Icons.filter_alt_off_outlined
                : Icons.emoji_emotions_outlined,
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
                ? Icons.filter_alt_off_outlined
                : Icons.add_photo_alternate_outlined,
            onAction: _hasActiveFilters ? _clearFilters : _handleImport,
          );
        }

        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.grid_view_rounded,
                size: 48,
                color: theme.colorScheme.outline,
              ),
              const SizedBox(height: 12),
              Text(
                l10n.libraryCount(total),
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Text(
                l10n.gridComingSoon,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, stackTrace) => EmptyState(
        icon: Icons.error_outline,
        title: l10n.commonLoadError,
        message: l10n.commonErrorMessage,
        actionLabel: l10n.commonRetry,
        actionIcon: Icons.refresh,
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

class _SidebarTile extends StatelessWidget {
  const _SidebarTile({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.iconColor,
    this.iconSize = 20,
    this.trailing,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color? iconColor;
  final double iconSize;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      dense: true,
      selected: selected,
      selectedTileColor: Theme.of(context).colorScheme.primaryContainer,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      leading: Icon(icon, size: iconSize, color: iconColor),
      title: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: trailing,
      onTap: onTap,
    );
  }
}

class _TagDot extends StatelessWidget {
  const _TagDot({required this.color});

  final int? color;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(
          color: color == null
              ? Theme.of(context).colorScheme.outline
              : Color(color!),
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}
