import 'package:drift/drift.dart';

import '../app_database.dart';
import '../sort.dart';
import '../tables.dart';

part 'meme_dao.g.dart';

@DriftAccessor(tables: [Memes])
class MemeDao extends DatabaseAccessor<AppDatabase> with _$MemeDaoMixin {
  MemeDao(super.db);

  Stream<int> watchCount() {
    final count = memes.id.count();
    final query = selectOnly(memes)..addColumns([count]);
    return query.map((row) => row.read(count) ?? 0).watchSingle();
  }

  /// 分页读取表情；筛选查询在 M3 补全。
  Future<List<Meme>> page({
    int limit = 60,
    int offset = 0,
    MemeSort sort = MemeSort.newest,
  }) {
    final ordering = switch (sort) {
      MemeSort.newest => OrderingTerm.desc(memes.importedAt),
      MemeSort.oldest => OrderingTerm.asc(memes.importedAt),
      MemeSort.random => OrderingTerm.random(),
    };

    return (select(memes)
          ..orderBy([(_) => ordering])
          ..limit(limit, offset: offset))
        .get();
  }

  Future<Meme?> findByHash(String hash) {
    return (select(
      memes,
    )..where((table) => table.contentHash.equals(hash))).getSingleOrNull();
  }

  Future<int> insertMeme(MemesCompanion meme) => into(memes).insert(meme);

  Future<int> deleteByIds(Iterable<int> ids) {
    final idList = ids.toList(growable: false);
    if (idList.isEmpty) {
      return Future.value(0);
    }
    return (delete(memes)..where((table) => table.id.isIn(idList))).go();
  }
}
