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
import 'package:little_meme/core/storage/app_paths.dart';
import 'package:little_meme/core/storage/storage_providers.dart';
import 'package:little_meme/features/library/application/library_grid.dart';
import 'package:little_meme/features/settings/application/settings_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'font_test_fakes.dart';

/// 测试用静态路径，避免 widget 测试中的真实文件 I/O（FakeAsync 会挂起）。
AppPaths testAppPaths() => AppPaths(
  root: Directory('/tmp/little_meme_test_root'),
  memes: Directory('/tmp/little_meme_test_root/memes'),
  thumbs: Directory('/tmp/little_meme_test_root/thumbs'),
  tmp: Directory('/tmp/little_meme_test_root/tmp'),
  logs: Directory('/tmp/little_meme_test_root/logs'),
);

/// 完整应用壳的标准 Provider 覆盖：偏好、静态路径、假字体与空数据源。
///
/// [memeCount] 与 [gridMemes] 供网格 / 库页测试注入非空数据。
List<Override> standardAppOverrides(
  SharedPreferences preferences, {
  int memeCount = 0,
  List<Meme> gridMemes = const [],
}) => [
  sharedPreferencesProvider.overrideWithValue(preferences),
  appPathsProvider.overrideWithValue(testAppPaths()),
  memeCountProvider.overrideWithValue(AsyncData<int>(memeCount)),
  tagSummariesProvider.overrideWithValue(
    const AsyncData<List<TagWithCount>>([]),
  ),
  // 网格与启动任务在 widget 测试中不走真实 DB / 文件 I/O。
  libraryGridProvider.overrideWithValue(AsyncData<List<Meme>>(gridMemes)),
  startupTasksProvider.overrideWithValue(_NoopStartupTasks()),
  ...fontTestOverrides(),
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
  Size? viewSize,
  bool settle = true,
}) async {
  SharedPreferences.setMockInitialValues(initialValues);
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
