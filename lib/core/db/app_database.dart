import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';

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

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (migrator) async {
      await migrator.createAll();
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
      if (details.wasCreated) {
        await customStatement('PRAGMA journal_mode = WAL');
      }
    },
  );
}

QueryExecutor _openConnection(File file) {
  return LazyDatabase(() async {
    await file.parent.create(recursive: true);
    return NativeDatabase.createInBackground(file);
  });
}
