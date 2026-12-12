import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
    });

    final Set<int> selectedTagIds;
    final bool onlyFavorites;
    final bool onlyUntagged;
    final String query;
    final MemeSort sort;

    bool get isAllSelected =>
        !onlyFavorites && !onlyUntagged && selectedTagIds.isEmpty;

    bool get hasActiveFilters => !isAllSelected || query.trim().isNotEmpty;

    LibraryFilterState copyWith({
        Set<int>? selectedTagIds,
        bool? onlyFavorites,
        bool? onlyUntagged,
        String? query,
        MemeSort? sort,
    }) {
        return LibraryFilterState(
            selectedTagIds: selectedTagIds ?? this.selectedTagIds,
            onlyFavorites: onlyFavorites ?? this.onlyFavorites,
            onlyUntagged: onlyUntagged ?? this.onlyUntagged,
            query: query ?? this.query,
            sort: sort ?? this.sort,
        );
    }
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
    );

    void selectAll() {
        state = state.copyWith(
            selectedTagIds: const <int>{},
            onlyFavorites: false,
            onlyUntagged: false,
        );
    }

    void selectFavorites() {
        state = state.copyWith(
            selectedTagIds: const <int>{},
            onlyFavorites: true,
            onlyUntagged: false,
        );
    }

    void selectUntagged() {
        state = state.copyWith(
            selectedTagIds: const <int>{},
            onlyFavorites: false,
            onlyUntagged: true,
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
        );
    }

    void setQuery(String query) {
        state = state.copyWith(query: query);
    }

    void setSort(MemeSort sort) {
        state = state.copyWith(sort: sort);
    }

    void clearFilters() {
        state = state.copyWith(
            selectedTagIds: const <int>{},
            onlyFavorites: false,
            onlyUntagged: false,
            query: '',
        );
    }
}
