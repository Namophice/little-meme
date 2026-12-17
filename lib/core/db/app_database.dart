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
  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (migrator) async {
      await migrator.createAll();
    },
    onUpgrade: (migrator, from, to) async {
      if (from < 2) {
        await _rerollTagColors();
      }
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
      if (details.wasCreated) {
        await customStatement('PRAGMA journal_mode = WAL');
      }
    },
  );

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
