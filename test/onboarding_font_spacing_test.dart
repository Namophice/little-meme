import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/features/common/widgets/font_picker_panel.dart';
import 'package:prism_ui/prism_ui.dart' show Card;

import 'support/pump_prism_app.dart';

/// 引导页字体列表项 8 dp 垂直间隔测试（Issue #42 / FR-V20-01 / AC-V20-01）。
void main() {
  const tallViewport = Size(800, 1500);

  Future<void> revealAllFontCards(WidgetTester tester) async {
    final panel = find.byType(FontPickerPanel);
    final scrollable = find.descendant(
      of: panel,
      matching: find.byType(Scrollable),
    );
    // 先将字体面板滚至底部，确保开发者字体与通用字体条目全部被 SliverToBoxAdapter 构建。
    await tester.drag(scrollable.first, const Offset(0, -600));
    await tester.pumpAndSettle();
  }

  testWidgets('引导页第 1 步通用字体相邻项间距为 8 dp（AC-V20-01）', (tester) async {
    await pumpPrismApp(
      tester,
      initialValues: {'settings.locale': 'zh'},
      viewSize: tallViewport,
    );

    final panel = find.byType(FontPickerPanel);
    expect(panel, findsOneWidget);
    await revealAllFontCards(tester);

    final cards = find.descendant(of: panel, matching: find.byType(Card));
    expect(cards, findsNWidgets(4)); // 1 开发者字体（Noto Sans SC）+ 3 通用字体。

    final rects = [
      for (var index = 0; index < cards.evaluate().length; index++)
        tester.getRect(cards.at(index)),
    ];

    // 相邻通用字体项（衬线 / 等宽）之间间距应为 8 dp。
    expect(rects[2].top - rects[1].bottom, closeTo(8.0, 0.01));
    expect(rects[3].top - rects[2].bottom, closeTo(8.0, 0.01));
  });

  testWidgets('引导页第 1 步开发者字体相邻项间距为 8 dp（AC-V20-01）', (tester) async {
    await pumpPrismApp(
      tester,
      initialValues: {'settings.locale': 'en'},
      viewSize: tallViewport,
    );

    final panel = find.byType(FontPickerPanel);
    expect(panel, findsOneWidget);
    await revealAllFontCards(tester);

    final cards = find.descendant(of: panel, matching: find.byType(Card));
    expect(cards, findsNWidgets(5)); // 2 开发者字体 + 3 通用字体。

    final rects = [
      for (var index = 0; index < cards.evaluate().length; index++)
        tester.getRect(cards.at(index)),
    ];

    // 开发者字体两项（Noto Sans SC / Iosevka Curly Medium）与通用字体相邻项间距均为 8 dp。
    expect(rects[1].top - rects[0].bottom, closeTo(8.0, 0.01));
    expect(rects[3].top - rects[2].bottom, closeTo(8.0, 0.01));
    expect(rects[4].top - rects[3].bottom, closeTo(8.0, 0.01));
  });
}
