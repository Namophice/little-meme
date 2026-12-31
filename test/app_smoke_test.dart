import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/features/common/widgets/font_picker_panel.dart';

import 'support/pump_prism_app.dart';

void main() {
  // 加高视口，让首启字体面板的全部条目被构建（滚动视图惰性构建会截断断言）。
  const tallViewport = Size(800, 1500);

  testWidgets('first launch shows the language & font step', (tester) async {
    await pumpPrismApp(
      tester,
      initialValues: {'settings.locale': 'zh'},
      viewSize: tallViewport,
    );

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
    final preferences = await pumpPrismApp(
      tester,
      initialValues: {'settings.locale': 'zh'},
      viewSize: tallViewport,
    );

    await tester.tap(find.text('下一步'));
    await tester.pumpAndSettle();

    expect(find.text('表情存在你自己的设备里'), findsOneWidget);
    expect(preferences.getBool('onboarding.typography_completed'), isTrue);
  });

  testWidgets('switching language on step 1 applies immediately', (
    tester,
  ) async {
    await pumpPrismApp(
      tester,
      initialValues: {'settings.locale': 'zh'},
      viewSize: tallViewport,
    );

    // 中文界面下缺字的 Iosevka 默认隐藏；切换英文后在字体面板中滚动可见（D-F13）。
    expect(find.text('Iosevka Curly Medium'), findsNothing);

    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();

    expect(find.text('Choose language & font'), findsOneWidget);
    final fontScrollable = find.descendant(
      of: find.byType(FontPickerPanel),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(
      find.text('Iosevka Curly Medium'),
      120,
      scrollable: fontScrollable.first,
    );
    expect(find.text('Iosevka Curly Medium'), findsOneWidget);
  });

  testWidgets('skipping step 1 continues to intro pages', (tester) async {
    final preferences = await pumpPrismApp(
      tester,
      initialValues: {'settings.locale': 'zh'},
      viewSize: tallViewport,
    );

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
    final preferences = await pumpPrismApp(
      tester,
      initialValues: {'settings.locale': 'zh'},
      viewSize: tallViewport,
    );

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
    await pumpPrismApp(tester);

    expect(find.text('还没有表情'), findsOneWidget);
    expect(find.text('导入表情'), findsWidgets);
    expect(find.text('在线搜索'), findsOneWidget);
    expect(find.text('标签管理'), findsNothing);
    expect(find.text('设置'), findsOneWidget);
  });
}
