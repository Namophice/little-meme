import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../../app/l10n/generated/app_localizations.dart';
import '../../../core/db/app_database.dart' show Meme;
import '../../../core/storage/storage_providers.dart';
import '../../../platform/platform_services.dart';
import '../../common/widgets/banner_feedback.dart';
import '../../common/widgets/delete_confirm_dialog.dart';
import '../../common/widgets/tag_picker_panel.dart';
import '../application/library_grid.dart';
import '../application/library_selection_controller.dart';
import '../application/meme_actions.dart';

/// 多选底部操作条（T-M3-04 / §2.3）：桌面底部居中悬浮，移动端位于 dock 上方
/// 安全区；窄屏横向滚动。多选未激活时不占位。
class MultiSelectBar extends ConsumerWidget {
    const MultiSelectBar({super.key});

    @override
    Widget build(BuildContext context, WidgetRef ref) {
        final l10n = AppLocalizations.of(context);
        final selection = ref.watch(librarySelectionControllerProvider);
        if (!selection.isActive) {
            return const SizedBox.shrink();
        }
        final scheme = Theme.of(context).colorScheme;
        final count = selection.count;
        final ids = selection.selectedIds.toList(growable: false);
        // 「复制」仅恰好 1 张可用（A-M3-02）。
        final singleMeme = count == 1
            ? _findMeme(ref, ids.single)
            : null;

        return Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Center(
                child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: DecoratedBox(
                        decoration: BoxDecoration(
                            color: scheme.surfaceContainerHigh,
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: const [
                                BoxShadow(
                                    color: Color(0x33000000),
                                    blurRadius: 16,
                                    offset: Offset(0, 6),
                                ),
                            ],
                        ),
                        child: Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 4,
                            ),
                            child: Row(
                                children: [
                                    Flexible(
                                        child: Text(
                                            l10n.multiSelectCount(count),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                        ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                        child: SingleChildScrollView(
                                            scrollDirection: Axis.horizontal,
                                            child: Row(
                                                children: [
                                                    _action(
                                                        context,
                                                        l10n.multiSelectTag,
                                                        () => unawaited(
                                                            showTagPickerPanel(
                                                                context,
                                                                ids,
                                                            ),
                                                        ),
                                                    ),
                                                    _action(
                                                        context,
                                                        l10n.memeActionFavorite,
                                                        () => unawaited(
                                                            _run(
                                                                context,
                                                                () => ref
                                                                    .read(
                                                                        memeActionsProvider,
                                                                    )
                                                                    .favorite(ids),
                                                            ),
                                                        ),
                                                    ),
                                                    _action(
                                                        context,
                                                        l10n.memeActionUnfavorite,
                                                        () => unawaited(
                                                            _run(
                                                                context,
                                                                () => ref
                                                                    .read(
                                                                        memeActionsProvider,
                                                                    )
                                                                    .unfavorite(ids),
                                                            ),
                                                        ),
                                                    ),
                                                    _action(
                                                        context,
                                                        l10n.memeActionCopy,
                                                        singleMeme == null
                                                            ? null
                                                            : () => unawaited(
                                                                showCopyFeedback(
                                                                    context,
                                                                    () async {
                                                                        await ref
                                                                            .read(
                                                                                platformServicesProvider,
                                                                            )
                                                                            .copyImage(
                                                                                ref.read(appPathsProvider).memeFile(singleMeme.fileName).path,
                                                                            );
                                                                        return true;
                                                                    },
                                                                ),
                                                            ),
                                                    ),
                                                    _action(
                                                        context,
                                                        l10n.memeActionDelete,
                                                        () => unawaited(
                                                            _confirmDelete(
                                                                context,
                                                                ref,
                                                                ids,
                                                            ),
                                                        ),
                                                    ),
                                                ],
                                            ),
                                        ),
                                    ),
                                    const SizedBox(width: 8),
                                    _action(
                                        context,
                                        l10n.commonCancel,
                                        () => ref
                                            .read(
                                                librarySelectionControllerProvider
                                                    .notifier,
                                            )
                                            .clear(),
                                    ),
                                ],
                            ),
                        ),
                    ),
                ),
            ),
        );
    }

    Widget _action(
        BuildContext context,
        String label,
        VoidCallback? onPressed,
    ) {
        return TextButton(onPressed: onPressed, child: Text(label));
    }

    Meme? _findMeme(WidgetRef ref, int id) {
        final grid = ref.watch(libraryGridProvider).value;
        if (grid == null) {
            return null;
        }
        for (final meme in grid.memes) {
            if (meme.id == id) {
                return meme;
            }
        }
        return null;
    }

    /// 批量动作失败：保留选中集并 Banner（§2.3）。
    Future<void> _run(
        BuildContext context,
        Future<void> Function() action,
    ) async {
        try {
            await action();
        } catch (_) {
            // 失败细节由 MemeActions 记录日志；UI 只提示。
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

    Future<void> _confirmDelete(
        BuildContext context,
        WidgetRef ref,
        List<int> ids,
    ) async {
        final confirmed = await showDeleteConfirmDialog(
            context,
            count: ids.length,
        );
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
}
