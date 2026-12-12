import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/app/app.dart';
import 'package:little_meme/app/app_shell.dart';
import 'package:little_meme/app/l10n/generated/app_localizations.dart';
import 'package:little_meme/app/theme/app_theme.dart';
import 'package:little_meme/core/db/daos/tag_dao.dart';
import 'package:little_meme/core/db/database_providers.dart';
import 'package:little_meme/core/storage/app_paths.dart';
import 'package:little_meme/core/storage/storage_providers.dart';
import 'package:little_meme/features/settings/application/settings_controller.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/font_test_fakes.dart';

void main() {
  // 加高视口，让首启字体面板的全部条目被构建（滚动视图惰性构建会截断断言）。
  void useTallViewport(WidgetTester tester) {
    tester.view.physicalSize = const Size(800, 1500);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets('first launch shows the language & font step', (tester) async {
    useTallViewport(tester);
    SharedPreferences.setMockInitialValues({'settings.locale': 'zh'});
    final preferences = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(preferences),
          ...fontTestOverrides(),
        ],
        child: const LittleMemeApp(),
      ),
    );
    await tester.pumpAndSettle();

    // 引导第 1 步：语言与字体（FR-F01）。
    expect(find.text('选择语言与字体'), findsOneWidget);
    expect(find.text('界面语言'), findsOneWidget);
    expect(find.text('简体中文'), findsOneWidget);
    expect(find.text('English'), findsOneWidget);
    expect(find.text('开发者字体'), findsOneWidget);
    expect(find.text('下一步'), findsOneWidget);
    expect(find.text('跳过'), findsOneWidget);
  });

  testWidgets('confirming step 1 advances to intro pages', (tester) async {
    useTallViewport(tester);
    SharedPreferences.setMockInitialValues({'settings.locale': 'zh'});
    final preferences = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(preferences),
          ...fontTestOverrides(),
        ],
        child: const LittleMemeApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('下一步'));
    await tester.pumpAndSettle();

    expect(find.text('表情存在你自己的设备里'), findsOneWidget);
    expect(preferences.getBool('onboarding.typography_completed'), isTrue);
  });

  testWidgets('switching language on step 1 applies immediately', (
    tester,
  ) async {
    useTallViewport(tester);
    SharedPreferences.setMockInitialValues({'settings.locale': 'zh'});
    final preferences = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(preferences),
          ...fontTestOverrides(),
        ],
        child: const LittleMemeApp(),
      ),
    );
    await tester.pumpAndSettle();

    // 中文界面下缺字的 Iosevka 默认隐藏；切换英文后可见（D-F13）。
    expect(find.text('Iosevka Curly Medium'), findsNothing);

    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();

    expect(find.text('Choose language & font'), findsOneWidget);
    expect(find.text('Iosevka Curly Medium'), findsOneWidget);
  });

  testWidgets('skipping step 1 continues to intro pages', (tester) async {
    useTallViewport(tester);
    SharedPreferences.setMockInitialValues({'settings.locale': 'zh'});
    final preferences = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(preferences),
          ...fontTestOverrides(),
        ],
        child: const LittleMemeApp(),
      ),
    );
    await tester.pumpAndSettle();

    // 第 1 步跳过：使用默认语言与字体，继续功能介绍（§6.1）。
    await tester.tap(find.text('跳过'));
    await tester.pumpAndSettle();

    expect(find.text('表情存在你自己的设备里'), findsOneWidget);
    expect(preferences.getBool('onboarding.typography_completed'), isTrue);
    expect(preferences.getBool('onboarding.completed') ?? false, isFalse);
    // 跳过后不保存字体选择（使用配置默认字体）。
    expect(preferences.getString('settings.font_family'), isNull);
  });

  testWidgets('skipping intro pages enters the app shell', (tester) async {
    useTallViewport(tester);
    SharedPreferences.setMockInitialValues({'settings.locale': 'zh'});
    final preferences = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(preferences),
          appPathsProvider.overrideWithValue(_testPaths()),
          memeCountProvider.overrideWithValue(const AsyncData<int>(0)),
          tagSummariesProvider.overrideWithValue(
            const AsyncData<List<TagWithCount>>([]),
          ),
          ...fontTestOverrides(),
        ],
        child: const LittleMemeApp(),
      ),
    );
    await tester.pumpAndSettle();

    // 第 1 步跳过 → 功能介绍页。
    await tester.tap(find.text('跳过'));
    await tester.pumpAndSettle();
    // 功能介绍页跳过 → 主界面。
    await tester.tap(find.text('跳过'));
    await tester.pumpAndSettle();

    expect(find.text('还没有表情'), findsOneWidget);
    expect(preferences.getBool('onboarding.completed'), isTrue);
    expect(preferences.getBool('onboarding.typography_completed'), isTrue);
  });

  testWidgets('app shell renders the empty library', (tester) async {
    SharedPreferences.setMockInitialValues({'settings.locale': 'zh'});
    final preferences = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(preferences),
          appPathsProvider.overrideWithValue(_testPaths()),
          memeCountProvider.overrideWithValue(const AsyncData<int>(0)),
          tagSummariesProvider.overrideWithValue(
            const AsyncData<List<TagWithCount>>([]),
          ),
          ...fontTestOverrides(),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('zh'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          home: const AppShell(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('还没有表情'), findsOneWidget);
    expect(find.text('导入表情'), findsWidgets);
    expect(find.text('标签管理'), findsOneWidget);
    expect(find.text('设置'), findsOneWidget);
  });
}

AppPaths _testPaths() => AppPaths(
  root: Directory('/tmp/little_meme_test_root'),
  memes: Directory('/tmp/little_meme_test_root/memes'),
  thumbs: Directory('/tmp/little_meme_test_root/thumbs'),
  tmp: Directory('/tmp/little_meme_test_root/tmp'),
  logs: Directory('/tmp/little_meme_test_root/logs'),
);
