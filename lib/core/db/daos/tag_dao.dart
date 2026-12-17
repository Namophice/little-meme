import 'package:drift/drift.dart';

import '../app_database.dart';
import '../tables.dart';

part 'tag_dao.g.dart';

/// 标签及其关联表情数量。
class TagWithCount {
  const TagWithCount({required this.tag, required this.count});

  final Tag tag;
  final int count;
}

@DriftAccessor(tables: [Tags, MemeTags])
class TagDao extends DatabaseAccessor<AppDatabase> with _$TagDaoMixin {
  TagDao(super.db);

  Stream<List<TagWithCount>> watchAllWithCounts() {
    final count = memeTags.memeId.count();
    final query = selectOnly(tags)
      ..addColumns([tags.id, tags.name, tags.color, tags.createdAt, count])
      ..join([leftOuterJoin(memeTags, memeTags.tagId.equalsExp(tags.id))])
      ..groupBy([tags.id])
      ..orderBy([OrderingTerm.desc(count), OrderingTerm.asc(tags.name)]);

    return query.watch().map(
      (rows) => rows
          .map(
            (row) => TagWithCount(
              tag: Tag(
                id: row.read(tags.id)!,
                name: row.read(tags.name)!,
                color: row.read(tags.color),
                createdAt: row.read(tags.createdAt)!,
              ),
              count: row.read(count) ?? 0,
            ),
          )
          .toList(growable: false),
    );
  }

  Future<int> createTag({required String name, int? color}) {
    return into(tags).insert(
      TagsCompanion.insert(
        name: name,
        color: Value(color),
        createdAt: DateTime.now().toUtc().millisecondsSinceEpoch,
      ),
    );
  }

  /// 全部标签现有颜色（ARGB，不含 NULL），供随机色生成避让。
  Future<List<int>> allColors() async {
    final rows = await (select(tags)..where((table) => table.color.isNotNull()))
        .get();
    return [for (final row in rows) row.color!];
  }

  Future<void> attachToMemes({
    required Iterable<int> memeIds,
    required int tagId,
  }) async {
    final rows = memeIds
        .map((memeId) => MemeTagsCompanion.insert(memeId: memeId, tagId: tagId))
        .toList(growable: false);
    if (rows.isEmpty) {
      return;
    }
    await batch(
      (batch) =>
          batch.insertAll(memeTags, rows, mode: InsertMode.insertOrIgnore),
    );
  }

  Future<void> detachFromMemes({
    required Iterable<int> memeIds,
    required int tagId,
  }) async {
    final idList = memeIds.toList(growable: false);
    if (idList.isEmpty) {
      return;
    }
    await (delete(memeTags)..where(
          (table) => table.tagId.equals(tagId) & table.memeId.isIn(idList),
        ))
        .go();
  }

  Future<int> deleteTag(int id) {
    return (delete(tags)..where((table) => table.id.equals(id))).go();
  }

  /// 标签最后一个关联被移除后自动删除。
  Future<int> purgeEmptyTags() {
    return customUpdate(
      'DELETE FROM tags WHERE NOT EXISTS '
      '(SELECT 1 FROM meme_tags mt WHERE mt.tag_id = tags.id)',
      updates: {tags},
    );
  }

  /// 重命名标签；同名冲突由上层确认后走 [mergeTags]（D-M3-11）。
  Future<int> renameTag(int id, String name) {
    return (update(tags)..where((table) => table.id.equals(id))).write(
      TagsCompanion(name: Value(name)),
    );
  }

  /// 直接写入标签颜色（测试 / 数据维护用；用户改色入口已取消，
  /// interaction-refine §2.2）。
  Future<void> setTagColor(int id, int? color) async {
    await (update(tags)..where((table) => table.id.equals(id))).write(
      TagsCompanion(color: Value(color)),
    );
  }

  /// 合并标签：把 [sourceId] 的关联搬到 [targetId] 后删除源标签（单事务）。
  /// 返回合并前源标签的关联数，供确认文案与提示。
  Future<int> mergeTags(int sourceId, int targetId) {
    return transaction(() async {
      final sourceCountExp = memeTags.memeId.count();
      final rows = await (selectOnly(memeTags)
            ..addColumns([sourceCountExp])
            ..where(memeTags.tagId.equals(sourceId)))
          .get();
      final sourceCount = rows.single.read(sourceCountExp) ?? 0;
      await customUpdate(
        'INSERT OR IGNORE INTO meme_tags (meme_id, tag_id) '
        'SELECT meme_id, ? FROM meme_tags WHERE tag_id = ?',
        variables: [Variable<int>(targetId), Variable<int>(sourceId)],
        updates: {memeTags},
      );
      await deleteTag(sourceId);
      return sourceCount;
    });
  }

  /// 按名称精确匹配查找（A-M3-05）。
  Future<Tag?> findByName(String name) {
    return (select(tags)..where((table) => table.name.equals(name)))
        .getSingleOrNull();
  }

  /// 选中表情命中各标签的数量，供批量标签面板三态计算。
  Future<Map<int, int>> tagCountsForMemes(Iterable<int> memeIds) async {
    final idList = memeIds.toList(growable: false);
    if (idList.isEmpty) {
      return const <int, int>{};
    }
    final count = memeTags.memeId.count();
    final query = selectOnly(memeTags)
      ..addColumns([memeTags.tagId, count])
      ..where(memeTags.memeId.isIn(idList))
      ..groupBy([memeTags.tagId]);
    final rows = await query.get();
    return {
      for (final row in rows) row.read(memeTags.tagId)!: row.read(count) ?? 0,
    };
  }

  /// 全部标签 id，供清理筛选状态里的悬空 id。
  Future<List<int>> allTagIds() async {
    final rows = await (selectOnly(tags)..addColumns([tags.id])).get();
    return rows
        .map((row) => row.read(tags.id)!)
        .toList(growable: false);
  }
}
