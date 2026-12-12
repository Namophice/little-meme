import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../storage/storage_providers.dart';
import 'app_database.dart';
import 'daos/meme_dao.dart';
import 'daos/tag_dao.dart';

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final paths = ref.watch(appPathsProvider);
  final database = AppDatabase.open(paths.databaseFile);
  ref.onDispose(database.close);
  return database;
});

final memeDaoProvider = Provider<MemeDao>(
  (ref) => ref.watch(appDatabaseProvider).memeDao,
);

final tagDaoProvider = Provider<TagDao>(
  (ref) => ref.watch(appDatabaseProvider).tagDao,
);

final memeCountProvider = StreamProvider<int>(
  (ref) => ref.watch(memeDaoProvider).watchCount(),
);

final tagSummariesProvider = StreamProvider<List<TagWithCount>>(
  (ref) => ref.watch(tagDaoProvider).watchAllWithCounts(),
);
