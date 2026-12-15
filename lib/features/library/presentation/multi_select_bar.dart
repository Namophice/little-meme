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
///
/// 「分享」仅 Android 且恰好 1 张可用（FR-M4-06 / A-M4-02）。
class MultiSelectBar extends ConsumerStatefulWidget {
    const MultiSelectBar({super.key});

    @override
    ConsumerState<MultiSelectBar> createState() => _MultiSelectBarState();
}

class _MultiSelectBarState extends ConsumerState<MultiSelectBar> {
    /// 分享进行中守卫：防止重复调起系统分享面板（计划 C.9）。
    bool _sharing = false;

    @override
    Widget build(BuildContext context) {
        final l10n = AppLocalizations.of(context);
        final selection = ref.watch(librarySelectionControllerProvider);
        if (!selection.isActive) {
            return const SizedBox.shrink();
        }
        final scheme = Theme.of(context).colorScheme;
        final count = selection.count;
        final ids = selection.selectedIds.toList(growable: false);
        // 「复制」「分享」仅恰好 1 张可用（A-M3-02 / FR-M4-06）。
        final singleMeme = count == 1 ? _findMeme(ids.single) : null;
        final supportsShare = ref.watch(
            platformServicesProvider.select((s) => s.supportsSystemShare),
        );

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
                                                    if (supportsShare)
                                                        _action(
                                                            context,
                                                            l10n.memeActionShare,
                                                            singleMeme == null
                                                                ? null
                                                                : () => unawaited(
                                                                    _share(
                                                                        singleMeme,
                                                                    ),
                                                                ),
                                                        ),
                                                    _action(
                                                        context,
                                                        l10n.memeActionDelete,
                                                        () => unawaited(
                                                            _confirmDelete(
                                                                context,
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

    /// Android 单张系统分享（FR-M4-06）：原图文件，失败分类提示；进行中守卫防重。
    Future<void> _share(Meme meme) async {
        if (_sharing) {
            return;
        }
        _sharing = true;
        try {
            await showShareFeedback(context, () async {
                await ref.read(platformServicesProvider).shareImage(
                    ref.read(appPathsProvider).memeFile(meme.fileName).path,
                );
            });
        } finally {
            _sharing = false;
        }
    }

    Meme? _findMeme(int id) {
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

    Future<void> _confirmDelete(BuildContext context, List<int> ids) async {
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
