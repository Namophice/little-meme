import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../../app/l10n/generated/app_localizations.dart';
import '../../../app/shell/navigation_destinations.dart';
import '../../../core/db/database_providers.dart';
import '../../common/widgets/empty_state.dart';

class TagsPage extends ConsumerWidget {
  const TagsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final tags = ref.watch(tagSummariesProvider);

    return PrismScaffold(
      bar: ScaffoldBar(
        isCompact: ViewScope.isMobileOf(context),
        listenable: kAlwaysDismissedAnimation,
        loading: const AlwaysStoppedAnimation<bool>(false),
        builder: (context) => AppBar(
          title: Text(l10n.tagsTitle),
          actions: [
            Tooltip(
              message: l10n.tagsComingSoon,
              child: TextButton(
                onPressed: null,
                child: Text(l10n.tagsMerge),
              ),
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
              return ContextMenuRegion(
                menuItems: [
                  PopupMenuItem(
                    label: l10n.tagsColor,
                    onPressed: () => _showComingSoon(context, l10n),
                  ),
                  PopupMenuItem(
                    label: l10n.tagsRename,
                    onPressed: () => _showComingSoon(context, l10n),
                  ),
                  PopupMenuItem(
                    label: l10n.tagsDelete,
                    danger: true,
                    onPressed: () => _showComingSoon(context, l10n),
                  ),
                ],
                child: Card(
                  inert: true,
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

  void _showComingSoon(BuildContext context, AppLocalizations l10n) {
    BannerHost.maybeOf(context)?.show(l10n.tagsComingSoon);
  }
}
