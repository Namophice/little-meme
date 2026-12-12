import 'package:drift/drift.dart';

/// 表情包主表，对应 `docs/design/data-model.md` §3。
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
}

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
