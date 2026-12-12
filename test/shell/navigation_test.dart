import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/app/shell/app_dock.dart';
import 'package:little_meme/app/shell/grouped_sidebar.dart';
import 'package:little_meme/features/settings/presentation/settings_page.dart';
import 'package:prism_ui/prism_ui.dart' show NavigationDock, NavigationSidebar;

import '../support/pump_prism_app.dart';

/// 外壳导航测试（T-V03）：三档断点、状态保持、导入动作与侧栏折叠持久化。
void main() {
  const wide = Size(1400, 900);
  const medium = Size(960, 900);
  const narrow = Size(400, 800);

  Finder dockItem(String label) => find.descendant(
    of: find.byType(NavigationDock),
    matching: find.text(label),
  );

  /// 侧栏“标签”分组头（CollapsibleHeader 用富文本渲染为“标签 (N)”）。
  Finder tagGroupHeader() => find.descendant(
    of: find.byType(GroupedSidebar),
    matching: find.textContaining(RegExp(r'^标签 \(')),
  );

  testWidgets('wide screens show the grouped sidebar and switch sections', (
    tester,
  ) async {
    await pumpPrismApp(tester, viewSize: wide);

    expect(find.byType(GroupedSidebar), findsOneWidget);
    expect(find.byType(NavigationDock), findsNothing);

    // 切到标签管理页。
    await tester.tap(
      find.descendant(
        of: find.byType(GroupedSidebar),
        matching: find.text('标签管理'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('还没有标签'), findsOneWidget);

    // 切到设置页。
    await tester.tap(
      find.descendant(
        of: find.byType(GroupedSidebar),
        matching: find.text('设置'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('主题色'), findsOneWidget);
  });

  testWidgets('medium screens show the icon rail', (tester) async {
    await pumpPrismApp(tester, viewSize: medium);

    expect(find.byType(NavigationSidebar), findsOneWidget);
    expect(find.byType(GroupedSidebar), findsNothing);
    expect(find.byType(NavigationDock), findsNothing);
  });

  testWidgets('narrow screens show the dock', (tester) async {
    await pumpPrismApp(tester, viewSize: narrow);

    expect(find.byType(AppDock), findsOneWidget);
    expect(find.byType(GroupedSidebar), findsNothing);
    expect(find.byType(NavigationSidebar), findsNothing);
  });

  testWidgets('switching sections keeps page scroll state', (tester) async {
    await pumpPrismApp(tester, viewSize: narrow);

    await tester.tap(dockItem('设置'));
    await tester.pumpAndSettle();

    final settingsScroll = find.descendant(
      of: find.byType(SettingsPage),
      matching: find.byType(Scrollable),
    );
    await tester.drag(settingsScroll, const Offset(0, -600));
    await tester.pumpAndSettle();
    final offsetBefore = tester
        .state<ScrollableState>(settingsScroll)
        .position
        .pixels;
    expect(offsetBefore, greaterThan(0));

    // 切到表情库再切回：IndexedStack 应保留滚动位置。
    await tester.tap(dockItem('表情库'));
    await tester.pumpAndSettle();
    await tester.tap(dockItem('设置'));
    await tester.pumpAndSettle();

    final offsetAfter = tester
        .state<ScrollableState>(
          find.descendant(
            of: find.byType(SettingsPage),
            matching: find.byType(Scrollable),
          ),
        )
        .position
        .pixels;
    expect(offsetAfter, offsetBefore);
  });

  testWidgets('import action opens the sheet without changing the section', (
    tester,
  ) async {
    await pumpPrismApp(tester, viewSize: narrow);

    await tester.tap(dockItem('导入表情'));
    await tester.pumpAndSettle();

    // 导入 sheet 出现，库页保持在原位（未切换段）。
    expect(find.text('从目录导入'), findsOneWidget);
    expect(find.text('还没有表情'), findsOneWidget);

    // 点顶部遮罩关闭 sheet；未选来源时不弹 Banner，选中段不变。
    await tester.tapAt(const Offset(200, 100));
    await tester.pumpAndSettle();

    expect(find.text('从目录导入'), findsNothing);
    expect(find.text('还没有表情'), findsOneWidget);
    expect(find.text('导入流水线将在 M2 实现'), findsNothing);
  });

  testWidgets('sidebar tag group collapse persists across restarts', (
    tester,
  ) async {
    final preferences = await pumpPrismApp(tester, viewSize: wide);

    // 展开态：筛选行可见。
    expect(find.text('全部'), findsOneWidget);
    expect(find.text('收藏'), findsOneWidget);

    await tester.tap(tagGroupHeader());
    await tester.pumpAndSettle();

    // 折叠后筛选行消失，布尔键持久化（D-V09）。
    expect(find.text('全部'), findsNothing);
    expect(find.text('收藏'), findsNothing);
    expect(preferences.getBool('settings.sidebar_tags_collapsed'), isTrue);
  });

  testWidgets('sidebar tag group stays collapsed after a restart', (
    tester,
  ) async {
    await pumpPrismApp(
      tester,
      initialValues: {
        'settings.locale': 'zh',
        'onboarding.completed': true,
        'settings.sidebar_tags_collapsed': true,
      },
      viewSize: wide,
    );

    expect(find.text('全部'), findsNothing);
    expect(find.text('收藏'), findsNothing);

    // 重新展开恢复筛选行。
    await tester.tap(tagGroupHeader());
    await tester.pumpAndSettle();
    expect(find.text('全部'), findsOneWidget);
  });
}
