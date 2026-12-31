import 'package:flutter/foundation.dart'
    show debugDefaultTargetPlatformOverride, TargetPlatform;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/app/shell/app_dock.dart';
import 'package:little_meme/app/shell/grouped_sidebar.dart';
import 'package:little_meme/features/import/presentation/import_wizard.dart';
import 'package:little_meme/features/settings/presentation/settings_page.dart';
import 'package:little_meme/platform/file_picker_service.dart';
import 'package:prism_ui/prism_ui.dart' show NavigationDock, NavigationSidebar;

import '../support/pump_prism_app.dart';

/// 外壳导航测试（T-V03 / FR-TS-01 / FR-TS-03 / AC-TS-01 / AC-TS-03）：
/// 三档断点、3 项导航、状态保持与导入动作。
void main() {
  const wide = Size(1400, 900);
  const medium = Size(960, 900);
  const narrow = Size(400, 800);

  Finder dockItem(String label) => find.descendant(
    of: find.byType(NavigationDock),
    matching: find.text(label),
  );

  testWidgets('wide screens show the grouped sidebar without tags and switch sections', (
    tester,
  ) async {
    await pumpPrismApp(tester, viewSize: wide);

    expect(find.byType(GroupedSidebar), findsOneWidget);
    expect(find.byType(NavigationDock), findsNothing);

    // 侧栏仅保留 表情库 / 导入表情 / 设置，无「标签管理」与标签分组（AC-TS-03）。
    final sidebar = find.byType(GroupedSidebar);
    expect(find.descendant(of: sidebar, matching: find.text('表情库')), findsOneWidget);
    expect(find.descendant(of: sidebar, matching: find.text('导入表情')), findsOneWidget);
    expect(find.descendant(of: sidebar, matching: find.text('设置')), findsOneWidget);
    expect(find.descendant(of: sidebar, matching: find.text('标签管理')), findsNothing);
    expect(find.descendant(of: sidebar, matching: find.text('收藏')), findsNothing);
    expect(
      find.descendant(
        of: sidebar,
        matching: find.textContaining(RegExp(r'^标签')),
      ),
      findsNothing,
    );

    // 切到设置页再切回表情库。
    await tester.tap(
      find.descendant(
        of: sidebar,
        matching: find.text('设置'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('主题色'), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: sidebar,
        matching: find.text('表情库'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('还没有表情'), findsOneWidget);
  });

  testWidgets('medium screens show the 3-item icon rail without tags', (tester) async {
    await pumpPrismApp(tester, viewSize: medium);

    expect(find.byType(NavigationSidebar), findsOneWidget);
    expect(find.byType(GroupedSidebar), findsNothing);
    expect(find.byType(NavigationDock), findsNothing);

    final rail = find.byType(NavigationSidebar);
    expect(find.descendant(of: rail, matching: find.text('表情库')), findsOneWidget);
    expect(find.descendant(of: rail, matching: find.text('导入表情')), findsOneWidget);
    expect(find.descendant(of: rail, matching: find.text('设置')), findsOneWidget);
    expect(find.descendant(of: rail, matching: find.text('标签管理')), findsNothing);
  });

  testWidgets('narrow screens show the 3-item dock with import centered (AC-TS-01)', (
    tester,
  ) async {
    await pumpPrismApp(tester, viewSize: narrow);

    expect(find.byType(AppDock), findsOneWidget);
    expect(find.byType(GroupedSidebar), findsNothing);
    expect(find.byType(NavigationSidebar), findsNothing);

    // 移动 dock 仅留 表情库 / 导入表情 / 设置 3 项，无「标签管理」且导入居中（D-TS-05）。
    final dock = find.byType(NavigationDock);
    expect(find.descendant(of: dock, matching: find.text('表情库')), findsOneWidget);
    expect(find.descendant(of: dock, matching: find.text('导入表情')), findsOneWidget);
    expect(find.descendant(of: dock, matching: find.text('设置')), findsOneWidget);
    expect(find.descendant(of: dock, matching: find.text('标签管理')), findsNothing);

    final libraryRect = tester.getRect(dockItem('表情库'));
    final importRect = tester.getRect(dockItem('导入表情'));
    final settingsRect = tester.getRect(dockItem('设置'));
    expect(libraryRect.right, lessThanOrEqualTo(importRect.left));
    expect(importRect.right, lessThanOrEqualTo(settingsRect.left));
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

  testWidgets('import action opens the file picker directly', (tester) async {
    // 覆盖为 Windows：来源弹层已下线，桌面点击导入也直连多选文件选择器，
    // 目录入口仅空库空态 / 首启引导（AC-IR01 / D-IR01）。
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    // 记录调用的假选择器（用户取消返回空），避免 widget 测试中的真实 I/O。
    final picker = _RecordingPicker();
    await pumpPrismApp(
      tester,
      viewSize: narrow,
      extraOverrides: [
        filePickerServiceProvider.overrideWithValue(picker),
      ],
    );

    await tester.tap(dockItem('导入表情'));
    await tester.pumpAndSettle();

    // 直连系统多选文件选择器：无来源弹层、不打开向导（取消无副作用）。
    expect(picker.fileCalls, 1);
    expect(picker.directoryCalls, 0);
    expect(find.text('选择文件导入'), findsNothing);
    expect(find.byType(ImportWizardView), findsNothing);
    // 库页段不变（空态仍在）；桌面空态另有「从目录导入」次按钮。
    expect(find.text('还没有表情'), findsOneWidget);
    expect(find.text('从目录导入'), findsOneWidget);
  });
}

/// 记录调用次数的选择器假件（用户取消返回空），避免 widget 测试中的
/// 真实文件 I/O。
class _RecordingPicker implements FilePickerService {
  int fileCalls = 0;
  int directoryCalls = 0;

  @override
  Future<String?> pickDirectory() async {
    directoryCalls++;
    return null;
  }

  @override
  Future<List<String>> pickFiles() async {
    fileCalls++;
    return const [];
  }
}
