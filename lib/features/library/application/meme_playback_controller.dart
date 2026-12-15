import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 动图播放槽（T-M3-08）：按进入视口的顺序维护可见动图 id，
/// 前 [MemePlaybackController.maxConcurrent] 个为播放槽，滑出即释放递补。
final memePlaybackControllerProvider =
    NotifierProvider<MemePlaybackController, Set<int>>(
        MemePlaybackController.new,
    );

class MemePlaybackController extends Notifier<Set<int>> {
    /// 同屏播放并发上限（A-M3-04）。
    static const int maxConcurrent = 8;

    /// [id] 在可见集 [visible] 顺序中的槽位；不在集内返回 -1。
    ///
    /// 插入顺序 = 进入顺序（`LinkedHashSet`），前 N 个即播放槽。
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

    /// 瓦片进入视口。
    void markVisible(int id) {
        if (state.contains(id)) {
            return;
        }
        state = {...state, id};
    }

    /// 瓦片离开视口 / 不可见：释放槽位，后面递补播放。
    void markInvisible(int id) {
        if (!state.contains(id)) {
            return;
        }
        state = {...state}..remove(id);
    }

    /// 页面 / 应用失活时清空全部播放槽（§2.7）。
    void clear() {
        if (state.isEmpty) {
            return;
        }
        state = const <int>{};
    }
}
