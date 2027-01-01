import 'package:drift/drift.dart';

import '../app_database.dart';
import '../meme_filter.dart';
import '../sort.dart';
import '../tables.dart';

part 'meme_dao.g.dart';

@DriftAccessor(tables: [Memes, MemeTags, Tags])
class MemeDao extends DatabaseAccessor<AppDatabase> with _$MemeDaoMixin {
  MemeDao(super.db);

  Stream<int> watchCount() {
    final count = memes.id.count();
    final query = selectOnly(memes)
      ..addColumns([count])
      // 可见集：侧栏总量同样排除搜索缓存行（D-I49-01）。
      ..where(memes.recordSource.isNull());
    return query.map((row) => row.read(count) ?? 0).watchSingle();
  }

  /// 分页读取表情（无筛选）；筛选查询见 [watchFilteredPage]。
  ///
  /// 有调用点（`test/database_test.dart`），故同样按可见集过滤（D-I49-01）。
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
          ..where((table) => table.recordSource.isNull())
          ..orderBy([(_) => ordering])
          ..limit(limit, offset: offset))
        .get();
  }

  /// 按内容哈希查库内任意记录（导入去重依据，**不过滤缓存行**：
  /// `contentHash` 唯一，过滤会导致同内容重复插入）。
  Future<Meme?> findByHash(String hash) {
    return (select(
      memes,
    )..where((table) => table.contentHash.equals(hash))).getSingleOrNull();
  }

  /// 按（市场标识 + 原图地址）查缓存键命中的库内记录（I49 / DM-I49-02）。
  ///
  /// 命中范围不限缓存行：同一地址若已被用户导入过，同样视为命中，直接以本地
  /// 资源渲染（D-I49-08）。同键多行时取最早一条（`id ASC`）。
  Future<Meme?> findByCacheKey({
    required String marketId,
    required String sourceUrl,
  }) {
    return (select(memes)
          ..where(
            (table) =>
                table.sourceMarket.equals(marketId) &
                table.sourceUrl.equals(sourceUrl),
          )
          ..orderBy([(table) => OrderingTerm.asc(table.id)])
          ..limit(1))
        .getSingleOrNull();
  }

  /// 把既有记录标记为「仅搜索缓存」并写入缓存键（I49 / D-I49-01）。
  ///
  /// [marketId] 与 [sourceUrl] 共同构成缓存键；[lastUsedAtMs] 为 UTC epoch
  /// millis。只在本记录尚无缓存键时调用，避免覆盖用户已导入记录的地址。
  Future<int> markAsCache(
    int id, {
    required String marketId,
    required String sourceUrl,
    required int lastUsedAtMs,
  }) {
    return (update(memes)..where((table) => table.id.equals(id))).write(
      MemesCompanion(
        recordSource: const Value(searchCacheRecordSource),
        sourceMarket: Value(marketId),
        sourceUrl: Value(sourceUrl),
        cacheLastUsedAt: Value(lastUsedAtMs),
      ),
    );
  }

  /// 为已存在的记录补记缓存键（同内容哈希已入库、但缺地址时调用）。
  ///
  /// 仅在 `source_url IS NULL` 时写入，不覆盖既有地址，也不改记录来源标记。
  Future<int> recordCacheSource(
    int id, {
    required String marketId,
    required String sourceUrl,
    required int lastUsedAtMs,
  }) {
    return (update(memes)..where(
          (table) => table.id.equals(id) & table.sourceUrl.isNull(),
        ))
        .write(
          MemesCompanion(
            sourceMarket: Value(marketId),
            sourceUrl: Value(sourceUrl),
            cacheLastUsedAt: Value(lastUsedAtMs),
          ),
        );
  }

  /// 把缓存行提升为用户记录（I49 / 裁定：隐性导入命中缓存行必须可见）。
  ///
  /// 清空来源标记即可进入可见集；保留缓存地址，后续同地址搜索仍可命中本地。
  Future<int> promoteToUserRecord(int id) {
    return (update(memes)..where(
          (table) =>
              table.id.equals(id) &
              table.recordSource.equals(searchCacheRecordSource),
        ))
        .write(const MemesCompanion(recordSource: Value(null)));
  }

  /// 批量刷新缓存最近使用时间（I49 / DM-I49-03）。
  ///
  /// 调用方（搜索缓存服务）在内存中累计命中，退出搜索态或每 10 分钟批量落盘
  /// 一次，避免每次命中都写库触发 drift 流重跑导致网格抖动。
  Future<void> touchCacheUsage(Map<int, int> lastUsedAtById) async {
    if (lastUsedAtById.isEmpty) {
      return;
    }
    await transaction(() async {
      for (final entry in lastUsedAtById.entries) {
        await (update(memes)..where((table) => table.id.equals(entry.key)))
            .write(MemesCompanion(cacheLastUsedAt: Value(entry.value)));
      }
    });
  }

  /// 缓存行总量与字节数（I49 / DM-I49-03，超容量淘汰判定）。
  Future<({int count, int bytes})> cacheUsage() async {
    final row = await customSelect(
      'SELECT COUNT(*) AS count, COALESCE(SUM(byte_size), 0) AS bytes '
      'FROM memes WHERE record_source = ?',
      variables: [Variable<String>(searchCacheRecordSource)],
      readsFrom: {memes},
    ).getSingle();
    return (count: row.read<int>('count'), bytes: row.read<int>('bytes'));
  }

  /// 按最近使用时间升序取最旧缓存行（I49 / DM-I49-03，淘汰用）。
  ///
  /// 仅返回缓存行，绝不返回收藏或用户导入记录；`cache_last_used_at` 为 NULL
  /// 的缓存行（异常数据）视为最旧，优先淘汰。
  Future<List<Meme>> oldestCacheRows({int limit = 50}) {
    return (select(memes)
          ..where((table) => table.recordSource.equals(searchCacheRecordSource))
          ..orderBy([
            // cache_last_used_at 为 NULL 的异常缓存行视为最旧，优先淘汰。
            (table) => OrderingTerm(
              expression: table.cacheLastUsedAt,
              mode: OrderingMode.asc,
              nulls: NullsOrder.first,
            ),
            (table) => OrderingTerm.asc(table.id),
          ])
          ..limit(limit))
        .get();
  }

  /// 读取全部收藏行（I49：备份打包范围与恢复替换范围，D-I49-03 / D-I49-02）。
  ///
  /// 缓存行永不入内（缓存行不可能是收藏，双保险仍加来源条件）。
  Future<List<Meme>> allFavorited() {
    return (select(memes)..where(
          (table) =>
              table.favoritedAt.isNotNull() & table.recordSource.isNull(),
        ))
        .get();
  }

  /// 监听首页网格查询；drift 流会在入库后自动刷新（D-P05）。
  ///
  /// **刻意不加可见集过滤**：当前无任何调用点（计划第 5 步：无调用则不改），
  /// 保持原样以免引入未经调用点验证的行为变化。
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
  ///
  /// 按 `id ASC` 排序，仅返回 `id > [afterId]` 的记录；[limit] 只是每批大小，
  /// 不构成全库上限。调用方以本批最后一条的 id 作为下一次的 [afterId] 推进
  /// 游标，从而在超过 [limit] 条记录、或前批永久失败时也不遗漏后续记录。
  Future<List<Meme>> pendingThumbs({int limit = 50, int afterId = 0}) {
    return (select(memes)
          ..where(
            (table) => table.thumbName.isNull() & table.id.isBiggerThanValue(afterId),
          )
          ..orderBy([(table) => OrderingTerm.asc(table.id)])
          ..limit(limit))
        .get();
  }

  /// 读取已记录缩略图路径的记录（用于检测缩略图文件缺失，T-IM-08 兜底）。
  Future<List<Meme>> withThumbName() {
    return (select(memes)..where((table) => table.thumbName.isNotNull())).get();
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

  /// 与 [watchFilteredPage] 相同 WHERE 条件的结果总数（§2.15）。
  Stream<int> watchFilteredCount(MemeFilter filter) {
    final query = _filteredQuery(
      filter,
      selectSql: 'COUNT(*) AS count',
      includeOrderBy: false,
    );
    return customSelect(
      query.sql,
      variables: query.variables,
      readsFrom: {memes, memeTags, tags},
    ).watchSingle().map((row) => row.read<int>('count'));
  }

  /// 筛选后分页查询；标签并集 + 交集优先，随机排序用稳定种子（D-M3-08）。
  Stream<List<Meme>> watchFilteredPage(
    MemeFilter filter, {
    int limit = 120,
    int offset = 0,
  }) {
    final query = _filteredQuery(
      filter,
      selectSql: _memeColumnsSql,
      limit: limit,
      offset: offset,
    );
    return customSelect(
      query.sql,
      variables: query.variables,
      readsFrom: {memes, memeTags, tags},
    ).watch().map(
      (rows) => rows.map((row) => memes.map(row.data)).toList(growable: false),
    );
  }

  /// 快捷面板专用：收藏优先展示排序（take-out FR-M4-04 / A-M4-04）。
  ///
  /// 排序：收藏在前（`favorited_at IS NOT NULL DESC`）→ 标签交集优先 →
  /// 导入时间倒序 → id 平局；忽略 [MemeFilter.sort]（不写回库页排序）。
  /// 仅 `limit` 递增重查，与库页分页状态独立。
  Stream<List<Meme>> watchFavoritesFirstPage(
    MemeFilter filter, {
    int limit = 120,
  }) {
    final query = _filteredQuery(
      filter,
      selectSql: _memeColumnsSql,
      favoritesFirst: true,
      limit: limit,
    );
    return customSelect(
      query.sql,
      variables: query.variables,
      readsFrom: {memes, memeTags, tags},
    ).watch().map(
      (rows) => rows.map((row) => memes.map(row.data)).toList(growable: false),
    );
  }

  /// 从筛选后的完整结果集中随机取 1 张（D-M3-03，不限已加载页）。
  Future<Meme?> pickRandom(MemeFilter filter) async {
    final query = _filteredQuery(
      filter,
      selectSql: _memeColumnsSql,
      randomPick: true,
      limit: 1,
    );
    final rows = await customSelect(
      query.sql,
      variables: query.variables,
      readsFrom: {memes, memeTags, tags},
    ).get();
    return rows.isEmpty ? null : memes.map(rows.single.data);
  }

  /// 收藏：仅对未收藏项写入 [nowMs]，保留首次收藏时间（D-M3-04）。
  Future<void> favoriteByIds(Iterable<int> ids, int nowMs) async {
    final idList = ids.toList(growable: false);
    if (idList.isEmpty) {
      return;
    }
    await customUpdate(
      'UPDATE memes SET favorited_at = COALESCE(favorited_at, ?) '
      'WHERE id IN (${_placeholders(idList.length)})',
      variables: [Variable<int>(nowMs), ...idList.map(Variable<int>.new)],
      updates: {memes},
    );
  }

  /// 取消收藏：`favorited_at` 置 NULL。
  Future<void> unfavoriteByIds(Iterable<int> ids) async {
    final idList = ids.toList(growable: false);
    if (idList.isEmpty) {
      return;
    }
    await customUpdate(
      'UPDATE memes SET favorited_at = NULL '
      'WHERE id IN (${_placeholders(idList.length)})',
      variables: idList.map(Variable<int>.new).toList(growable: false),
      updates: {memes},
    );
  }

  /// 按 id 读取（删除前取文件名等）。
  Future<List<Meme>> findByIds(Iterable<int> ids) {
    final idList = ids.toList(growable: false);
    if (idList.isEmpty) {
      return Future.value(const <Meme>[]);
    }
    return (select(memes)..where((table) => table.id.isIn(idList))).get();
  }

  /// `memes.*` 显式列清单，供自定义查询映射回 [Meme]。
  ///
  /// 必须包含全部列（I49 新增四列在内），否则 `memes.map(row.data)` 无法构造
  /// 完整记录。
  static const String _memeColumnsSql =
      'm.id AS id, m.file_name AS file_name, m.thumb_name AS thumb_name, '
      'm.content_hash AS content_hash, m.format AS format, '
      'm.is_animated AS is_animated, m.width AS width, m.height AS height, '
      'm.byte_size AS byte_size, m.imported_at AS imported_at, '
      'm.favorited_at AS favorited_at, m.record_source AS record_source, '
      'm.source_market AS source_market, m.source_url AS source_url, '
      'm.cache_last_used_at AS cache_last_used_at';

  /// 可见集判定（D-I49-01 / D-I49-12）：排除「仅搜索缓存」记录。
  ///
  /// **唯一判定点**：网格分页、结果计数、随机一张、收藏优先面板共用
  /// [_filteredQuery] 这一构造，改这里即全覆盖；`all()` / `pendingThumbs()` /
  /// `withThumbName()` / `findByHash()` / `findByIds()` 一律**不加**本条件，
  /// 否则启动自检会把缓存原图 / 缩略图当孤儿删除、缩略图不补跑、导入去重失效。
  static const String _visibleOnlySql = 'm.record_source IS NULL';

  static String _placeholders(int count) => List.filled(count, '?').join(', ');

  /// 转义 LIKE 通配符，关键词按纯子串匹配（A-M3-09）。
  static String _escapeLike(String input) {
    return input
        .replaceAll(r'\', r'\\')
        .replaceAll('%', r'\%')
        .replaceAll('_', r'\_');
  }

  /// 把 [filter] 编译为 §2.15 的 SELECT/FROM/WHERE/ORDER 语句与位置变量。
  ///
  /// 计数与分页共用这一构造，避免两处条件漂移；变量顺序与占位符出现顺序
  /// 一致（WITH 标签 id → WHERE 搜索 → ORDER 平局项 → LIMIT/OFFSET）。
  ({String sql, List<Variable<Object>> variables}) _filteredQuery(
    MemeFilter filter, {
    required String selectSql,
    bool includeOrderBy = true,
    bool randomPick = false,
    bool favoritesFirst = false,
    int? limit,
    int? offset,
  }) {
    final tagIds = filter.tagIds.toList(growable: false);
    final search = _escapeLike(filter.trimmedQuery);
    final variables = <Variable<Object>>[];
    final buffer = StringBuffer();

    if (tagIds.isNotEmpty) {
      // 标签并集：命中任一所选标签即入集；hit_count 供交集优先排序。
      buffer.write(
        'WITH matched AS (SELECT mt.meme_id AS meme_id, '
        'COUNT(DISTINCT mt.tag_id) AS hit_count FROM meme_tags mt '
        'WHERE mt.tag_id IN (${_placeholders(tagIds.length)}) '
        'GROUP BY mt.meme_id) ',
      );
      variables.addAll(tagIds.map(Variable<int>.new));
    }

    buffer
      ..write('SELECT $selectSql FROM memes m')
      ..write(tagIds.isNotEmpty ? ' JOIN matched x ON x.meme_id = m.id' : '')
      // 可见集单点判定：缓存行不进入任何面向用户的查询（D-I49-01）。
      ..write(' WHERE $_visibleOnlySql');
    if (filter.onlyFavorites) {
      buffer.write(' AND m.favorited_at IS NOT NULL');
    }
    if (filter.onlyUntagged) {
      buffer.write(
        ' AND NOT EXISTS (SELECT 1 FROM meme_tags mt0 WHERE mt0.meme_id = m.id)',
      );
    }
    if (search.isNotEmpty) {
      buffer.write(
        ' AND EXISTS (SELECT 1 FROM meme_tags mt1 JOIN tags t1 '
        "ON t1.id = mt1.tag_id WHERE mt1.meme_id = m.id "
        "AND t1.name LIKE ? ESCAPE '\\')",
      );
      variables.add(Variable<String>('%$search%'));
    }

    if (randomPick) {
      buffer.write(' ORDER BY RANDOM()');
    } else if (includeOrderBy) {
      final terms = <String>[];
      if (favoritesFirst) {
        // 面板展示排序：收藏在前（[watchFavoritesFirstPage]）。
        terms.add('m.favorited_at IS NOT NULL DESC');
      }
      if (tagIds.isNotEmpty) {
        // 交集优先：同时命中全部所选标签的排前，打平时按当前排序。
        terms.add('(x.hit_count = ?) DESC');
        variables.add(Variable<int>(tagIds.length));
      }
      if (favoritesFirst) {
        // 收藏优先模式固定按导入时间倒序（take-out §4.2），忽略 filter.sort。
        terms
          ..add('m.imported_at DESC')
          ..add('m.id DESC');
      } else {
        switch (filter.sort) {
          case MemeSort.newest:
            terms
              ..add('m.imported_at DESC')
              ..add('m.id DESC');
          case MemeSort.oldest:
            terms
              ..add('m.imported_at ASC')
              ..add('m.id ASC');
          case MemeSort.random:
            // 确定性种子表达式：同种子翻页稳定、不重复不遗漏。
            terms
              ..add('((m.id * 1103515245 + ?) & 2147483647)')
              ..add('m.id ASC');
            variables.add(Variable<int>(filter.randomSeed));
        }
      }
      buffer.write(' ORDER BY ${terms.join(', ')}');
    }

    if (limit != null) {
      buffer.write(' LIMIT ?');
      variables.add(Variable<int>(limit));
      if (offset != null) {
        buffer.write(' OFFSET ?');
        variables.add(Variable<int>(offset));
      }
    }

    return (sql: buffer.toString(), variables: variables);
  }
}
