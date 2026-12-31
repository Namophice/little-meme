import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/app/shell/grouped_sidebar.dart';
import 'package:little_meme/features/backup/application/backup_restore_controller.dart';
import 'package:little_meme/features/backup/backup_providers.dart';
import 'package:little_meme/features/backup/data/backup_config_store.dart';
import 'package:little_meme/features/backup/data/webdav_client.dart';
import 'package:little_meme/features/backup/domain/backup_error_code.dart';
import 'package:little_meme/features/backup/domain/webdav_config.dart';
import 'package:little_meme/features/backup/presentation/backup_section.dart';
import 'package:little_meme/features/library/application/library_grid.dart';
import 'package:little_meme/features/settings/presentation/settings_page.dart';
import 'package:prism_ui/prism_ui.dart';

import '../support/pump_prism_app.dart';
import 'fake_webdav.dart';

/// 测试用内存版 BackupConfigStore：直接提供已配置的 WebDAV 信息，避免触达真实插件。
class _MemoryBackupConfigStore implements BackupConfigStore {
  _MemoryBackupConfigStore(this._config, this._lastBackupAt);

  WebdavConfig? _config;
  int? _lastBackupAt;

  @override
  SecureCredentialStore get credentials => MemorySecureCredentialStore();

  @override
  Never get preferences =>
      throw UnsupportedError('内存测试配置不依赖 SharedPreferences');

  @override
  Future<WebdavConfig?> loadConfig() async => _config;

  @override
  Future<void> saveConfig(WebdavConfig config) async {
    _config = config;
  }

  @override
  int? loadLastBackupAt() => _lastBackupAt;

  @override
  Future<void> saveLastBackupAt(int millis) async {
    _lastBackupAt = millis;
  }

  @override
  Future<void> clearConfig() async {
    _config = null;
  }
}

/// 基于 [FakeWebdavServer] 内存态的可控 WebDAV 客户端：与真实 HTTP 协议同构，
/// 规避 `TestWidgetsFlutterBinding` 对 `HttpClient` 的全局 400 拦截。
class _InMemoryWebdavClient extends WebdavClient {
  _InMemoryWebdavClient(super.config, this._server);

  final FakeWebdavServer _server;

  String _pathOf(String remoteName) {
    final dir = config.backupDir.replaceAll(RegExp(r'^/+|/+$'), '');
    return dir.isEmpty ? '/$remoteName' : '/$dir/$remoteName';
  }

  @override
  Future<List<BackupListingEntry>> listBackups() async {
    final prefix = config.backupDir.replaceAll(RegExp(r'^/+|/+$'), '');
    final dirPrefix = prefix.isEmpty ? '/' : '/$prefix/';
    final entries = <BackupListingEntry>[];
    for (final entry in _server.files.entries) {
      final path = entry.key;
      if (!path.startsWith(dirPrefix) ||
          !path.substring(dirPrefix.length).endsWith(WebdavClient.backupFileSuffix) ||
          path.substring(dirPrefix.length).contains('/')) {
        continue;
      }
      final name = path.substring(dirPrefix.length);
      final stamp = RegExp(r'(\d{4})(\d{2})(\d{2})-(\d{2})(\d{2})(\d{2})')
          .firstMatch(name);
      final modified = stamp != null
          ? DateTime.utc(
              int.parse(stamp.group(1)!),
              int.parse(stamp.group(2)!),
              int.parse(stamp.group(3)!),
              int.parse(stamp.group(4)!),
              int.parse(stamp.group(5)!),
              int.parse(stamp.group(6)!),
            )
          : DateTime.utc(2026, 1, 1);
      entries.add(
        BackupListingEntry(
          name: name,
          size: entry.value.length,
          modified: modified,
        ),
      );
    }
    entries.sort((a, b) {
      final order = b.modified.compareTo(a.modified);
      return order != 0 ? order : a.name.compareTo(b.name);
    });
    return entries;
  }

  @override
  Future<void> delete(String remoteName) async {
    final trimmed = remoteName.trim();
    if (trimmed.isEmpty) {
      throw const BackupException(BackupErrorCode.notFound, '备份文件名不能为空');
    }
    final failureStatus = _server.deleteFailureStatusCode;
    if (failureStatus != null) {
      final code = switch (failureStatus) {
        401 || 403 => BackupErrorCode.authFailed,
        404 => BackupErrorCode.notFound,
        409 => BackupErrorCode.conflict,
        507 => BackupErrorCode.insufficientStorage,
        _ => BackupErrorCode.unknown,
      };
      throw BackupException(code, 'WebDAV 请求失败（HTTP $failureStatus）');
    }
    final removed = _server.removeFile(_pathOf(trimmed));
    if (!removed) {
      throw const BackupException(BackupErrorCode.notFound, 'WebDAV 请求失败（HTTP 404）');
    }
  }
}

void main() {
  const wideViewport = Size(1400, 900);

  late FakeWebdavServer server;
  late WebdavConfig config;

  setUp(() async {
    server = await FakeWebdavServer.start();
    config = WebdavConfig(
      baseUrl: server.baseUri.toString(),
      username: 'u',
      password: 'p',
      backupDir: 'backups',
    );
  });

  tearDown(() async {
    await server.close();
  });

  Future<void> openBackupListDialog(WidgetTester tester) async {
    await pumpPrismApp(
      tester,
      viewSize: wideViewport,
      extraOverrides: [
        backupConfigStoreProvider.overrideWithValue(
          _MemoryBackupConfigStore(config, null),
        ),
        webdavClientFactoryProvider.overrideWithValue(
          (webdavConfig) => _InMemoryWebdavClient(webdavConfig, server),
        ),
      ],
    );
    await tester.tap(
      find.descendant(
        of: find.byType(GroupedSidebar),
        matching: find.text('设置'),
      ),
    );
    await tester.pumpAndSettle();

    final scrollable = find.descendant(
      of: find.byType(SettingsPage),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(
      find.text('从备份恢复'),
      300,
      scrollable: scrollable,
    );
    await tester.drag(scrollable, const Offset(0, -120));
    await tester.pumpAndSettle();

    await tester.tap(find.text('从备份恢复'));
    await tester.pumpAndSettle();
  }

  Future<void> dismissBanners(WidgetTester tester) async {
    // 清理 BannerHost 定时器（成功 3s、失败 6s）。
    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();
  }

  group('BackupRestoreController.deleteBackup', () {
    test('删除成功后移除远端文件与列表项，且不刷新本地表情库计数（AC-V20-03/04）', () async {
      server.putFile('/backups/20260101-000001.zip', [1, 2, 3]);
      server.putFile('/backups/20260102-000002.zip', [4, 5, 6]);

      var libraryCountReads = 0;
      final container = ProviderContainer(
        overrides: [
          backupConfigStoreProvider.overrideWithValue(
            _MemoryBackupConfigStore(config, null),
          ),
          webdavClientFactoryProvider.overrideWithValue(
            (webdavConfig) => _InMemoryWebdavClient(webdavConfig, server),
          ),
          libraryResultCountProvider.overrideWith((ref) {
            libraryCountReads++;
            return Stream.value(2);
          }),
        ],
      );
      addTearDown(container.dispose);

      // 先订阅并读取一次本地计数作为基线。
      final sub = container.listen(libraryResultCountProvider, (_, _) {});
      addTearDown(sub.close);
      expect(libraryCountReads, 1);

      final controller = container.read(
        backupRestoreControllerProvider.notifier,
      );
      await controller.loadConfig();
      final listed = await controller.loadBackups();
      expect(listed.isSuccess, isTrue);
      expect(
        listed.value!.map((e) => e.name),
        ['20260102-000002.zip', '20260101-000001.zip'],
      );

      final target = listed.value!.first;
      final deleted = await controller.deleteBackup(target);
      expect(deleted.isSuccess, isTrue);
      expect(
        container.read(backupRestoreControllerProvider).phase,
        BackupPhase.idle,
      );
      expect(
        container
            .read(backupRestoreControllerProvider)
            .backups
            .map((e) => e.name),
        ['20260101-000001.zip'],
      );
      expect(server.files.containsKey('/backups/20260102-000002.zip'), isFalse);
      // 删除远端备份不得触发本地表情库数据失效。
      expect(libraryCountReads, 1);
    });

    test('删除失败时返回错误并保留列表，不出现假删除（AC-V20-04）', () async {
      server.putFile('/backups/20260101-000001.zip', [1, 2, 3]);
      server.putFile('/backups/20260102-000002.zip', [4, 5, 6]);

      final container = ProviderContainer(
        overrides: [
          backupConfigStoreProvider.overrideWithValue(
            _MemoryBackupConfigStore(config, null),
          ),
          webdavClientFactoryProvider.overrideWithValue(
            (webdavConfig) => _InMemoryWebdavClient(webdavConfig, server),
          ),
        ],
      );
      addTearDown(container.dispose);

      final controller = container.read(
        backupRestoreControllerProvider.notifier,
      );
      await controller.loadConfig();
      final listed = await controller.loadBackups();
      final target = listed.value!.first;

      server.deleteFailureStatusCode = 500;
      final deleted = await controller.deleteBackup(target);

      expect(deleted.isFailure, isTrue);
      expect(deleted.failure!.code, BackupErrorCode.unknown);
      expect(
        container.read(backupRestoreControllerProvider).phase,
        BackupPhase.idle,
      );
      expect(
        container.read(backupRestoreControllerProvider).lastError?.code,
        BackupErrorCode.unknown,
      );
      expect(
        container
            .read(backupRestoreControllerProvider)
            .backups
            .map((e) => e.name),
        ['20260102-000002.zip', '20260101-000001.zip'],
      );
      expect(server.files.containsKey('/backups/20260102-000002.zip'), isTrue);
    });

    test('未配置 WebDAV 时调用 deleteBackup 返回 invalidConfig', () async {
      final container = ProviderContainer(
        overrides: [
          backupConfigStoreProvider.overrideWithValue(
            _MemoryBackupConfigStore(null, null),
          ),
          webdavClientFactoryProvider.overrideWithValue(
            (webdavConfig) => _InMemoryWebdavClient(webdavConfig, server),
          ),
        ],
      );
      addTearDown(container.dispose);

      final controller = container.read(
        backupRestoreControllerProvider.notifier,
      );
      await controller.loadConfig();

      final result = await controller.deleteBackup(
        BackupListingEntry(
          name: '20260101-000001.zip',
          size: 3,
          modified: DateTime.utc(2026, 1, 1),
        ),
      );
      expect(result.isFailure, isTrue);
      expect(result.failure!.code, BackupErrorCode.invalidConfig);
    });
  });

  group('备份列表删除交互流（AC-V20-03 / AC-V20-04）', () {
    testWidgets('点击行尾删除按钮后取消：不删除远端文件且列表不变（AC-V20-03）', (tester) async {
      server.putFile('/backups/20260101-000001.zip', [1, 2, 3]);
      server.putFile('/backups/20260102-000002.zip', [4, 5, 6]);

      await openBackupListDialog(tester);

      expect(find.text('20260102-000002.zip'), findsOneWidget);
      expect(find.text('20260101-000001.zip'), findsOneWidget);

      final deleteButtons = find.descendant(
        of: find.byType(BackupFileTile),
        matching: find.byType(IconButton),
      );
      expect(deleteButtons, findsNWidgets(2));

      await tester.tap(deleteButtons.first);
      await tester.pumpAndSettle();

      // 二次确认框明确提示不可恢复与文件名。
      expect(find.text('删除远端备份？'), findsOneWidget);
      expect(
        find.text('将从 WebDAV 永久删除备份文件「20260102-000002.zip」，删除后不可恢复，不影响本地表情库。'),
        findsOneWidget,
      );

      // 点击取消：不删除，列表保持不变。
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();

      expect(find.text('删除远端备份？'), findsNothing);
      expect(find.text('20260102-000002.zip'), findsOneWidget);
      expect(find.text('20260101-000001.zip'), findsOneWidget);
      expect(server.files.containsKey('/backups/20260102-000002.zip'), isTrue);
      expect(find.text('已删除远端备份'), findsNothing);
    });

    testWidgets('确认删除后远端文件被删、列表刷新并提示成功（AC-V20-03）', (tester) async {
      server.putFile('/backups/20260101-000001.zip', [1, 2, 3]);
      server.putFile('/backups/20260102-000002.zip', [4, 5, 6]);

      await openBackupListDialog(tester);

      final deleteButtons = find.descendant(
        of: find.byType(BackupFileTile),
        matching: find.byType(IconButton),
      );
      await tester.tap(deleteButtons.first);
      await tester.pumpAndSettle();

      await tester.tap(find.text('删除'));
      await tester.pumpAndSettle();

      // 远端文件已删除、列表刷新、成功 Banner 展示。
      expect(server.files.containsKey('/backups/20260102-000002.zip'), isFalse);
      expect(server.files.containsKey('/backups/20260101-000001.zip'), isTrue);
      expect(find.text('20260102-000002.zip'), findsNothing);
      expect(find.text('20260101-000001.zip'), findsOneWidget);
      expect(find.text('已删除远端备份'), findsOneWidget);
      expect(find.byType(BannerHost), findsOneWidget);

      await dismissBanners(tester);
    });

    testWidgets('删除失败时提示错误且保留列表项（AC-V20-04）', (tester) async {
      server.putFile('/backups/20260101-000001.zip', [1, 2, 3]);
      server.putFile('/backups/20260102-000002.zip', [4, 5, 6]);

      await openBackupListDialog(tester);
      server.deleteFailureStatusCode = 403;

      final deleteButtons = find.descendant(
        of: find.byType(BackupFileTile),
        matching: find.byType(IconButton),
      );
      await tester.tap(deleteButtons.first);
      await tester.pumpAndSettle();

      await tester.tap(find.text('删除'));
      await tester.pumpAndSettle();

      // 失败提示展示、列表保留原项、远端文件仍存在。
      expect(find.text('认证失败，请检查用户名和密码'), findsOneWidget);
      expect(find.text('20260102-000002.zip'), findsOneWidget);
      expect(find.text('20260101-000001.zip'), findsOneWidget);
      expect(server.files.containsKey('/backups/20260102-000002.zip'), isTrue);

      await dismissBanners(tester);
    });

    testWidgets('删除最后一条备份后列表刷新为空态', (tester) async {
      server.putFile('/backups/20260101-000001.zip', [1, 2, 3]);

      await openBackupListDialog(tester);

      final deleteButton = find.descendant(
        of: find.byType(BackupFileTile),
        matching: find.byType(IconButton),
      );
      await tester.tap(deleteButton);
      await tester.pumpAndSettle();

      await tester.tap(find.text('删除'));
      await tester.pumpAndSettle();

      expect(find.text('已删除远端备份'), findsOneWidget);
      expect(find.text('备份目录为空'), findsOneWidget);

      await dismissBanners(tester);
    });
  });
}
