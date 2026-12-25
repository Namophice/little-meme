import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/app/app_info.dart';
import 'package:little_meme/app/shell/grouped_sidebar.dart';
import 'package:little_meme/features/settings/presentation/settings_page.dart';
import 'package:little_meme/platform/url_launcher_service.dart';

import 'support/pump_prism_app.dart';

/// 设置页「检查新版本」测试（T-CL04）：打开 GitHub Releases 与失败轻提示。
/// 链接打开器注入替身，widget 测试中不触达真实平台通道。
void main() {
  // 宽档走分组侧栏：设置项位于内容区，避开底部 dock 的点击吸收层。
  const wide = Size(1400, 900);

  Future<void> openSettings(
    WidgetTester tester,
    _RecordingUrlLauncher launcher,
  ) async {
    await pumpPrismApp(
      tester,
      viewSize: wide,
      extraOverrides: [urlLauncherServiceProvider.overrideWithValue(launcher)],
    );
    await tester.tap(
      find.descendant(
        of: find.byType(GroupedSidebar),
        matching: find.text('设置'),
      ),
    );
    await tester.pumpAndSettle();
    final scrollable = find.descendant(
      of: find.byType(SettingsPage),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(
      find.text('检查新版本'),
      300,
      scrollable: scrollable,
    );
    // 再向上拖一点，让目标行离开视口底部，避开边缘点击吸收。
    await tester.drag(scrollable, const Offset(0, -120));
    await tester.pumpAndSettle();
  }

  testWidgets('关于页展示当前构建版本号', (tester) async {
    final launcher = _RecordingUrlLauncher();
    await openSettings(tester, launcher);

    expect(AppInfo.version, '0.1.1-beta.2');
    expect(find.text('版本 ${AppInfo.version}'), findsOneWidget);
  });

  testWidgets('检查新版本打开 GitHub Releases 页面', (tester) async {
    final launcher = _RecordingUrlLauncher();
    await openSettings(tester, launcher);

    await tester.tap(find.text('检查新版本'));
    await tester.pumpAndSettle();

    expect(launcher.opened, [Uri.parse(AppInfo.releasesUrl)]);
    expect(find.text('无法打开 Releases 页面'), findsNothing);
  });

  testWidgets('打开失败时给出轻提示', (tester) async {
    final launcher = _RecordingUrlLauncher()..result = false;
    await openSettings(tester, launcher);

    await tester.tap(find.text('检查新版本'));
    await tester.pumpAndSettle();

    expect(launcher.opened, [Uri.parse(AppInfo.releasesUrl)]);
    expect(find.text('无法打开 Releases 页面'), findsOneWidget);
  });
}

class _RecordingUrlLauncher implements UrlLauncherService {
  final List<Uri> opened = [];
  bool result = true;

  @override
  Future<bool> openExternal(Uri url) async {
    opened.add(url);
    return result;
  }
}
