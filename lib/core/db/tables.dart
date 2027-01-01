import 'package:drift/drift.dart';

/// 表情包主表，对应 `docs/design/data-model.md` §3。
///
/// I49 新增四个可空列（issue-49 §8 DM-I49-01 / DM-I49-02 / DM-I49-03）：
/// 全部可空是兼容关键——存量行与既有测试手写 `Meme(...)` 均不受影响，
/// 存量行 NULL 天然等于「用户导入、可见」。
@TableIndex(name: 'idx_memes_cache_key', columns: {#sourceMarket, #sourceUrl})
@DataClassName('Meme')
class Memes extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// 相对 `memes/` 的路径，如 `a1/b2/<code>.gif`。
  TextColumn get fileName => text().unique()();

  /// 相对 `thumbs/` 的路径；生成失败时为 NULL。
  TextColumn get thumbName => text().nullable()();

  /// SHA-256（小写 hex），导入去重依据。
  TextColumn get contentHash => text().unique()();

  /// png | jpg | webp | gif | apng
  TextColumn get format => text()();

  BoolColumn get isAnimated => boolean().withDefault(const Constant(false))();

  IntColumn get width => integer()();

  IntColumn get height => integer()();

  IntColumn get byteSize => integer()();

  /// UTC epoch millis。
  IntColumn get importedAt => integer()();

  /// NULL = 未收藏；非 NULL = 收藏时间（UTC epoch millis）。
  IntColumn get favoritedAt => integer().nullable()();

  /// 记录来源标记（I49 / DM-I49-01）：NULL = 用户导入、对本地图库可见；
  /// 非 NULL（`search_cache`）= 在线市场搜索缓存，不进网格 / 筛选 / 计数 /
  /// 随机一张 / 备份包。存量行 NULL 即用户记录，无需回填。
  TextColumn get recordSource => text().nullable()();

  /// 缓存来源市场标识（I49 / DM-I49-02，如 `doutula`）；仅缓存行非空。
  /// 与 [sourceUrl] 共同构成缓存键。
  TextColumn get sourceMarket => text().nullable()();

  /// 缓存图片的原图地址（I49 / DM-I49-02）；仅缓存行非空。
  TextColumn get sourceUrl => text().nullable()();

  /// 缓存最近使用时间（I49 / DM-I49-03，UTC epoch millis）；仅缓存行非空，
  /// 供超容量淘汰时按升序取最旧。
  IntColumn get cacheLastUsedAt => integer().nullable()();
}

/// [Memes.recordSource] 的「仅搜索缓存」取值。
///
/// 可见集判定（`MemeDao`）与缓存写入（`SearchResultCache`）共用这一常量，
/// 避免两处字面量漂移导致缓存泄漏到本地图库。
const String searchCacheRecordSource = 'search_cache';

/// 标签表。标签是唯一的组织维度。
@DataClassName('Tag')
class Tags extends Table {
  IntColumn get id => integer().autoIncrement()();

  TextColumn get name => text().withLength(min: 1, max: 64).unique()();

  /// ARGB；NULL = 未设置颜色。
  IntColumn get color => integer().nullable()();

  IntColumn get createdAt => integer()();
}

/// 表情 - 标签多对多关联。
@DataClassName('MemeTag')
class MemeTags extends Table {
  IntColumn get memeId =>
      integer().references(Memes, #id, onDelete: KeyAction.cascade)();

  IntColumn get tagId =>
      integer().references(Tags, #id, onDelete: KeyAction.cascade)();

  @override
  Set<Column> get primaryKey => {memeId, tagId};
}

/// 应用内部键值表（schema 版本、统计信息等）。
@DataClassName('AppMetaEntry')
class AppMetaEntries extends Table {
  TextColumn get key => text()();

  TextColumn get value => text()();

  @override
  String get tableName => 'app_meta';

  @override
  Set<Column> get primaryKey => {key};
}
