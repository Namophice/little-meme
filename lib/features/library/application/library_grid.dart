import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/app_database.dart' show Meme;
import '../../../core/db/database_providers.dart';
import '../application/library_filter_controller.dart';

/// 首屏网格查询（D-P05：用 drift 流替代 LibraryRevision；D-P07：只读、
/// 首屏 120 条、不接筛选——筛选接线在 M3）。
final libraryGridProvider = StreamProvider<List<Meme>>((ref) {
  final sort = ref.watch(
    libraryFilterControllerProvider.select((state) => state.sort),
  );
  return ref.watch(memeDaoProvider).watchPage(limit: 120, sort: sort);
});
