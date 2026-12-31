import 'package:flutter/foundation.dart'
    show debugDefaultTargetPlatformOverride, TargetPlatform;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/platform/file_picker_service.dart';

import 'support/pump_prism_app.dart';

/// 首启引导第 3 步导入入口（interaction-refine §2.1 / AC-IR02）：
/// 桌面双按钮（文件 / 目录）点击直连对应系统选择器；移动仅文件按钮。
void main() {
  // 加高视口，让引导页全部条目被构建。
  const tall = Size(800, 1500);

  testWidgets('引导第 3 步桌面双按钮，点击直连系统选择器（AC-IR02）', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final picker = _RecordingPicker();
    await pumpPrismApp(
      tester,
      initialValues: {'settings.locale': 'zh'},
      viewSize: tall,
      extraOverrides: [
        filePickerServiceProvider.overrideWithValue(picker),
      ],
    );

    // 第 1 步跳过 → 功能介绍第 1 页 → 下一步 → 第 3 步（导入）。
    await tester.tap(find.text('跳过'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('下一步'));
    await tester.pumpAndSettle();
    expect(find.text('一次导入，自动去重'), findsOneWidget);

    expect(find.text('选择文件导入'), findsOneWidget);
    expect(find.text('从目录导入'), findsOneWidget);
    expect(find.text('开始使用'), findsOneWidget, reason: '引导 4 步变 3 步后导入步即末步');

    // 点击主按钮直连系统多选文件选择器，不出现来源弹层。
    await tester.tap(find.text('选择文件导入'));
    await tester.pumpAndSettle();
    expect(picker.fileCalls, 1);
    expect(picker.directoryCalls, 0);
  });

  testWidgets('引导第 3 步次按钮直连系统目录选择器（AC-IR02）', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final picker = _RecordingPicker();
    await pumpPrismApp(
      tester,
      initialValues: {'settings.locale': 'zh'},
      viewSize: tall,
      extraOverrides: [
        filePickerServiceProvider.overrideWithValue(picker),
      ],
    );

    await tester.tap(find.text('跳过'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('下一步'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('从目录导入'));
    await tester.pumpAndSettle();
    expect(picker.directoryCalls, 1);
    expect(picker.fileCalls, 0);
  });

  testWidgets('引导第 3 步 Android 仅文件按钮（AC-IR02）', (tester) async {
    await pumpPrismApp(
      tester,
      initialValues: {'settings.locale': 'zh'},
      viewSize: tall,
      extraOverrides: [
        filePickerServiceProvider.overrideWithValue(_RecordingPicker()),
      ],
    );

    await tester.tap(find.text('跳过'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('下一步'));
    await tester.pumpAndSettle();

    expect(find.text('选择文件导入'), findsOneWidget);
    expect(find.text('从目录导入'), findsNothing);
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
