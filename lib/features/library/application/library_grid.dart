import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/app_database.dart' show Meme;
import '../../../core/db/database_providers.dart';
import '../../../core/db/meme_filter.dart';
import '../application/library_filter_controller.dart';

/// 网格流数据：已加载分页、是否还有更多、产生该数据的筛选（供旧数据过期判断）。
@immutable
class LibraryGridData {
  const LibraryGridData({
    required this.memes,
    required this.hasMore,
    required this.filter,
  });

  final List<Meme> memes;
  final bool hasMore;

  /// 产生该数据的筛选；与当前筛选不等即视为过期（加载中，不闪现旧结果）。
  final MemeFilter filter;
}

/// 网格分页查询（D-P05 drift 流 + D-M3-08 筛选分页）：`limit` 递增重查同
/// 一流；删除 / 收藏 / 标签变更随 `readsFrom` 自动刷新，不合并多页 OFFSET 流。
final libraryGridProvider = StreamProvider<LibraryGridData>((ref) {
  final filter = ref.watch(
    libraryFilterControllerProvider.select((state) => state.toMemeFilter()),
  );
  final limit = ref.watch(libraryGridLimitProvider);
  return ref.watch(memeDaoProvider).watchFilteredPage(filter, limit: limit).map(
    (memes) => LibraryGridData(
      memes: memes,
      hasMore: memes.length >= limit,
      filter: filter,
    ),
  );
});

/// 已加载条数；筛选 / 搜索 / 排序变化时重建回第一页（D-M3-08）。
final libraryGridLimitProvider = NotifierProvider<
  LibraryGridLimitController,
  int
>(LibraryGridLimitController.new);

class LibraryGridLimitController extends Notifier<int> {
  /// 每页条数（D-P07 首屏口径）。
  static const int pageSize = 120;

  @override
  int build() {
    // 筛选变化触发重建，回到第一页并由页面回到网格顶部。
    ref.watch(
      libraryFilterControllerProvider.select((state) => state.toMemeFilter()),
    );
    return pageSize;
  }

  /// 滚动接近底部时追加下一页。
  void loadMore() => state = state + pageSize;
}

/// 当前筛选下的结果总数（右下角计数与空态）；侧栏「全部」总量仍用
/// `memeCountProvider`。
final libraryResultCountProvider = StreamProvider<int>((ref) {
  final filter = ref.watch(
    libraryFilterControllerProvider.select((state) => state.toMemeFilter()),
  );
  return ref.watch(memeDaoProvider).watchFilteredCount(filter);
});
