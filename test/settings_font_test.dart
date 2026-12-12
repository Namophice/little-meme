import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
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

/// 设置页“语言与字体”分组的交互测试（T-F06）。

/// 与 LittleMemeApp 相同的 locale 注入，让语言切换在测试中立即生效。
class _TestApp extends ConsumerWidget {
  const _TestApp({required this.home});

  final Widget home;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsControllerProvider);
    return MaterialApp(
      theme: AppTheme.light(),
      locale: Locale(settings.locale),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      home: home,
    );
  }
}

void main() {
  Future<SharedPreferences> pumpShell(WidgetTester tester) async {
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
        child: const _TestApp(home: AppShell()),
      ),
    );
    await tester.pumpAndSettle();
    return preferences;
  }

  testWidgets('settings shows language & font section with current values', (
    tester,
  ) async {
    await pumpShell(tester);

    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('设置'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('语言与字体'), findsOneWidget);
    expect(find.text('界面语言'), findsOneWidget);
    expect(find.text('简体中文'), findsOneWidget);
    expect(find.text('Noto Sans SC（开发者）'), findsOneWidget);
    expect(find.text('恢复默认字体'), findsOneWidget);
  });

  testWidgets(
    'font picker dialog can select a missing-glyph font via show-all',
    (tester) async {
      final preferences = await pumpShell(tester);

      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('设置'),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('应用字体'));
      await tester.pumpAndSettle();

      expect(find.text('选择字体'), findsOneWidget);
      // 中文界面下 Iosevka 缺字默认隐藏。
      expect(find.text('Iosevka Curly Medium'), findsNothing);

      await tester.tap(find.text('显示全部字体'));
      await tester.pumpAndSettle();
      expect(find.text('Iosevka Curly Medium'), findsOneWidget);

      await tester.tap(find.text('Iosevka Curly Medium'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('使用此字体'));
      await tester.pumpAndSettle();

      // 用户主动选择的缺字字体被保留（D-F13）。
      expect(find.text('Iosevka Curly Medium（开发者）'), findsOneWidget);
      expect(
        preferences.getString('settings.font_family'),
        'Iosevka Curly Medium',
      );
      expect(preferences.getString('settings.font_source'), 'bundled');
    },
  );

  testWidgets('restore default font clears the saved choice', (tester) async {
    SharedPreferences.setMockInitialValues({
      'settings.locale': 'zh',
      'settings.font_source': 'bundled',
      'settings.font_family': 'Iosevka Curly Medium',
      'settings.font_language': 'zh',
    });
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
        child: const _TestApp(home: AppShell()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('设置'),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('恢复默认字体'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('已恢复默认字体'), findsOneWidget);
    expect(preferences.getString('settings.font_family'), isNull);
    expect(find.text('Noto Sans SC（开发者）'), findsOneWidget);

    // 清掉 SnackBar 定时器。
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  testWidgets('language dialog switches to English immediately', (
    tester,
  ) async {
    await pumpShell(tester);

    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('设置'),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('界面语言'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();

    expect(find.text('Settings'), findsWidgets);
    expect(find.text('Language & font'), findsOneWidget);
    expect(find.text('Noto Sans SC（Bundled）'), findsOneWidget);
  });
}

AppPaths _testPaths() => AppPaths(
  root: Directory('/tmp/little_meme_test_root'),
  memes: Directory('/tmp/little_meme_test_root/memes'),
  thumbs: Directory('/tmp/little_meme_test_root/thumbs'),
  tmp: Directory('/tmp/little_meme_test_root/tmp'),
  logs: Directory('/tmp/little_meme_test_root/logs'),
);
