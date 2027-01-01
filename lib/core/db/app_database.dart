import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';

import '../tags/tag_colors.dart';
import 'daos/meme_dao.dart';
import 'daos/tag_dao.dart';
import 'tables.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [Memes, Tags, MemeTags, AppMetaEntries],
  daos: [MemeDao, TagDao],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  /// 打开数据文件；实际连接在首次使用时建立。
  AppDatabase.open(File file) : super(_openConnection(file));

  /// v2：存量标签一次性全量重随机（interaction-refine §2.2 / §10）。
  /// v3：I49 缓存相关可空列与缓存键索引（issue-49 §9.4）。
  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (migrator) async {
      await migrator.createAll();
    },
    onUpgrade: (migrator, from, to) async {
      if (from < 2) {
        await _rerollTagColors();
      }
      if (from < 3) {
        // I49：缓存标记 / 缓存键 / 最近使用时间；全部可空，存量行 NULL
        // 即「用户导入、可见」，不做任何回填（issue-49 §9.4）。
        //
        // 逐列先查后加：迁移可能因上次失败而部分完成（或测试用当前结构建库后
        // 回退 user_version 模拟旧库），重复 addColumn 会抛 duplicate column。
        final existing = await _columnNamesOf('memes');
        if (!existing.contains('record_source')) {
          await migrator.addColumn(memes, memes.recordSource);
        }
        if (!existing.contains('source_market')) {
          await migrator.addColumn(memes, memes.sourceMarket);
        }
        if (!existing.contains('source_url')) {
          await migrator.addColumn(memes, memes.sourceUrl);
        }
        if (!existing.contains('cache_last_used_at')) {
          await migrator.addColumn(memes, memes.cacheLastUsedAt);
        }
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_memes_cache_key '
          'ON memes (source_market, source_url)',
        );
      }
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
      if (details.wasCreated) {
        await customStatement('PRAGMA journal_mode = WAL');
      }
    },
  );

  /// 读取指定表的现有列名（迁移幂等性判定用）。
  Future<Set<String>> _columnNamesOf(String table) async {
    final rows = await customSelect('PRAGMA table_info($table)').get();
    return {for (final row in rows) row.read<String>('name')};
  }

  /// v2 存量标签全量重随机：逐个生成避让随机色后持久化（单事务内执行）。
  /// 迁移失败则版本不推进，下次打开自动重试补齐。
  Future<void> _rerollTagColors() async {
    final rows = await customSelect('SELECT id FROM tags ORDER BY id').get();
    final generated = <int>[];
    for (final row in rows) {
      final id = row.read<int>('id');
      final color = generateTagColor(existingColors: generated);
      generated.add(color);
      await customStatement('UPDATE tags SET color = ? WHERE id = ?', [
        color,
        id,
      ]);
    }
  }
}

QueryExecutor _openConnection(File file) {
  return LazyDatabase(() async {
    await file.parent.create(recursive: true);
    return NativeDatabase.createInBackground(file);
  });
}
