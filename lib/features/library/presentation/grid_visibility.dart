import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../common/widgets/checkerboard.dart';
import '../../common/widgets/diagonal_stripes.dart';
import '../../common/widgets/outlined_shape.dart';

/// 桌面指针输入平台判定（A-M3-04）：右键菜单与悬停播放仅桌面生效。
bool isDesktopInputPlatform() {
  if (kIsWeb) {
    return false;
  }
  return switch (defaultTargetPlatform) {
    TargetPlatform.windows ||
    TargetPlatform.linux ||
    TargetPlatform.macOS => true,
    _ => false,
  };
}

/// 动图原图解码上限：瓦片显示尺寸 × DPR，封顶 1024 px（§2.7 / D-OS-10）。
int gridDecodeCap(BuildContext context, double tileExtent) {
  final dpr = MediaQuery.devicePixelRatioOf(context);
  return (tileExtent * dpr).round().clamp(64, 1024);
}

/// 网格可见集几何重算器（Issue #43 / D-OS-15 公共件）。
///
/// 供本地 `MemeGrid` 与在线搜索结果网格 `SearchResultGrid` 共用：
/// 维护视口 key 与瓦片根 key 映射，将重算合并到下一帧执行，避免单帧内多次重排。
class GridVisibilityController {
  GridVisibilityController({required this.debugLabelPrefix});

  final String debugLabelPrefix;

  /// 滚动视口 key。
  final GlobalKey viewportKey = GlobalKey();

  /// 瓦片 id → 外层定位 key。
  final Map<int, GlobalKey> tileKeys = <int, GlobalKey>{};

  bool _resyncScheduled = false;
  bool _resyncRunning = false;
  bool _resyncQueuedWhileRunning = false;

  /// 为 [id] 获取或创建定位 key；瓦片移除时由 [pruneAndCollectVisibleIds] 回收。
  GlobalKey keyFor(int id) {
    return tileKeys.putIfAbsent(
      id,
      () => GlobalKey(debugLabel: '${debugLabelPrefix}_tile_box_$id'),
    );
  }

  /// 合并到下一帧执行可见集重算。
  void scheduleResync({
    required bool Function() isMounted,
    required VoidCallback onResync,
  }) {
    if (!isMounted()) {
      return;
    }
    if (_resyncRunning) {
      _resyncQueuedWhileRunning = true;
      return;
    }
    if (_resyncScheduled) {
      return;
    }
    _resyncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _resyncScheduled = false;
      if (isMounted()) {
        runResync(isMounted: isMounted, onResync: onResync);
      }
    });
  }

  /// 执行重算并在期间新请求入队时再补跑一次。
  void runResync({
    required bool Function() isMounted,
    required VoidCallback onResync,
  }) {
    _resyncRunning = true;
    try {
      onResync();
    } finally {
      _resyncRunning = false;
      if (_resyncQueuedWhileRunning) {
        _resyncQueuedWhileRunning = false;
        scheduleResync(isMounted: isMounted, onResync: onResync);
      }
    }
  }

  /// 返回视口内可见瓦片 id 列表（顺序与 [candidateIds] 一致）；视口尚未布局时
  /// 返回 null（调用方保留现有状态），并清理不在 [aliveIds] 中的 key。
  List<int>? pruneAndCollectVisibleIds({
    required List<int> candidateIds,
    required Set<int> aliveIds,
  }) {
    final viewportBox = boxOf(viewportKey);
    if (viewportBox == null || !viewportBox.attached) {
      return null;
    }
    final viewport = viewportBox.localToGlobal(Offset.zero) & viewportBox.size;
    final visibleIds = <int>[];
    for (final id in candidateIds) {
      final key = tileKeys[id];
      if (key == null) {
        continue;
      }
      final tileBox = boxOf(key);
      if (tileBox == null || !tileBox.attached || !tileBox.hasSize) {
        continue;
      }
      final tile = tileBox.localToGlobal(Offset.zero) & tileBox.size;
      if (tile.width <= 0 || tile.height <= 0) {
        continue;
      }
      final overlap = tile.intersect(viewport);
      if (overlap.width > 0 && overlap.height > 0) {
        visibleIds.add(id);
      }
    }
    tileKeys.removeWhere((id, _) => !aliveIds.contains(id));
    return visibleIds;
  }

  static RenderBox? boxOf(GlobalKey key) {
    final context = key.currentContext;
    if (context == null) {
      return null;
    }
    final renderObject = context.findRenderObject();
    return renderObject is RenderBox ? renderObject : null;
  }
}

/// 瓦片公共图片框（斜线纹底 + 居中棋盘格 + 图片层 + 描边 + 可选角标与叠加层，D-OS-15）。
class GridTileFrame extends StatelessWidget {
  const GridTileFrame({
    super.key,
    required this.outlineColor,
    required this.child,
    this.selected = false,
    this.width,
    this.height,
    this.showAnimatedBadge = false,
    this.animatedBadgeSemanticsLabel,
    this.overlays = const <Widget>[],
  });

  static const double tileRadius = 12;

  final Color outlineColor;
  final bool selected;

  /// 原图宽高（供棋盘格定位到 `BoxFit.contain` 实际显示矩形；非法则铺满整格）。
  final double? width;
  final double? height;

  /// 主体图片图层。
  final Widget child;

  final bool showAnimatedBadge;
  final String? animatedBadgeSemanticsLabel;

  /// 叠加在图片框之上的交互控件 / 状态遮罩。
  final List<Widget> overlays;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(tileRadius),
      child: OutlinedShape(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(tileRadius),
        ),
        color: selected ? scheme.primary : outlineColor,
        width: selected ? 2 : 1,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const DiagonalStripes(),
            GridContainCheckerboard(width: width, height: height),
            child,
            if (showAnimatedBadge)
              Positioned(
                top: 6,
                right: 6,
                child: GridAnimatedBadge(
                  semanticsLabel: animatedBadgeSemanticsLabel,
                ),
              ),
            ...overlays,
          ],
        ),
      ),
    );
  }
}

/// 棋盘格层：限定在图片 `BoxFit.contain` 显示矩形内（D-UX31 / D-OS-15）。
class GridContainCheckerboard extends StatelessWidget {
  const GridContainCheckerboard({super.key, this.width, this.height});

  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final side = constraints.biggest.shortestSide;
        final rect = _containRect(side);
        return Align(
          alignment: Alignment.center,
          child: SizedBox(
            width: rect.width,
            height: rect.height,
            child: const Checkerboard(),
          ),
        );
      },
    );
  }

  Size _containRect(double side) {
    final w = width;
    final h = height;
    if (w == null || h == null || w <= 0 || h <= 0) {
      return Size(side, side);
    }
    final aspect = w / h;
    if (aspect > 1) {
      return Size(side, side / aspect);
    }
    return Size(side * aspect, side);
  }
}

/// 右上角动图 `GIF` 胶囊角标（§2.10 / D-UX16 / D-OS-15）。
class GridAnimatedBadge extends StatelessWidget {
  const GridAnimatedBadge({super.key, this.semanticsLabel});

  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    Widget badge = Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0x8C000000),
        borderRadius: BorderRadius.circular(6),
      ),
      child: const Text(
        'GIF',
        style: TextStyle(
          fontSize: 10,
          height: 1.3,
          fontWeight: FontWeight.w700,
          color: Color(0xFFFFFFFF),
          letterSpacing: 0.5,
        ),
      ),
    );
    if (semanticsLabel != null) {
      badge = Semantics(
        label: semanticsLabel,
        child: ExcludeSemantics(child: badge),
      );
    }
    return badge;
  }
}

/// 瓦片图片加载占位块（D-OS-15 公共件）。
class GridTilePlaceholder extends StatelessWidget {
  const GridTilePlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
    );
  }
}
