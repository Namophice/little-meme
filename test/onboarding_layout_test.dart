import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/app/widgets/brand_mark.dart';
import 'package:prism_ui/prism_ui.dart' show AppBar;

import 'support/pump_prism_app.dart';

/// 引导页全部 4 步纵向布局测试（Issue #46 / FR-V20-04 / AC-V20-05 / AC-V20-06）。
void main() {
  void expectLogoBelowHeader(WidgetTester tester) {
    final brandRect = tester.getRect(find.byType(BrandMark));
    final appBarRect = tester.getRect(find.byType(AppBar));
    final titleRect = tester.getRect(find.text('Little Meme'));
    final skipFinder = find.text('跳过').evaluate().isNotEmpty
        ? find.text('跳过')
        : find.text('Skip');
    final skipRect = tester.getRect(skipFinder);

    // logo 位于顶部 header 行（Little Meme 标题 + 跳过按钮）下方，二者不在同一水平线（AC-V20-05）。
    expect(brandRect.top, greaterThanOrEqualTo(skipRect.bottom));
    expect(brandRect.top, greaterThanOrEqualTo(titleRect.bottom));
    expect(brandRect.top, greaterThanOrEqualTo(appBarRect.bottom));
  }

  void expectVerticallyCenteredInRemainingHeight(
    WidgetTester tester,
    Size viewport,
  ) {
    final brandRect = tester.getRect(find.byType(BrandMark));
    final appBarRect = tester.getRect(find.byType(AppBar));
    final nextTextFinder = find.text('下一步').evaluate().isNotEmpty
        ? find.text('下一步')
        : find.text('开始使用');
    final nextButtonRect = tester.getRect(find.ancestor(
      of: nextTextFinder,
      matching: find.byType(SizedBox),
    ).last);

    final groupCenterY = (brandRect.top + nextButtonRect.bottom) / 2;
    final remainingCenterY = (appBarRect.bottom + viewport.height) / 2;

    // 内容组在 header 下方剩余高度内垂直居中（容差 24 dp，AC-V20-06）。
    expect((groupCenterY - remainingCenterY).abs(), lessThanOrEqualTo(24));
  }

  testWidgets('高视口（800×1500）下 logo 位于 header 下方且整组居中（AC-V20-05/06）', (tester) async {
    const viewport = Size(800, 1500);
    await pumpPrismApp(
      tester,
      initialValues: {'settings.locale': 'zh'},
      viewSize: viewport,
    );

    expectLogoBelowHeader(tester);
    expectVerticallyCenteredInRemainingHeight(tester, viewport);
    expect(tester.takeException(), isNull);
  });

  testWidgets('桌面视口（1400×900）下 logo 位于 header 下方且整组居中（AC-V20-05/06）', (tester) async {
    const viewport = Size(1400, 900);
    await pumpPrismApp(
      tester,
      initialValues: {'settings.locale': 'zh'},
      viewSize: viewport,
    );

    expectLogoBelowHeader(tester);
    expectVerticallyCenteredInRemainingHeight(tester, viewport);
    expect(tester.takeException(), isNull);
  });

  testWidgets('移动视口（360×640）下 logo 位于 header 下方、整组居中且无溢出（AC-V20-06）', (tester) async {
    const viewport = Size(360, 640);
    await pumpPrismApp(
      tester,
      initialValues: {'settings.locale': 'zh'},
      viewSize: viewport,
    );

    expectLogoBelowHeader(tester);
    expectVerticallyCenteredInRemainingHeight(tester, viewport);
    expect(tester.takeException(), isNull);
  });

  testWidgets('极小视口（360×520）下无溢出且「下一步」可滚动到可见并点击（R-V20-04）', (tester) async {
    const viewport = Size(360, 520);
    await pumpPrismApp(
      tester,
      initialValues: {'settings.locale': 'zh'},
      viewSize: viewport,
    );

    expectLogoBelowHeader(tester);
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(find.text('下一步'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('下一步'));
    await tester.pumpAndSettle();

    expect(find.text('表情存在你自己的设备里'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('全部 4 步引导中 logo 均位于顶部 header 下方（AC-V20-05 / AC-V20-06）', (tester) async {
    const viewport = Size(1400, 900);
    await pumpPrismApp(
      tester,
      initialValues: {'settings.locale': 'zh'},
      viewSize: viewport,
    );

    // 第 1 步：语言与字体。
    expect(find.text('选择语言与字体'), findsOneWidget);
    expectLogoBelowHeader(tester);

    // 第 1 步跳过 → 第 2 步：本地优先。
    await tester.tap(find.text('跳过'));
    await tester.pumpAndSettle();
    expect(find.text('表情存在你自己的设备里'), findsOneWidget);
    expectLogoBelowHeader(tester);
    expectVerticallyCenteredInRemainingHeight(tester, viewport);

    // 下一步 → 第 3 步：导入。
    await tester.tap(find.text('下一步'));
    await tester.pumpAndSettle();
    expect(find.text('一次导入，自动去重'), findsOneWidget);
    expectLogoBelowHeader(tester);
    expectVerticallyCenteredInRemainingHeight(tester, viewport);

    // 下一步 → 第 4 步：标签。
    await tester.tap(find.text('下一步'));
    await tester.pumpAndSettle();
    expect(find.text('用标签快速找图'), findsOneWidget);
    expectLogoBelowHeader(tester);
    expectVerticallyCenteredInRemainingHeight(tester, viewport);
    expect(find.text('开始使用'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('窄屏英文（360×640）引导页全部 4 步无溢出且 logo 位于 header 下方', (tester) async {
    const viewport = Size(360, 640);
    await pumpPrismApp(
      tester,
      initialValues: {'settings.locale': 'en'},
      viewSize: viewport,
    );

    expectLogoBelowHeader(tester);
    expect(tester.takeException(), isNull);

    // 第 1 步跳过 → 第 2 步。
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expectLogoBelowHeader(tester);
    expect(tester.takeException(), isNull);

    // 第 2 步 → 第 3 步。
    await tester.ensureVisible(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expectLogoBelowHeader(tester);
    expect(tester.takeException(), isNull);

    // 第 3 步 → 第 4 步。
    await tester.ensureVisible(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expectLogoBelowHeader(tester);
    expect(tester.takeException(), isNull);
  });
}
