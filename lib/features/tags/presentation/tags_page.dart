import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/l10n/generated/app_localizations.dart';
import '../../../core/db/database_providers.dart';
import '../../common/widgets/empty_state.dart';

class TagsPage extends ConsumerWidget {
  const TagsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final tags = ref.watch(tagSummariesProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  l10n.tagsTitle,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Tooltip(
                message: l10n.tagsComingSoon,
                child: TextButton.icon(
                  onPressed: null,
                  icon: const Icon(Icons.merge_type),
                  label: Text(l10n.tagsMerge),
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: tags.when(
            data: (items) {
              if (items.isEmpty) {
                return EmptyState(
                  icon: Icons.sell_outlined,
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
                      ? theme.colorScheme.outline
                      : Color(item.tag.color!);
                  return Card(
                    margin: EdgeInsets.zero,
                    child: ListTile(
                      leading: CircleAvatar(radius: 8, backgroundColor: color),
                      title: Text(item.tag.name),
                      subtitle: Text(l10n.tagsCount(item.count)),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: l10n.tagsColor,
                            onPressed: () => _showComingSoon(context, l10n),
                            icon: const Icon(Icons.palette_outlined),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: l10n.tagsRename,
                            onPressed: () => _showComingSoon(context, l10n),
                            icon: const Icon(Icons.edit_outlined),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: l10n.tagsDelete,
                            onPressed: () => _showComingSoon(context, l10n),
                            icon: const Icon(Icons.delete_outline),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, stackTrace) => EmptyState(
              icon: Icons.error_outline,
              title: l10n.commonLoadError,
              message: l10n.commonErrorMessage,
              actionLabel: l10n.commonRetry,
              actionIcon: Icons.refresh,
              onAction: () => ref.invalidate(tagSummariesProvider),
            ),
          ),
        ),
      ],
    );
  }

  void _showComingSoon(BuildContext context, AppLocalizations l10n) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(l10n.tagsComingSoon)));
  }
}
