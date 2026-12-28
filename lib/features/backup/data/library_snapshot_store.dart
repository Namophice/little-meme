import 'package:drift/drift.dart';

import '../../../core/db/app_database.dart';
import '../domain/backup_models.dart';

/// 库内数据的全量快照读取与事务内全量替换（cloud-sync S-SYNC-02 / S-SYNC-03）。
///
/// 不新增表、不改 `AppDatabase.schemaVersion`；直接接收 [AppDatabase]，
/// 与 drift 生成的 DAO 无耦合。
///
/// 注意：本类消费 [BackupManifest]（备份领域类型），因此放在 `features/backup`
/// 而非 `core/db`，以维持「core 不依赖 features」的分层方向。
class LibrarySnapshotStore {
  LibrarySnapshotStore(this.db);

  final AppDatabase db;

  /// 读取全量库内数据，组装为 [BackupManifest] 所需的业务结构。
  ///
  /// 标签以 `name` 映射给表情（不使用自增 id 作为跨设备身份，D-SYNC-02）。
  Future<({List<BackupTagEntry> tags, List<BackupMemeEntry> memes})>
      readManifestEntries() async {
    final tagRows = await db.select(db.tags).get();
    final memeRows = await db.select(db.memes).get();

    // meme.content_hash -> tag.name（多对多展开）。
    final tagNamesByHash = <String, List<String>>{};
    final linkRows = await db.customSelect(
      'SELECT m.content_hash AS hash, t.name AS name '
      'FROM meme_tags mt '
      'JOIN memes m ON m.id = mt.meme_id '
      'JOIN tags t ON t.id = mt.tag_id',
    ).get();
    for (final row in linkRows) {
      final hash = row.read<String>('hash');
      final name = row.read<String>('name');
      tagNamesByHash.putIfAbsent(hash, () => []).add(name);
    }

    final tags = [
      for (final tag in tagRows)
        BackupTagEntry(
          name: tag.name,
          color: tag.color,
          createdAt: tag.createdAt,
        ),
    ];
    final memes = [
      for (final meme in memeRows)
        BackupMemeEntry(
          fileName: meme.fileName,
          contentHash: meme.contentHash,
          format: meme.format,
          isAnimated: meme.isAnimated,
          width: meme.width,
          height: meme.height,
          byteSize: meme.byteSize,
          importedAt: meme.importedAt,
          favoritedAt: meme.favoritedAt,
          tagNames: tagNamesByHash[meme.contentHash] ?? const [],
        ),
    ];
    return (tags: tags, memes: memes);
  }

  /// 在单个事务内清空 `tags` / `memes` / `meme_tags` 并按 [manifest] 重建。
  ///
  /// 删除顺序 `meme_tags` → `memes` → `tags`，插入顺序相反；表情 `thumb_name`
  /// 一律写 NULL（缩略图恢复后重建）；`app_meta` 不触碰。
  /// 任一步失败整体回滚，本地旧库保持可用。
  Future<void> replaceAll(BackupManifest manifest) {
    return db.transaction(() async {
      await db.delete(db.memeTags).go();
      await db.delete(db.memes).go();
      await db.delete(db.tags).go();

      final tagIdByName = <String, int>{};
      for (final tag in manifest.tags) {
        final id = await db.into(db.tags).insert(
          TagsCompanion.insert(
            name: tag.name,
            color: Value(tag.color),
            createdAt: tag.createdAt,
          ),
        );
        tagIdByName[tag.name] = id;
      }

      final memeIdByHash = <String, int>{};
      for (final meme in manifest.memes) {
        final id = await db.into(db.memes).insert(
          MemesCompanion.insert(
            fileName: meme.fileName,
            thumbName: const Value(null),
            contentHash: meme.contentHash,
            format: meme.format,
            isAnimated: Value(meme.isAnimated),
            width: meme.width,
            height: meme.height,
            byteSize: meme.byteSize,
            importedAt: meme.importedAt,
            favoritedAt: Value(meme.favoritedAt),
          ),
        );
        memeIdByHash[meme.contentHash] = id;
      }

      final linkCompanions = <MemeTagsCompanion>[];
      for (final meme in manifest.memes) {
        final memeId = memeIdByHash[meme.contentHash];
        if (memeId == null) {
          throw StateError('表情 ${meme.contentHash} 未写入');
        }
        for (final tagName in meme.tagNames) {
          final tagId = tagIdByName[tagName];
          if (tagId == null) {
            throw StateError('标签 $tagName 不在 manifest.tags 中');
          }
          linkCompanions.add(
            MemeTagsCompanion.insert(memeId: memeId, tagId: tagId),
          );
        }
      }
      if (linkCompanions.isNotEmpty) {
        await db.batch((batch) {
          batch.insertAll(db.memeTags, linkCompanions);
        });
      }
    });
  }
}
