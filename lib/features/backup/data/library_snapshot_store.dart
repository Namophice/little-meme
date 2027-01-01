import 'package:drift/drift.dart';

import '../../../core/db/app_database.dart';
import '../../../core/storage/app_paths.dart';
import '../../../core/storage/meme_code.dart';
import '../domain/backup_models.dart';

/// 恢复替换的预计算结果（I49 / 计划步骤 12）。
///
/// 在复制任何文件之前算出「删哪些行、每个包内条目最终用哪个 fileName」，
/// 使文件复制与数据库替换使用同一份结论，避免两阶段判断不一致。
class FavoritedRestorePlan {
  const FavoritedRestorePlan({
    required this.targetFileNameByHash,
    required this.rowIdsToDelete,
    required this.obsoleteFileNames,
  });

  /// 包内条目 `contentHash` → 最终落库使用的相对 `fileName`。
  ///
  /// 正常等于包内 `fileName`；被本地「保留行」占用时为重新分配的路径。
  final Map<String, String> targetFileNameByHash;

  /// 需要删除的本地行 id：原收藏行 + 被包内同哈希覆盖的未收藏 / 缓存行。
  final List<int> rowIdsToDelete;

  /// 被删除行原先占用的相对 `fileName`（原图，不含缩略图名）。
  ///
  /// 调用方在恢复完成后删除其中「不在新集合内」的文件；缩略图名另行收集。
  final Set<String> obsoleteFileNames;
}

/// 库内数据的快照读取与「收藏集合」事务内替换（cloud-sync S-SYNC-02 /
/// S-SYNC-03；I49 / D-I49-02 / D-I49-03 收窄范围）。
///
/// 不新增表、不改表结构；直接接收 [AppDatabase]，与 drift 生成的 DAO 无耦合。
///
/// 与 I49 之前的差异（本批核心变更）：
/// - **备份读取只取收藏行**及其关联标签（A-I49-04 元数据裁剪），缓存行与
///   未收藏图片永不入包；
/// - **恢复替换只作用于收藏集合**，未收藏图片与在线搜索缓存保留不动
///   （D-I49-02）。
///
/// 注意：本类消费 [BackupManifest]（备份领域类型），因此放在 `features/backup`
/// 而非 `core/db`，以维持「core 不依赖 features」的分层方向。
class LibrarySnapshotStore {
  LibrarySnapshotStore(this.db, {this.codeGenerator});

  final AppDatabase db;

  /// 文件名重新分配用的编码生成器；默认 [newMemeCode]，测试可注入以固定结果。
  final String Function()? codeGenerator;

  String _newCode() => (codeGenerator ?? newMemeCode)();

  /// 读取**收藏**行及其关联标签，组装为 [BackupManifest] 所需的业务结构。
  ///
  /// 标签以 `name` 映射给表情（不使用自增 id 作为跨设备身份，D-SYNC-02）；
  /// 标签列表只保留被收藏行引用的那些（A-I49-04）。缓存行与未收藏行不出现。
  Future<({List<BackupTagEntry> tags, List<BackupMemeEntry> memes})>
      readManifestEntries() async {
    final memeRows = await (db.select(db.memes)..where(
          (table) =>
              table.favoritedAt.isNotNull() & table.recordSource.isNull(),
        ))
        .get();

    // 只展开收藏行的标签关联：未收藏行的标签不入包（A-I49-04）。
    final tagNamesByHash = <String, List<String>>{};
    if (memeRows.isNotEmpty) {
      final linkRows = await db.customSelect(
        'SELECT m.content_hash AS hash, t.name AS name '
        'FROM meme_tags mt '
        'JOIN memes m ON m.id = mt.meme_id '
        'JOIN tags t ON t.id = mt.tag_id '
        'WHERE m.favorited_at IS NOT NULL AND m.record_source IS NULL',
      ).get();
      for (final row in linkRows) {
        final hash = row.read<String>('hash');
        final name = row.read<String>('name');
        tagNamesByHash.putIfAbsent(hash, () => []).add(name);
      }
    }

    final referencedTagNames = <String>{
      for (final names in tagNamesByHash.values) ...names,
    };
    final tagRows = referencedTagNames.isEmpty
        ? const <Tag>[]
        : await (db.select(db.tags)
                ..where((table) => table.name.isIn(referencedTagNames)))
            .get();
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

  /// 读取当前收藏行的原图相对路径（恢复前记录，供完成后清理旧文件）。
  Future<Set<String>> readFavoritedFileNames() async {
    final rows = await (db.selectOnly(db.memes)
          ..addColumns([db.memes.fileName])
          ..where(
            db.memes.favoritedAt.isNotNull() & db.memes.recordSource.isNull(),
          ))
        .get();
    return {for (final row in rows) row.read(db.memes.fileName)!};
  }

  /// 按 id 读取缩略图相对路径（恢复时清理被替换记录的缩略图，I49）。
  ///
  /// 只返回非 NULL 的 `thumb_name`；id 列表为空时返回空集。
  Future<Set<String>> readThumbNamesByIds(Iterable<int> ids) async {
    final idList = ids.toList(growable: false);
    if (idList.isEmpty) {
      return const <String>{};
    }
    final rows = await (db.selectOnly(db.memes)
          ..addColumns([db.memes.thumbName])
          ..where(db.memes.id.isIn(idList)))
        .get();
    return {
      for (final row in rows)
        if (row.read(db.memes.thumbName) case final String name) name,
    };
  }

  /// 计算「只替换收藏集合」的恢复计划（I49 / 计划步骤 12）。
  ///
  /// 冲突规则（用户裁定：按包内数据覆盖本地）：
  /// - 包内条目哈希命中本地**未收藏 / 缓存**行 → 该本地行列入删除集，包内
  ///   条目按原 `fileName` 写入为收藏行；
  /// - 包内条目 `fileName` 被本地**保留行**（不在删除集内、哈希不同）占用 →
  ///   不得覆盖该文件，为该条目重新分配 `fileName`。
  Future<FavoritedRestorePlan> planFavoritedRestore(
    BackupManifest manifest,
  ) async {
    final localRows = await db.select(db.memes).get();
    final packageHashes = {for (final meme in manifest.memes) meme.contentHash};
    final idsToDelete = <int>[];
    final deletedIds = <int>{};
    final obsoleteFileNames = <String>{};
    for (final row in localRows) {
      final isFavorited = row.favoritedAt != null;
      final overriddenByPackage = packageHashes.contains(row.contentHash);
      if (!isFavorited && !overriddenByPackage) {
        continue;
      }
      idsToDelete.add(row.id);
      deletedIds.add(row.id);
      obsoleteFileNames.add(row.fileName);
    }

    // ② 保留行占用的 fileName：这些行不在删除集内，其文件绝不可被覆盖。
    final occupiedByRetained = <String>{
      for (final row in localRows)
        if (!deletedIds.contains(row.id)) row.fileName,
    };

    // ③ 逐条确定目标 fileName；被保留行占用、或与前面条目已选定的名字撞车时
    //    重新分配。后一种情况不可忽略：后序包内条目的原始 fileName 可能恰好
    //    等于先序条目被重新分配出的名字，否则落库时 fileName 唯一约束会失败。
    final targetFileNameByHash = <String, String>{};
    final assignedNames = <String>{};
    for (final meme in manifest.memes) {
      var target = meme.fileName;
      if (occupiedByRetained.contains(target) ||
          assignedNames.contains(target)) {
        target = AppPaths.shardedRelativePath(
          _newCode(),
          _extensionOf(meme.fileName),
        );
        // 极端情况下新编码仍撞车（同毫秒 + 同随机序列）：继续重分配，
        // 绝不落到保留行或已分配的名字上。
        while (occupiedByRetained.contains(target) ||
            assignedNames.contains(target)) {
          target = AppPaths.shardedRelativePath(
            _newCode(),
            _extensionOf(meme.fileName),
          );
        }
      }
      targetFileNameByHash[meme.contentHash] = target;
      assignedNames.add(target);
    }

    return FavoritedRestorePlan(
      targetFileNameByHash: targetFileNameByHash,
      rowIdsToDelete: idsToDelete,
      obsoleteFileNames: obsoleteFileNames,
    );
  }

  /// 在单个事务内只替换**收藏集合**（I49 / D-I49-02 / 计划步骤 11、12）。
  ///
  /// 顺序：删除计划内的本地行（`meme_tags` 级联）→ 清理因此变空的标签 →
  /// 包内标签按名 upsert（已存在则复用 id 且**不改动其颜色与创建时间**，
  /// 避免影响未收藏行仍在使用的标签）→ 按包内条目写入收藏行（`thumb_name`
  /// 一律 NULL，恢复后重建）；`app_meta` 不触碰。
  ///
  /// 未收藏图片与搜索缓存行完全不参与本事务。任一步失败整体回滚。
  Future<void> replaceFavorited(
    BackupManifest manifest,
    FavoritedRestorePlan plan,
  ) {
    return db.transaction(() async {
      if (plan.rowIdsToDelete.isNotEmpty) {
        await (db.delete(db.memes)
              ..where((table) => table.id.isIn(plan.rowIdsToDelete)))
            .go();
      }

      // 只清理「已无任何关联」的标签：未收藏行仍在使用的标签不受影响。
      await db.customUpdate(
        'DELETE FROM tags WHERE NOT EXISTS '
        '(SELECT 1 FROM meme_tags mt WHERE mt.tag_id = tags.id)',
        updates: {db.tags},
        updateKind: UpdateKind.delete,
      );

      final tagIdByName = <String, int>{};
      for (final tag in manifest.tags) {
        final existing = await (db.select(db.tags)
              ..where((table) => table.name.equals(tag.name)))
            .getSingleOrNull();
        if (existing != null) {
          // 已存在：复用 id，保留本地颜色与创建时间（不动未收藏行的可见表现）。
          tagIdByName[tag.name] = existing.id;
          continue;
        }
        tagIdByName[tag.name] = await db.into(db.tags).insert(
          TagsCompanion.insert(
            name: tag.name,
            color: Value(tag.color),
            createdAt: tag.createdAt,
          ),
        );
      }

      final memeIdByHash = <String, int>{};
      for (final meme in manifest.memes) {
        final targetFileName = plan.targetFileNameByHash[meme.contentHash];
        if (targetFileName == null) {
          throw StateError('表情 ${meme.contentHash} 缺少落库文件名');
        }
        final id = await db.into(db.memes).insert(
          MemesCompanion.insert(
            fileName: targetFileName,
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

  /// 取相对路径的扩展名（不含点）；无扩展名时回落 `gif`。
  static String _extensionOf(String relativePath) {
    final slash = relativePath.lastIndexOf('/');
    final base = slash >= 0 ? relativePath.substring(slash + 1) : relativePath;
    final dot = base.lastIndexOf('.');
    if (dot < 0 || dot == base.length - 1) {
      return 'gif';
    }
    return base.substring(dot + 1);
  }
}
