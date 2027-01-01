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
///
/// 动作分类与自动退出（F1 / FR-I49-03 / D-I49-04 / D-I49-14）：
/// - **选择型**：全选、取消全选、取消 —— 不触发自动退出（「取消」本身即退出）；
/// - **执行型**：收藏、取消收藏、复制、分享、删除 —— **成功完成后**清空选择并
///   退出多选；动作失败或用户取消删除二次确认时**不退出**，保留选择便于重试。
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
        l10n.memeActionFavorite,
        () => unawaited(
          _runExecution(context, () => ref.read(memeActionsProvider).favorite(ids)),
        ),
      ),
      _action(
        context,
        l10n.memeActionUnfavorite,
        () => unawaited(
          _runExecution(
            context,
            () => ref.read(memeActionsProvider).unfavorite(ids),
          ),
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
        singleMeme == null ? null : () => unawaited(_copy(singleMeme)),
      ),
      _action(
        context,
        l10n.memeActionDelete,
        () => unawaited(_confirmDelete(context, ids)),
      ),
      // 选择型动作：保持多选模式（D-I49-04）。
      _action(
        context,
        l10n.multiSelectSelectAll,
        () => ref
            .read(librarySelectionControllerProvider.notifier)
            .selectAll(loadedIds),
        enabled: !selectAllDisabled,
      ),
      // 「取消」本身即退出多选（D-I49-04）。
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

  /// 执行型动作成功后退出多选（F1 / FR-I49-03 / D-I49-14）。
  ///
  /// 与动作结果在同一次状态更新里完成，避免闪烁；失败路径不调用本方法。
  void _exitSelectionAfterSuccess() {
    ref.read(librarySelectionControllerProvider.notifier).clear();
  }

  /// 执行型动作统一入口：成功 → 退出多选；失败 → 保留选择并 Banner（§2.3）。
  Future<void> _runExecution(
    BuildContext context,
    Future<void> Function() action,
  ) async {
    try {
      await action();
    } catch (_) {
      // 失败细节由 MemeActions 记录日志；UI 只提示，且**保持多选**（D-I49-14）。
      if (!context.mounted) {
        return;
      }
      showAppBanner(
        context,
        AppLocalizations.of(context).commonErrorMessage,
        BannerLevel.error,
      );
      return;
    }
    if (!mounted) {
      return;
    }
    _exitSelectionAfterSuccess();
  }

  /// 复制执行型动作：以 `showCopyFeedback` 返回值为准——复制成功才退出多选。
  Future<void> _copy(Meme meme) async {
    final copied = await showCopyFeedback(context, () async {
      await ref
          .read(platformServicesProvider)
          .copyImage(ref.read(appPathsProvider).memeFile(meme.fileName).path);
      return true;
    });
    if (!copied || !mounted) {
      return;
    }
    _exitSelectionAfterSuccess();
  }
  /// Android 单张系统分享（FR-M4-06 / Issue #40 / #41）：经分享服务准备后调起
  /// 系统分享面板（动图规格化 / 大图压缩，原图不动），失败分类提示；进行中守卫防重。
  Future<void> _share(Meme meme) async {
    if (_sharing) {
      return;
    }
    _sharing = true;
    ShareOutcome? outcome;
    var shared = false;
    try {
      shared = await showShareFeedback(context, () async {
        outcome = await ref.read(shareServiceProvider).share(meme);
      });
      final result = outcome;
      if (shared && result != null && mounted) {
        showShareOutcomeFeedback(context, result);
      }
    } finally {
      _sharing = false;
    }
    // 以 `shared && outcome != null` 为准：分享确实发起成功才退出多选（D-I49-14）。
    if (!shared || outcome == null || !mounted) {
      return;
    }
    _exitSelectionAfterSuccess();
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

  Future<void> _confirmDelete(BuildContext context, List<int> ids) async {
    final confirmed = await showDeleteConfirmDialog(context, count: ids.length);
    // 用户取消二次确认：保持多选（D-I49-04 / D-I49-14）。
    if (!confirmed || !mounted) {
      return;
    }
    await _runExecution(
      this.context,
      () => ref.read(memeActionsProvider).deleteMemes(ids),
    );
  }
}
