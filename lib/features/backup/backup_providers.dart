import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/db/database_providers.dart';
import '../../core/storage/storage_providers.dart';
import '../import/application/thumbnail_queue.dart';
import '../settings/application/settings_controller.dart'
    show sharedPreferencesProvider;
import 'application/backup_service.dart';
import 'application/restore_service.dart';
import 'data/backup_config_store.dart';
import 'data/library_snapshot_store.dart';
import 'data/webdav_client.dart';
import 'domain/webdav_config.dart';

/// 系统安全存储（cloud-sync D-SYNC-06）；测试用内存实现替换。
final secureCredentialStoreProvider = Provider<SecureCredentialStore>(
  (ref) => FlutterSecureCredentialStore(),
);

/// WebDAV 客户端工厂：生产环境直接构造 [WebdavClient]，测试可注入可控实现。
final webdavClientFactoryProvider =
    Provider<WebdavClient Function(WebdavConfig)>((ref) => WebdavClient.new);

/// WebDAV 配置与备份目录 / 上次备份时间的持久化。
final backupConfigStoreProvider = Provider<BackupConfigStore>((ref) {
  return BackupConfigStore(
    credentials: ref.watch(secureCredentialStoreProvider),
    preferences: ref.watch(sharedPreferencesProvider),
  );
});

/// 库内数据全量快照读取与替换。
final librarySnapshotStoreProvider = Provider<LibrarySnapshotStore>((ref) {
  return LibrarySnapshotStore(ref.watch(appDatabaseProvider));
});

/// 手动备份编排。
final backupServiceProvider = Provider<BackupService>((ref) {
  return BackupService(
    snapshotStore: ref.watch(librarySnapshotStoreProvider),
    paths: ref.watch(appPathsProvider),
    schemaVersion: ref.watch(appDatabaseProvider).schemaVersion,
  );
});

/// 手动恢复编排。
final restoreServiceProvider = Provider<RestoreService>((ref) {
  return RestoreService(
    snapshotStore: ref.watch(librarySnapshotStoreProvider),
    backupService: ref.watch(backupServiceProvider),
    paths: ref.watch(appPathsProvider),
    schemaVersion: ref.watch(appDatabaseProvider).schemaVersion,
    thumbnailQueue: ref.watch(thumbnailQueueProvider),
  );
});
