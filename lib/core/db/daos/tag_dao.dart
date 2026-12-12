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
}
