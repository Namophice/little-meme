import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/app_database.dart' show Meme;
import '../../../core/db/database_providers.dart';
import '../../../core/db/meme_filter.dart';
import '../../library/application/library_filter_controller.dart';

/// 面板网格数据：已加载条目、是否还有更多、产生该数据的筛选。
@immutable
class PanelGridData {
  const PanelGridData({
    required this.memes,
    required this.hasMore,
    required this.filter,
  });

  final List<Meme> memes;
  final bool hasMore;

  /// 产生该数据的筛选；与当前筛选不等即视为过期（不触发加载更多）。
  final MemeFilter filter;
}

/// 面板分页：`limit` 递增重查（与库页 `libraryGridLimitProvider` 独立，
/// A-M4-04）；共享筛选变化时重建回第一页。
final panelGridLimitProvider = NotifierProvider<PanelGridLimitController, int>(
  PanelGridLimitController.new,
);

class PanelGridLimitController extends Notifier<int> {
  /// 每页条数（与库页首屏口径一致）。
  static const int pageSize = 120;

  @override
  int build() {
    ref.watch(
      libraryFilterControllerProvider.select((state) => state.toMemeFilter()),
    );
    return pageSize;
  }

  /// 滚动接近底部时追加下一页。
  void loadMore() => state = state + pageSize;
}

/// 快捷面板网格（FR-M4-04）：收藏优先展示排序，筛选与库页共享。
final panelGridProvider = StreamProvider<PanelGridData>((ref) {
  final filter = ref.watch(
    libraryFilterControllerProvider.select((state) => state.toMemeFilter()),
  );
  final limit = ref.watch(panelGridLimitProvider);
  return ref
      .watch(memeDaoProvider)
      .watchFavoritesFirstPage(filter, limit: limit)
      .map(
        (memes) => PanelGridData(
          memes: memes,
          hasMore: memes.length >= limit,
          filter: filter,
        ),
      );
});
