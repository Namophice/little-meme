import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/prism_ui.dart' show NavigationDock;
import 'package:shared_preferences/shared_preferences.dart';

import 'support/pump_prism_app.dart';

/// 设置页“语言与字体”分组的交互测试（T-F06）。
void main() {
  Future<SharedPreferences> pumpShell(WidgetTester tester) async {
    return pumpPrismApp(tester);
  }

  testWidgets('settings shows language & font section with current values', (
    tester,
  ) async {
    await pumpShell(tester);

    await tester.tap(
      find.descendant(
        of: find.byType(NavigationDock),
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
          of: find.byType(NavigationDock),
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
    final preferences = await pumpPrismApp(
      tester,
      initialValues: {
        'settings.locale': 'zh',
        'settings.font_source': 'bundled',
        'settings.font_family': 'Iosevka Curly Medium',
        'settings.font_language': 'zh',
        'onboarding.completed': true,
      },
    );

    await tester.tap(
      find.descendant(
        of: find.byType(NavigationDock),
        matching: find.text('设置'),
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('恢复默认字体'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('恢复默认字体'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('已恢复默认字体'), findsOneWidget);
    expect(preferences.getString('settings.font_family'), isNull);
    expect(find.text('Noto Sans SC（开发者）'), findsOneWidget);

    // 清掉 Banner 定时器。
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  testWidgets('language dialog switches to English immediately', (
    tester,
  ) async {
    await pumpShell(tester);

    await tester.tap(
      find.descendant(
        of: find.byType(NavigationDock),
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
