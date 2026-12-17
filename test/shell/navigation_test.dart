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
