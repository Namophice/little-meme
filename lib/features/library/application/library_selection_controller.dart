import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 多选状态（T-M3-04）：选中集 + 范围选择锚点；选空自动退出多选。
@immutable
class LibrarySelectionState {
    const LibrarySelectionState({
        this.selectedIds = const <int>{},
        this.anchorId,
    });

    final Set<int> selectedIds;

    /// `Shift` + 单击范围选择的锚点瓦片；无锚点时范围选择退化为单选。
    final int? anchorId;

    bool get isActive => selectedIds.isNotEmpty;

    int get count => selectedIds.length;

    @override
    bool operator ==(Object other) {
        return other is LibrarySelectionState &&
            setEquals(other.selectedIds, selectedIds) &&
            other.anchorId == anchorId;
    }

    @override
    int get hashCode =>
        Object.hash(Object.hashAllUnordered(selectedIds), anchorId);
}

final librarySelectionControllerProvider = NotifierProvider<
    LibrarySelectionController,
    LibrarySelectionState
>(LibrarySelectionController.new);

class LibrarySelectionController extends Notifier<LibrarySelectionState> {
    @override
    LibrarySelectionState build() => const LibrarySelectionState();

    /// 勾选框 / `Ctrl` + 单击 / 多选内单击：切换选中态并移动锚点。
    void toggle(int id) {
        final selectedIds = Set<int>.of(state.selectedIds);
        if (!selectedIds.add(id)) {
            selectedIds.remove(id);
        }
        state = LibrarySelectionState(
            selectedIds: selectedIds,
            // 选空自动退出多选（锚点一并释放）。
            anchorId: selectedIds.isEmpty ? null : id,
        );
    }

    /// 长按进入多选并选中该瓦片；已激活时并入现有选中集，避免长按丢选。
    void select(int id) {
        if (!state.isActive) {
            state = LibrarySelectionState(selectedIds: {id}, anchorId: id);
            return;
        }
        final selectedIds = Set<int>.of(state.selectedIds)..add(id);
        state = LibrarySelectionState(selectedIds: selectedIds, anchorId: id);
    }

    /// `Shift` + 单击：从锚点连选到 [targetId]（仅 [loadedIds] 已加载列表内）。
    void selectRange(int targetId, List<int> loadedIds) {
        final anchorId = state.anchorId;
        final anchorIndex = anchorId == null ? -1 : loadedIds.indexOf(anchorId);
        final targetIndex = loadedIds.indexOf(targetId);
        if (anchorIndex < 0 || targetIndex < 0) {
            // 锚点失效（如已不在已加载列表）：退化为单选（§2.3）。
            state = LibrarySelectionState(
                selectedIds: {targetId},
                anchorId: targetId,
            );
            return;
        }
        final start = anchorIndex < targetIndex ? anchorIndex : targetIndex;
        final end = anchorIndex < targetIndex ? targetIndex : anchorIndex;
        final selectedIds = Set<int>.of(state.selectedIds)
          ..addAll(loadedIds.sublist(start, end + 1));
        state = LibrarySelectionState(
            selectedIds: selectedIds,
            anchorId: anchorId,
        );
    }

    /// `Ctrl` + A：全选当前已加载的表情（A-M3-01，不自动加载剩余分页）。
    void selectAll(List<int> loadedIds) {
        if (loadedIds.isEmpty) {
            clear();
            return;
        }
        state = LibrarySelectionState(
            selectedIds: Set<int>.of(loadedIds),
            anchorId: loadedIds.first,
        );
    }

    /// 删除 / 「仅收藏」取消收藏后移出不再符合项。
    void removeIds(Iterable<int> ids) {
        final toRemove = ids.toSet();
        if (toRemove.isEmpty) {
            return;
        }
        final selectedIds = state.selectedIds.difference(toRemove);
        final anchorId =
            toRemove.contains(state.anchorId) ? null : state.anchorId;
        state = LibrarySelectionState(
            selectedIds: selectedIds,
            anchorId: selectedIds.isEmpty ? null : anchorId,
        );
    }

    /// 退出多选并清空选中集。
    void clear() => state = const LibrarySelectionState();
}
