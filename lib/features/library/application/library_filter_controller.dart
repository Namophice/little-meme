import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/meme_filter.dart';
import '../../../core/db/sort.dart';
import '../../settings/application/settings_controller.dart';
import '../../settings/domain/app_settings.dart';

@immutable
class LibraryFilterState {
    const LibraryFilterState({
        this.onlyFavorites = false,
        this.sort = MemeSort.newest,
        this.randomSeed = 0,
    });

    final bool onlyFavorites;
    final MemeSort sort;

    /// 随机排序的稳定种子（A-M3-10）：筛选 / 排序变化时重抽，不持久化。
    final int randomSeed;

    bool get isAllSelected => !onlyFavorites;

    bool get hasActiveFilters => !isAllSelected;

    /// 映射到数据层筛选契约（§2.15）；标签与本地搜索已移除，走数据层默认值。
    MemeFilter toMemeFilter() {
        return MemeFilter(
            onlyFavorites: onlyFavorites,
            sort: sort,
            randomSeed: randomSeed,
        );
    }

    LibraryFilterState copyWith({
        bool? onlyFavorites,
        MemeSort? sort,
        int? randomSeed,
    }) {
        return LibraryFilterState(
            onlyFavorites: onlyFavorites ?? this.onlyFavorites,
            sort: sort ?? this.sort,
            randomSeed: randomSeed ?? this.randomSeed,
        );
    }

    @override
    bool operator ==(Object other) {
        return other is LibraryFilterState &&
            other.onlyFavorites == onlyFavorites &&
            other.sort == sort &&
            other.randomSeed == randomSeed;
    }

    @override
    int get hashCode => Object.hash(
        onlyFavorites,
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
    LibraryFilterState build() {
        // 直接观察只依赖 SharedPreferences 的 repository，避免把筛选偏好放入
        // AppSettings 后因其他设置变更重建控制器、重置排序与随机种子（D-TS-04）。
        final repository = ref.watch(settingsRepositoryProvider);
        final preference = repository.readLibraryFilter();
        return LibraryFilterState(
            onlyFavorites: preference == LibraryFilterPreference.favorites,
            sort: ref.watch(
                settingsControllerProvider.select(
                    (settings) => settings.defaultSort,
                ),
            ),
            randomSeed: _nextRandomSeed(),
        );
    }

    /// 筛选 / 排序变化时重抽随机种子（A-M3-10）。
    int _nextRandomSeed() => Random().nextInt(0x7FFFFFFF);

    void selectAll() {
        state = state.copyWith(
            onlyFavorites: false,
            randomSeed: _nextRandomSeed(),
        );
        unawaited(
            ref
                .read(settingsRepositoryProvider)
                .saveLibraryFilter(LibraryFilterPreference.all),
        );
    }

    void selectFavorites() {
        state = state.copyWith(
            onlyFavorites: true,
            randomSeed: _nextRandomSeed(),
        );
        unawaited(
            ref
                .read(settingsRepositoryProvider)
                .saveLibraryFilter(LibraryFilterPreference.favorites),
        );
    }

    void setSort(MemeSort sort) {
        state = state.copyWith(sort: sort, randomSeed: _nextRandomSeed());
    }

    void clearFilters() {
        state = state.copyWith(
            onlyFavorites: false,
            randomSeed: _nextRandomSeed(),
        );
        unawaited(
            ref
                .read(settingsRepositoryProvider)
                .saveLibraryFilter(LibraryFilterPreference.all),
        );
    }
}
