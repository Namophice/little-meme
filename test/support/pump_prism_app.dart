import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/app/app.dart';
import 'package:little_meme/app/startup_tasks.dart';
import 'package:little_meme/core/db/app_database.dart' show Meme;
import 'package:little_meme/core/db/daos/tag_dao.dart';
import 'package:little_meme/core/db/database_providers.dart';
import 'package:little_meme/features/backup/backup_providers.dart'
    show secureCredentialStoreProvider;
import 'package:little_meme/features/backup/data/backup_config_store.dart'
    show SecureCredentialStore;
import 'package:little_meme/features/library/application/library_filter_controller.dart';
import 'package:little_meme/core/storage/app_paths.dart';
import 'package:little_meme/core/storage/storage_providers.dart';
import 'package:little_meme/features/library/application/library_grid.dart';
import 'package:little_meme/features/settings/application/settings_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:visibility_detector/visibility_detector.dart';

import 'font_test_fakes.dart';
import 'takeout_test_fakes.dart';

/// 测试用静态路径，避免 widget 测试中的真实文件 I/O（FakeAsync 会挂起）。
AppPaths testAppPaths() => AppPaths(
  root: Directory('/tmp/little_meme_test_root'),
  memes: Directory('/tmp/little_meme_test_root/memes'),
  thumbs: Directory('/tmp/little_meme_test_root/thumbs'),
  tmp: Directory('/tmp/little_meme_test_root/tmp'),
  logs: Directory('/tmp/little_meme_test_root/logs'),
);

/// 内存版系统安全存储：避免 widget 测试触达真实平台插件。
class MemorySecureCredentialStore implements SecureCredentialStore {
  final Map<String, String> _values = {};

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, String value) async => _values[key] = value;

  @override
  Future<void> delete(String key) async => _values.remove(key);
}

/// 完整应用壳的标准 Provider 覆盖：偏好、静态路径、假字体与空数据源。
///
/// [memeCount] 与 [gridMemes] 供网格 / 库页测试注入非空数据。
List<Override> standardAppOverrides(
  SharedPreferences preferences, {
  int memeCount = 0,
  List<Meme> gridMemes = const [],
  List<TagWithCount> tagSummaries = const [],
  bool useRealGrid = false,
  FakeHotkeyService? hotkey,
  FakeTrayService? tray,
  FakeWindowModeService? windowMode,
}) => [
  sharedPreferencesProvider.overrideWithValue(preferences),
  appPathsProvider.overrideWithValue(testAppPaths()),
  secureCredentialStoreProvider.overrideWithValue(
    MemorySecureCredentialStore(),
  ),
  memeCountProvider.overrideWithValue(AsyncData<int>(memeCount)),
  tagSummariesProvider.overrideWithValue(
    AsyncData<List<TagWithCount>>(tagSummaries),
  ),
  // 网格与启动任务在 widget 测试中不走真实 DB / 文件 I/O；网格数据固定为
  // 注入列表，但 filter 跟随真实筛选状态，避免旧数据被误判过期。
  // [useRealGrid] 时保留真实分页 provider（配合内存数据库注入）。
  if (!useRealGrid)
    libraryGridProvider.overrideWith((ref) {
      final filter = ref.watch(
        libraryFilterControllerProvider.select(
          (state) => state.toMemeFilter(),
        ),
      );
      return Stream.value(
        LibraryGridData(memes: gridMemes, hasMore: false, filter: filter),
      );
    }),
  if (!useRealGrid)
    libraryResultCountProvider.overrideWithValue(AsyncData<int>(memeCount)),
  startupTasksProvider.overrideWithValue(_NoopStartupTasks()),
  ...fontTestOverrides(),
  // M4 桌面服务在 widget 测试中一律走假件，不触达真实插件（FakeAsync 会挂起）。
  // 需要断言的测试可传入具名假件；riverpod 3 禁止重复 override，统一在此注入。
  ...takeoutTestOverrides(
    hotkey: hotkey ?? FakeHotkeyService(),
    tray: tray ?? FakeTrayService(),
    windowMode: windowMode ?? FakeWindowModeService(),
  ),
];

class _NoopStartupTasks implements StartupTasks {
  @override
  Future<void> run() async {}
}

/// 初始化偏好 mock 并 pump 完整应用。
///
/// `LittleMemeApp` 内部已含 `PrismApp` 与 `ViewScope`；`viewSize` 用于控制
/// 三档导航断点（<840 移动 dock / 840–1080 图标轨 / ≥1080 分组侧栏）。
Future<SharedPreferences> pumpPrismApp(
  WidgetTester tester, {
  Map<String, Object> initialValues = const {
    'settings.locale': 'zh',
    'onboarding.completed': true,
  },
  List<Override> extraOverrides = const [],
  int memeCount = 0,
  List<Meme> gridMemes = const [],
  List<TagWithCount> tagSummaries = const [],
  bool useRealGrid = false,
  FakeHotkeyService? hotkey,
  FakeTrayService? tray,
  FakeWindowModeService? windowMode,
  Size? viewSize,
  bool settle = true,
}) async {
  SharedPreferences.setMockInitialValues(initialValues);
  // 可见性上报定时器置零：动图瓦片的 VisibilityDetector 不在收尾残留计时器。
  VisibilityDetectorController.instance.updateInterval = Duration.zero;
  final preferences = await SharedPreferences.getInstance();
  if (viewSize != null) {
    tester.view.physicalSize = viewSize;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...standardAppOverrides(
          preferences,
          memeCount: memeCount,
          gridMemes: gridMemes,
          tagSummaries: tagSummaries,
          useRealGrid: useRealGrid,
          hotkey: hotkey,
          tray: tray,
          windowMode: windowMode,
        ),
        ...extraOverrides,
      ],
      child: const LittleMemeApp(),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  }
  return preferences;
}
