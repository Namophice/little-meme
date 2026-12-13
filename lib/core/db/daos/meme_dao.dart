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

  /// 监听首页网格查询；drift 流会在入库后自动刷新（D-P05）。
  Stream<List<Meme>> watchPage({
    int limit = 120,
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
        .watch();
  }

  /// 读取缩略图缺失的记录（启动补跑，T-IM-08）。
  Future<List<Meme>> pendingThumbs({int limit = 50}) {
    return (select(memes)..where((table) => table.thumbName.isNull())
        ..limit(limit))
        .get();
  }

  /// 更新缩略图相对路径；NULL 表示生成失败（保留空缺）。
  Future<int> setThumbName(int id, String? thumbName) {
    return (update(memes)..where((table) => table.id.equals(id))).write(
      MemesCompanion(thumbName: Value(thumbName)),
    );
  }

  Future<List<Meme>> all() => select(memes).get();

  Future<int> insertMeme(MemesCompanion meme) => into(memes).insert(meme);

  Future<int> deleteByIds(Iterable<int> ids) {
    final idList = ids.toList(growable: false);
    if (idList.isEmpty) {
      return Future.value(0);
    }
    return (delete(memes)..where((table) => table.id.isIn(idList))).go();
  }
}
