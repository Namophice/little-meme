// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'meme_dao.dart';

// ignore_for_file: type=lint
mixin _$MemeDaoMixin on DatabaseAccessor<AppDatabase> {
  $MemesTable get memes => attachedDatabase.memes;
  $TagsTable get tags => attachedDatabase.tags;
  $MemeTagsTable get memeTags => attachedDatabase.memeTags;
  MemeDaoManager get managers => MemeDaoManager(this);
}

class MemeDaoManager {
  final _$MemeDaoMixin _db;
  MemeDaoManager(this._db);
  $$MemesTableTableManager get memes =>
      $$MemesTableTableManager(_db.attachedDatabase, _db.memes);
  $$TagsTableTableManager get tags =>
      $$TagsTableTableManager(_db.attachedDatabase, _db.tags);
  $$MemeTagsTableTableManager get memeTags =>
      $$MemeTagsTableTableManager(_db.attachedDatabase, _db.memeTags);
}
