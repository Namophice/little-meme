// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'tag_dao.dart';

// ignore_for_file: type=lint
mixin _$TagDaoMixin on DatabaseAccessor<AppDatabase> {
  $TagsTable get tags => attachedDatabase.tags;
  $MemesTable get memes => attachedDatabase.memes;
  $MemeTagsTable get memeTags => attachedDatabase.memeTags;
  TagDaoManager get managers => TagDaoManager(this);
}

class TagDaoManager {
  final _$TagDaoMixin _db;
  TagDaoManager(this._db);
  $$TagsTableTableManager get tags =>
      $$TagsTableTableManager(_db.attachedDatabase, _db.tags);
  $$MemesTableTableManager get memes =>
      $$MemesTableTableManager(_db.attachedDatabase, _db.memes);
  $$MemeTagsTableTableManager get memeTags =>
      $$MemeTagsTableTableManager(_db.attachedDatabase, _db.memeTags);
}
