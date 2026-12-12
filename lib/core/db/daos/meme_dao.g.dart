// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'meme_dao.dart';

// ignore_for_file: type=lint
mixin _$MemeDaoMixin on DatabaseAccessor<AppDatabase> {
  $MemesTable get memes => attachedDatabase.memes;
  MemeDaoManager get managers => MemeDaoManager(this);
}

class MemeDaoManager {
  final _$MemeDaoMixin _db;
  MemeDaoManager(this._db);
  $$MemesTableTableManager get memes =>
      $$MemesTableTableManager(_db.attachedDatabase, _db.memes);
}
