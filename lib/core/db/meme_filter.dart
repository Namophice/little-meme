import 'package:flutter/foundation.dart';

import 'sort.dart';

/// 网格筛选条件值对象（`docs/design/library-organize.md` §2.15）。
///
/// core 层不依赖 features；`LibraryFilterState` → `MemeFilter` 的映射放在
/// features 层。值相等用于判断网格数据是否过期，`Set<int>` 按无序集合比较。
@immutable
class MemeFilter {
    const MemeFilter({
        this.tagIds = const <int>{},
        this.onlyFavorites = false,
        this.onlyUntagged = false,
        this.query = '',
        this.sort = MemeSort.newest,
        this.randomSeed = 0,
    });

    /// 选中标签 id；空 = 未选标签，命中任一即并集展示。
    final Set<int> tagIds;

    /// 仅收藏（`favorited_at IS NOT NULL`）。
    final bool onlyFavorites;

    /// 未打标签（不存在任何标签关联）。
    final bool onlyUntagged;

    /// 按标签名模糊搜索的关键词；以 [trimmedQuery] 为准。
    final String query;

    final MemeSort sort;

    /// 随机排序的稳定种子；仅 `sort == MemeSort.random` 时参与排序表达式。
    final int randomSeed;

    /// 去首尾空白后的搜索词；空串 = 未搜索（A-M3-09）。
    String get trimmedQuery => query.trim();

    /// 是否存在任一筛选 / 搜索条件（排序不含在内）。
    bool get isFiltered =>
        tagIds.isNotEmpty ||
        onlyFavorites ||
        onlyUntagged ||
        trimmedQuery.isNotEmpty;

    /// 与 [other] 是否同一结果集口径：忽略只影响顺序的 [randomSeed]。
    ///
    /// 用于判断网格旧数据是否可继续展示——种子变化只重排，不代表结果过期。
    bool isSameQueryAs(MemeFilter other) {
        return setEquals(other.tagIds, tagIds) &&
            other.onlyFavorites == onlyFavorites &&
            other.onlyUntagged == onlyUntagged &&
            other.query == query &&
            other.sort == sort;
    }

    @override
    bool operator ==(Object other) {
        return other is MemeFilter &&
            setEquals(other.tagIds, tagIds) &&
            other.onlyFavorites == onlyFavorites &&
            other.onlyUntagged == onlyUntagged &&
            other.query == query &&
            other.sort == sort &&
            other.randomSeed == randomSeed;
    }

    @override
    int get hashCode => Object.hash(
        Object.hashAllUnordered(tagIds),
        onlyFavorites,
        onlyUntagged,
        query,
        sort,
        randomSeed,
    );

    @override
    String toString() {
        return 'MemeFilter(tagIds: $tagIds, onlyFavorites: $onlyFavorites, '
            'onlyUntagged: $onlyUntagged, query: $query, sort: $sort, '
            'randomSeed: $randomSeed)';
    }
}
