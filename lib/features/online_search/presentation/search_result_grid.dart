import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../../app/theme/app_tokens.dart';
import '../../library/application/meme_playback_controller.dart';
import '../../library/presentation/grid_visibility.dart';
import '../../library/presentation/meme_grid.dart';
import '../../settings/application/settings_controller.dart';
import '../../settings/domain/app_settings.dart' show AnimationPolicy;
import '../application/online_search_controller.dart';
import 'search_result_tile.dart';
import 'search_state_views.dart';

/// 在线搜索结果网格（FR-OS-04 / FR-OS-07 / FR-OS-08 / D-OS-10 / D-OS-15 / D-OS-17）。
///
/// 不复用本地 `MemeGrid` 本体，复用公共可见集几何重算与图片框视觉：
/// - 仅视口内瓦片触发图片下载，动图复用三档策略与 8 槽并发上限；
/// - 滚动接近底部自动触发分页加载，支持底部 loading / 重试 footer；
/// - 无本地多选、无收藏按钮、无右键菜单。
class SearchResultGrid extends ConsumerStatefulWidget {
  const SearchResultGrid({
    super.key,
    required this.entries,
    this.scrollController,
    this.loadingMore = false,
    this.loadMoreError = false,
    this.onLoadMore,
    this.onRetryLoadMore,
  });

  final List<OnlineSearchEntry> entries;
  final ScrollController? scrollController;
  final bool loadingMore;
  final bool loadMoreError;
  final VoidCallback? onLoadMore;
  final VoidCallback? onRetryLoadMore;

  static const EdgeInsets padding = EdgeInsets.fromLTRB(24, 8, 24, 16);

  @override
  ConsumerState<SearchResultGrid> createState() => _SearchResultGridState();
}

class _SearchResultGridState extends ConsumerState<SearchResultGrid>
    with WidgetsBindingObserver {
  final GridVisibilityController _visibility = GridVisibilityController(
    debugLabelPrefix: 'online_search_grid',
  );

  /// 当前视口内可见的结果条目 localId 集合（D-OS-17：仅视口内瓦片触发下载）。
  Set<int> _visibleTileIds = <int>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didUpdateWidget(SearchResultGrid oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.entries, widget.entries)) {
      final aliveIds = <int>{for (final entry in widget.entries) entry.localId};
      _visibleTileIds = _visibleTileIds.intersection(aliveIds);
      _scheduleResync();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scheduleResync();
  }

  @override
  void didChangeMetrics() {
    _scheduleResync();
  }

  void _scheduleResync() {
    _visibility.scheduleResync(isMounted: () => mounted, onResync: _resync);
  }

  void _resync() {
    final policy = ref.read(
      settingsControllerProvider.select((settings) => settings.animationPolicy),
    );
    final allIds = <int>[for (final entry in widget.entries) entry.localId];
    final animatedIds = <int>{
      for (final entry in widget.entries)
        if (entry.item.isAnimated ?? false) entry.localId,
    };
    final aliveIds = <int>{...allIds};
    final visibleAll = _visibility.pruneAndCollectVisibleIds(
      candidateIds: allIds,
      aliveIds: aliveIds,
    );
    if (visibleAll == null) {
      return;
    }
    final nextVisibleSet = Set<int>.unmodifiable(visibleAll);
    if (!setEquals(_visibleTileIds, nextVisibleSet)) {
      setState(() {
        _visibleTileIds = nextVisibleSet;
      });
    }
    // 仅 autoplay 策略占用 8 槽并发播放槽；staticOnly / hover 不占播放槽（D-OS-10）。
    final visibleAnimated = policy == AnimationPolicy.autoplay
        ? <int>[
            for (final id in visibleAll)
              if (animatedIds.contains(id)) id,
          ]
        : const <int>[];
    ref.read(memePlaybackControllerProvider.notifier).setVisible(visibleAnimated);
  }

  void _handleScrollNotification(ScrollNotification notification) {
    _scheduleResync();
    if (notification.depth != 0) {
      return;
    }
    final metrics = notification.metrics;
    if (metrics.maxScrollExtent <= 0) {
      return;
    }
    if (metrics.pixels >= metrics.maxScrollExtent - 320 &&
        widget.onLoadMore != null &&
        !widget.loadingMore &&
        !widget.loadMoreError) {
      widget.onLoadMore!();
    }
  }

  @override
  Widget build(BuildContext context) {
    // 应用回到前台 / 切回库页 / 切换动图策略时重算可见集（AppShell 递增世代号）。
    ref.listen(memePlaybackResyncProvider, (_, _) => _scheduleResync());
    ref.listen(
      settingsControllerProvider.select((settings) => settings.animationPolicy),
      (_, _) => _scheduleResync(),
    );
    final outlineColor = AppTokens.tileOutline(Theme.of(context).colorScheme);
    final tileExtent = ref.watch(
      settingsControllerProvider.select(
        (settings) => settings.previewTileSize.extent,
      ),
    );
    _scheduleResync();

    final footer = widget.loadingMore
        ? const SearchLoadMoreLoadingFooter()
        : widget.loadMoreError && widget.onRetryLoadMore != null
        ? SearchLoadMoreRetryFooter(onRetry: widget.onRetryLoadMore!)
        : null;

    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        _handleScrollNotification(notification);
        return false;
      },
      child: KeyedSubtree(
        key: _visibility.viewportKey,
        child: CustomScrollView(
          key: const ValueKey('online_search_result_grid'),
          controller: widget.scrollController,
          slivers: [
            SliverPadding(
              padding: SearchResultGrid.padding,
              sliver: SliverGrid(
                gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: tileExtent,
                  mainAxisSpacing: MemeGrid.spacing,
                  crossAxisSpacing: MemeGrid.spacing,
                ),
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final entry = widget.entries[index];
                    return KeyedSubtree(
                      key: _visibility.keyFor(entry.localId),
                      child: SearchResultTile(
                        key: ValueKey('online_search_tile_${entry.localId}'),
                        entry: entry,
                        outlineColor: outlineColor,
                        tileExtent: tileExtent,
                        isInViewport: _visibleTileIds.contains(entry.localId),
                      ),
                    );
                  },
                  childCount: widget.entries.length,
                ),
              ),
            ),
            if (footer != null) SliverToBoxAdapter(child: footer),
          ],
        ),
      ),
    );
  }
}
