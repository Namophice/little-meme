import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 动图播放槽（T-M3-08）：按网格顺序维护当前视口内可见的动图 id，
/// 前 [MemePlaybackController.maxConcurrent] 个为播放槽，滚出视口即递补。
///
/// 可见集由网格按几何位置整体重算后通过 [MemePlaybackController.setVisible]
/// 一次性写入，不再依赖逐瓦片的可见性事件（Issue #43：事件驱动时生命周期清空
/// 后无法自愈、重建的瓦片可能永不再上报）。
final memePlaybackControllerProvider =
    NotifierProvider<MemePlaybackController, Set<int>>(
        MemePlaybackController.new,
    );

/// 可见集重算世代号：递增即要求网格重新按几何位置计算可见集。
///
/// 应用回到前台、导航切回表情库时递增（§2.7）；网格监听后合并到下一帧重算。
final memePlaybackResyncProvider = NotifierProvider<
    MemePlaybackResyncController, int>(MemePlaybackResyncController.new);

class MemePlaybackResyncController extends Notifier<int> {
  @override
  int build() => 0;

  /// 请求网格重算可见集。
  void bump() => state = state + 1;
}

class MemePlaybackController extends Notifier<Set<int>> {
  /// 同屏播放并发上限（A-M3-04）。
  static const int maxConcurrent = 8;

  /// [id] 在可见集 [visible] 顺序中的槽位；不在集内返回 -1。
  ///
  /// 集合保持插入顺序（`LinkedHashSet`），即网格顺序自上而下、自左而右，
  /// 前 N 个即播放槽。
  static int slotOf(Set<int> visible, int id) {
    var slot = 0;
    for (final visibleId in visible) {
      if (visibleId == id) {
        return slot;
      }
      slot++;
    }
    return -1;
  }

  @override
  Set<int> build() => const <int>{};

  /// [id] 是否占据播放槽。
  bool isPlaying(int id) {
    final slot = slotOf(state, id);
    return slot >= 0 && slot < maxConcurrent;
  }

  /// 整体写入可见集：按 [orderedIds] 的顺序重建集合。
  ///
  /// 与当前状态完全一致时不改状态，避免无谓重建。顺序即槽位顺序，由调用方
  /// （网格几何重算）保证为网格顺序。
  void setVisible(Iterable<int> orderedIds) {
    final next = <int>{...orderedIds};
    if (_sameOrder(state, next)) {
      return;
    }
    state = Set<int>.unmodifiable(next);
  }

  /// 页面 / 应用失活时清空全部播放槽（§2.7）。
  void clear() {
    if (state.isEmpty) {
      return;
    }
    state = const <int>{};
  }

  static bool _sameOrder(Set<int> current, Set<int> next) {
    if (current.length != next.length) {
      return false;
    }
    final currentIds = current.iterator;
    final nextIds = next.iterator;
    while (currentIds.moveNext() && nextIds.moveNext()) {
      if (currentIds.current != nextIds.current) {
        return false;
      }
    }
    return true;
  }
}
