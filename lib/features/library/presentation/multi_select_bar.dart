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
import '../../takeout/application/share_service.dart';
import '../application/library_grid.dart';
import '../application/library_selection_controller.dart';
import '../application/meme_actions.dart';

/// 多选底部操作条（FR-UX39 / D-UX40）：底部居中悬浮胶囊容器，保留「已选 N 张」
/// 计数，动作按钮为胶囊从左到右排列，超出可用宽度自动换行到下一行；按钮保持
/// ≥ 44 dp 触控目标。多选未激活时不占位。
///
/// 「分享」仅 Android 且恰好 1 张可用（FR-M4-06 / A-M4-02）；
/// 「全选」选择当前已加载项（D-UX39 / Q-UX26 B），全部已选时禁用。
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
    final grid = ref.watch(libraryGridProvider).value;
    // 「复制」「分享」仅恰好 1 张可用（A-M3-02 / FR-M4-06）。
    final singleMeme = count == 1 ? _findMeme(grid, ids.single) : null;
    final supportsShare = ref.watch(
      platformServicesProvider.select((s) => s.supportsSystemShare),
    );

    // 「全选」范围：当前已加载到网格中的全部图片（Q-UX26 B，与 Ctrl+A 同口径）。
    final loadedIds = [if (grid != null) for (final meme in grid.memes) meme.id];
    final selectAllDisabled =
        loadedIds.isEmpty || selection.selectedIds.containsAll(loadedIds);

    final actions = <Widget>[
      _action(
        context,
        l10n.multiSelectTag,
        () => unawaited(showTagPickerPanel(context, ids)),
      ),
      _action(
        context,
        l10n.memeActionFavorite,
        () => unawaited(
          _run(context, () => ref.read(memeActionsProvider).favorite(ids)),
        ),
      ),
      _action(
        context,
        l10n.memeActionUnfavorite,
        () => unawaited(
          _run(context, () => ref.read(memeActionsProvider).unfavorite(ids)),
        ),
      ),
      if (supportsShare)
        _action(
          context,
          l10n.memeActionShare,
          singleMeme == null ? null : () => unawaited(_share(singleMeme)),
        ),
      _action(
        context,
        l10n.memeActionCopy,
        singleMeme == null
            ? null
            : () => unawaited(
                showCopyFeedback(context, () async {
                  await ref
                      .read(platformServicesProvider)
                      .copyImage(
                        ref
                            .read(appPathsProvider)
                            .memeFile(singleMeme.fileName)
                            .path,
                      );
                  return true;
                }),
              ),
      ),
      _action(
        context,
        l10n.memeActionDelete,
        () => unawaited(_confirmDelete(context, ids)),
      ),
      _action(
        context,
        l10n.multiSelectSelectAll,
        () => ref
            .read(librarySelectionControllerProvider.notifier)
            .selectAll(loadedIds),
        enabled: !selectAllDisabled,
      ),
      _action(
        context,
        l10n.commonCancel,
        () => ref.read(librarySelectionControllerProvider.notifier).clear(),
      ),
    ];

    return Align(
      alignment: Alignment.bottomCenter,
      child: DecoratedBox(
        key: const ValueKey('multi_select_bar_surface'),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(24),
          boxShadow: const [
            BoxShadow(
              color: Color(0x33000000),
              blurRadius: 16,
              offset: Offset(0, 6),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Padding(
                key: const ValueKey('multi_select_count'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 4,
                  vertical: 12,
                ),
                child: Text(l10n.multiSelectCount(count), maxLines: 1),
              ),
              ...actions,
            ],
          ),
        ),
      ),
    );
  }

  Widget _action(
    BuildContext context,
    String label,
    VoidCallback? onPressed, {
    bool enabled = true,
  }) {
    // 胶囊按钮（FR-UX39 / D-UX40）。禁用态用「无操作回调 + 半透明」呈现，
    // 避免 onPressed 在点击中突变为 null 触发 Flutter 框架的 focus 断言。
    final button = TextButton(
      key: ValueKey('multi_select_action_$label'),
      onPressed: enabled ? onPressed : () {},
      child: Text(label),
    );
    return enabled ? button : Opacity(opacity: 0.38, child: button);
  }

  /// Android 单张系统分享（FR-M4-06 / Issue #40 / #41）：经分享服务准备后调起
  /// 系统分享面板（动图规格化 / 大图压缩，原图不动），失败分类提示；进行中守卫防重。
  Future<void> _share(Meme meme) async {
    if (_sharing) {
      return;
    }
    _sharing = true;
    ShareOutcome? outcome;
    try {
      final shared = await showShareFeedback(context, () async {
        outcome = await ref.read(shareServiceProvider).share(meme);
      });
      final result = outcome;
      if (shared && result != null && mounted) {
        showShareOutcomeFeedback(context, result);
      }
    } finally {
      _sharing = false;
    }
  }

  Meme? _findMeme(LibraryGridData? grid, int id) {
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
}
