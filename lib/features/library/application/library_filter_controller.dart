import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/meme_filter.dart';
import '../../../core/db/sort.dart';
import '../../settings/application/settings_controller.dart';

@immutable
class LibraryFilterState {
    const LibraryFilterState({
        this.selectedTagIds = const <int>{},
        this.onlyFavorites = false,
        this.onlyUntagged = false,
        this.query = '',
        this.sort = MemeSort.newest,
        this.randomSeed = 0,
    });

    final Set<int> selectedTagIds;
    final bool onlyFavorites;
    final bool onlyUntagged;
    final String query;
    final MemeSort sort;

    /// 随机排序的稳定种子（A-M3-10）：筛选 / 搜索 / 排序变化时重抽，不持久化。
    final int randomSeed;

    bool get isAllSelected =>
        !onlyFavorites && !onlyUntagged && selectedTagIds.isEmpty;

    bool get hasActiveFilters => !isAllSelected || query.trim().isNotEmpty;

    /// 映射到数据层筛选契约（§2.15）。
    MemeFilter toMemeFilter() {
        return MemeFilter(
            tagIds: selectedTagIds,
            onlyFavorites: onlyFavorites,
            onlyUntagged: onlyUntagged,
            query: query,
            sort: sort,
            randomSeed: randomSeed,
        );
    }

    LibraryFilterState copyWith({
        Set<int>? selectedTagIds,
        bool? onlyFavorites,
        bool? onlyUntagged,
        String? query,
        MemeSort? sort,
        int? randomSeed,
    }) {
        return LibraryFilterState(
            selectedTagIds: selectedTagIds ?? this.selectedTagIds,
            onlyFavorites: onlyFavorites ?? this.onlyFavorites,
            onlyUntagged: onlyUntagged ?? this.onlyUntagged,
            query: query ?? this.query,
            sort: sort ?? this.sort,
            randomSeed: randomSeed ?? this.randomSeed,
        );
    }

    @override
    bool operator ==(Object other) {
        return other is LibraryFilterState &&
            setEquals(other.selectedTagIds, selectedTagIds) &&
            other.onlyFavorites == onlyFavorites &&
            other.onlyUntagged == onlyUntagged &&
            other.query == query &&
            other.sort == sort &&
            other.randomSeed == randomSeed;
    }

    @override
    int get hashCode => Object.hash(
        Object.hashAllUnordered(selectedTagIds),
        onlyFavorites,
        onlyUntagged,
        query,
        sort,
        randomSeed,
    );
}

final libraryFilterControllerProvider =
    NotifierProvider<LibraryFilterController, LibraryFilterState>(
        LibraryFilterController.new,
    );

/// 外壳与表情库共享筛选状态，导航和断点切换不会重建或清空它。
class LibraryFilterController extends Notifier<LibraryFilterState> {
    @override
    LibraryFilterState build() => LibraryFilterState(
        sort: ref.watch(
            settingsControllerProvider.select((settings) => settings.defaultSort),
        ),
        randomSeed: _nextRandomSeed(),
    );

    /// 筛选 / 搜索 / 排序变化时重抽随机种子（A-M3-10）。
    int _nextRandomSeed() => Random().nextInt(0x7FFFFFFF);

    void selectAll() {
        state = state.copyWith(
            selectedTagIds: const <int>{},
            onlyFavorites: false,
            onlyUntagged: false,
            randomSeed: _nextRandomSeed(),
        );
    }

    void selectFavorites() {
        state = state.copyWith(
            selectedTagIds: const <int>{},
            onlyFavorites: true,
            onlyUntagged: false,
            randomSeed: _nextRandomSeed(),
        );
    }

    void selectUntagged() {
        state = state.copyWith(
            selectedTagIds: const <int>{},
            onlyFavorites: false,
            onlyUntagged: true,
            randomSeed: _nextRandomSeed(),
        );
    }

    void toggleTag(int tagId) {
        final selectedTagIds = Set<int>.of(state.selectedTagIds);
        if (!selectedTagIds.add(tagId)) {
            selectedTagIds.remove(tagId);
        }
        state = state.copyWith(
            selectedTagIds: selectedTagIds,
            onlyFavorites: false,
            onlyUntagged: false,
            randomSeed: _nextRandomSeed(),
        );
    }

    void setQuery(String query) {
        state = state.copyWith(query: query, randomSeed: _nextRandomSeed());
    }

    void setSort(MemeSort sort) {
        state = state.copyWith(sort: sort, randomSeed: _nextRandomSeed());
    }

    void clearFilters() {
        state = state.copyWith(
            selectedTagIds: const <int>{},
            onlyFavorites: false,
            onlyUntagged: false,
            query: '',
            randomSeed: _nextRandomSeed(),
        );
    }

    /// 标签删除后从筛选选中集移除（A-M3-07）。
    void removeTag(int tagId) {
        if (!state.selectedTagIds.contains(tagId)) {
            return;
        }
        final selectedTagIds = Set<int>.of(state.selectedTagIds)..remove(tagId);
        state = state.copyWith(
            selectedTagIds: selectedTagIds,
            randomSeed: _nextRandomSeed(),
        );
    }

    /// 标签合并后把源标签替换为目标标签（已在选中集则去重，A-M3-07）。
    void replaceTag(int sourceId, int targetId) {
        if (!state.selectedTagIds.contains(sourceId)) {
            return;
        }
        final selectedTagIds = Set<int>.of(state.selectedTagIds)
          ..remove(sourceId)
          ..add(targetId);
        state = state.copyWith(
            selectedTagIds: selectedTagIds,
            randomSeed: _nextRandomSeed(),
        );
    }

    /// 空标签清理后丢弃已不存在的标签 id；无悬空 id 时不改状态（避免重置分页）。
    void retainTags(Set<int> existingIds) {
        final selectedTagIds = state.selectedTagIds
            .where(existingIds.contains)
            .toSet();
        if (selectedTagIds.length == state.selectedTagIds.length) {
            return;
        }
        state = state.copyWith(
            selectedTagIds: selectedTagIds,
            randomSeed: _nextRandomSeed(),
        );
    }
}
