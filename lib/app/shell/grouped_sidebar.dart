import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../core/db/daos/tag_dao.dart';
import '../../core/db/database_providers.dart';
import '../../features/library/application/library_filter_controller.dart';
import '../../features/settings/application/settings_controller.dart';
import '../app_info.dart';
import '../l10n/generated/app_localizations.dart';
import '../widgets/brand_mark.dart';
import 'navigation_destinations.dart';

class GroupedSidebar extends ConsumerWidget {
    const GroupedSidebar({
        super.key,
        required this.selectedSection,
        required this.onSelected,
    });

    final AppSection selectedSection;
    final ValueChanged<AppNavigationItem> onSelected;

    @override
    Widget build(BuildContext context, WidgetRef ref) {
        final l10n = AppLocalizations.of(context);
        final scheme = Theme.of(context).colorScheme;
        final filters = ref.watch(libraryFilterControllerProvider);
        final collapsed = ref.watch(
            settingsControllerProvider.select(
                (settings) => settings.sidebarTagsCollapsed,
            ),
        );
        final tags = ref.watch(tagSummariesProvider);
        final count = ref.watch(memeCountProvider);
        final tagItems = tags.asData?.value ?? const <TagWithCount>[];

        return SizedBox(
            width: 264,
            child: Surface(
                color: scheme.chromeSurface,
                child: SafeArea(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                            Padding(
                                padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
                                child: Row(
                                    children: [
                                        const BrandMark(size: 40),
                                        const SizedBox(width: 12),
                                        Expanded(
                                            child: Text(
                                                AppInfo.name,
                                                style: AppTextStyle.headline.of(
                                                    context,
                                                ),
                                            ),
                                        ),
                                    ],
                                ),
                            ),
                            for (final item in desktopNavigationItems)
                                _SidebarRow(
                                    key: ValueKey(item),
                                    leading: GlyphIcon(item.glyph),
                                    label: item.label(l10n),
                                    height: 44,
                                    selected: item.section == selectedSection,
                                    onTap: () => onSelected(item),
                                ),
                            const Padding(
                                padding: EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 8,
                                ),
                                child: Divider(height: 1, thickness: 1),
                            ),
                            CollapsibleHeader(
                                label: l10n.libraryTagGroup,
                                count: tagItems.length,
                                unfold: AlwaysStoppedAnimation<double>(
                                    collapsed ? 0 : 1,
                                ),
                                onToggle: () {
                                    ref
                                        .read(settingsControllerProvider.notifier)
                                        .setSidebarTagsCollapsed(!collapsed);
                                },
                            ),
                            Expanded(
                                child: collapsed
                                    ? const SizedBox.shrink()
                                    : SingleChildScrollView(
                                        padding: const EdgeInsets.only(bottom: 12),
                                        child: _TagFilters(
                                            filters: filters,
                                            tags: tags,
                                            totalCount: count.asData?.value,
                                        ),
                                    ),
                            ),
                        ],
                    ),
                ),
            ),
        );
    }
}

class _TagFilters extends ConsumerWidget {
    const _TagFilters({
        required this.filters,
        required this.tags,
        required this.totalCount,
    });

    final LibraryFilterState filters;
    final AsyncValue<List<TagWithCount>> tags;
    final int? totalCount;

    @override
    Widget build(BuildContext context, WidgetRef ref) {
        final l10n = AppLocalizations.of(context);
        final controller = ref.read(libraryFilterControllerProvider.notifier);
        final scheme = Theme.of(context).colorScheme;

        return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
                _SidebarRow(
                    leading: GlyphIcon(AppNavigationItem.library.glyph),
                    label: l10n.libraryAll,
                    trailing: totalCount == null ? null : '$totalCount',
                    height: 36,
                    selected: filters.isAllSelected,
                    onTap: controller.selectAll,
                ),
                _SidebarRow(
                    leading: const GlyphIcon(_starGlyph),
                    label: l10n.libraryFavorites,
                    height: 36,
                    selected: filters.onlyFavorites,
                    onTap: controller.selectFavorites,
                ),
                _SidebarRow(
                    leading: const GlyphIcon(_untaggedGlyph),
                    label: l10n.libraryUntagged,
                    height: 36,
                    selected: filters.onlyUntagged,
                    onTap: controller.selectUntagged,
                ),
                ...switch (tags) {
                    AsyncData(:final value) => <Widget>[
                        for (final item in value)
                            _SidebarRow(
                                key: ValueKey(item.tag.id),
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
                                label: item.tag.name,
                                trailing: '${item.count}',
                                height: 36,
                                selected: filters.selectedTagIds.contains(
                                    item.tag.id,
                                ),
                                onTap: () => controller.toggleTag(item.tag.id),
                            ),
                    ],
                    AsyncError() => <Widget>[
                        _SidebarRow(
                            leading: const GlyphIcon(Glyphs.more),
                            label: l10n.commonRetry,
                            height: 36,
                            onTap: () => ref.invalidate(tagSummariesProvider),
                        ),
                    ],
                    _ => const <Widget>[
                        Padding(
                            padding: EdgeInsets.all(16),
                            child: Center(child: ActivityIndicator()),
                        ),
                    ],
                },
                _SidebarRow(
                    leading: GlyphIcon(AppNavigationItem.importAction.glyph),
                    label: l10n.tagsCreate,
                    height: 36,
                    onTap: () => BannerHost.maybeOf(
                        context,
                    )?.show(l10n.tagsComingSoon),
                ),
            ],
        );
    }
}

class _SidebarRow extends StatelessWidget {
    const _SidebarRow({
        super.key,
        required this.leading,
        required this.label,
        required this.height,
        required this.onTap,
        this.trailing,
        this.selected = false,
    });

    final Widget leading;
    final String label;
    final String? trailing;
    final double height;
    final bool selected;
    final VoidCallback onTap;

    @override
    Widget build(BuildContext context) {
        final scheme = Theme.of(context).colorScheme;
        final selectedFill = scheme.primary.withValues(
            alpha: scheme.brightness == Brightness.dark ? 0.24 : 0.12,
        );
        return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
            child: Semantics(
                button: true,
                selected: selected,
                child: FocusRing(
                    shape: AppShape.all(10),
                    child: PressRegion(
                        onTap: onTap,
                        shape: AppShape.all(10),
                        fill: selected ? selectedFill : null,
                        overlay: PressRegion.pressOverlay,
                        child: SizedBox(
                            height: height,
                            child: Stack(
                                children: [
                                    Positioned.fill(
                                        child: ListRow(
                                            leading: SizedBox(
                                                width: 24,
                                                height: 24,
                                                child: Center(child: leading),
                                            ),
                                            title: Text(
                                                label,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                            ),
                                            trailing: trailing == null
                                                ? null
                                                : Text(trailing!),
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 12,
                                            ),
                                            minVerticalPadding: 0,
                                            minHeight: height,
                                        ),
                                    ),
                                    if (selected)
                                        PositionedDirectional(
                                            start: 0,
                                            top: (height - 20) / 2,
                                            child: Container(
                                                width: 3,
                                                height: 20,
                                                decoration: BoxDecoration(
                                                    color: scheme.primary,
                                                    borderRadius:
                                                        BorderRadius.circular(2),
                                                ),
                                            ),
                                        ),
                                ],
                            ),
                        ),
                    ),
                ),
            ),
        );
    }
}

const _starGlyph = Glyph([
    GlyphPolyline([
        GlyphVertex(12, 3),
        GlyphVertex(14.8, 8.7),
        GlyphVertex(21, 9.6),
        GlyphVertex(16.5, 14),
        GlyphVertex(17.6, 20.2),
        GlyphVertex(12, 17.2),
        GlyphVertex(6.4, 20.2),
        GlyphVertex(7.5, 14),
        GlyphVertex(3, 9.6),
        GlyphVertex(9.2, 8.7),
    ], closed: true),
]);

const _untaggedGlyph = Glyph([
    GlyphCircle(12, 12, 8.5),
    GlyphPolyline([
        GlyphVertex(6, 18),
        GlyphVertex(18, 6),
    ], role: GlyphRole.line),
]);
