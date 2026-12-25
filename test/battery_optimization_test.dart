import 'package:flutter/foundation.dart' show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/platform/battery_optimization_service.dart';
import 'package:prism_ui/prism_ui.dart' show NavigationDock;

import 'support/pump_prism_app.dart';

class _FakeBatteryOptimizationService implements BatteryOptimizationService {
  _FakeBatteryOptimizationService({this.ignoring = false, this.failOpen = false});

  final bool ignoring;
  final bool failOpen;
  final List<Object> openCalls = [];

  @override
  bool get isSupported => true;

  @override
  Future<bool> isIgnoringBatteryOptimizations() async => ignoring;

  @override
  Future<bool> openSettings() async {
    openCalls.add(ignoring);
    return !failOpen;
  }
}

/// Android 电池优化白名单引导测试（FR-UX25 后半句 / AC-UX25 补充）。
void main() {
  group('batteryOptimizationServiceFor', () {
    test('Android 选原生实现，其他平台不支持', () {
      expect(
        batteryOptimizationServiceFor(isAndroid: true),
        isA<AndroidBatteryOptimizationService>(),
      );
      expect(
        batteryOptimizationServiceFor(isAndroid: false),
        isA<UnsupportedBatteryOptimizationService>(),
      );
    });
  });

  group('电池优化白名单行', () {
    Future<void> openSettings(
      WidgetTester tester, {
      required TargetPlatform platform,
      _FakeBatteryOptimizationService? service,
    }) async {
      debugDefaultTargetPlatformOverride = platform;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      await pumpPrismApp(
        tester,
        viewSize: const Size(400, 800),
        extraOverrides: service == null
            ? const []
            : [batteryOptimizationServiceProvider.overrideWithValue(service)],
      );
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationDock),
          matching: find.text('设置'),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('Android 显示该行，副标题反映白名单状态', (tester) async {
      await openSettings(
        tester,
        platform: TargetPlatform.android,
        service: _FakeBatteryOptimizationService(ignoring: true),
      );

      await _scrollToText(tester, '电池优化白名单');
      expect(find.text('电池优化白名单'), findsOneWidget);
      expect(find.text('已加入白名单'), findsOneWidget);
    });

    testWidgets('未加入白名单时副标题提示前往系统设置', (tester) async {
      await openSettings(
        tester,
        platform: TargetPlatform.android,
        service: _FakeBatteryOptimizationService(ignoring: false),
      );

      await _scrollToText(tester, '电池优化白名单');
      expect(find.textContaining('未加入白名单'), findsOneWidget);
    });

    testWidgets('点按该行调用 openSettings（FR-UX25）', (tester) async {
      final fake = _FakeBatteryOptimizationService(ignoring: false);
      await openSettings(
        tester,
        platform: TargetPlatform.android,
        service: fake,
      );

      await _scrollToText(tester, '电池优化白名单');
      await tester.tap(find.text('电池优化白名单'));
      await tester.pumpAndSettle();

      expect(fake.openCalls, isNotEmpty);
    });

    testWidgets('Windows 不显示该行', (tester) async {
      await openSettings(tester, platform: TargetPlatform.windows);

      await _scrollToText(tester, '开机自启动');
      expect(find.text('电池优化白名单'), findsNothing);
    });
  });
}

/// 设置页在 800 高视口下需滚动才能看到「常规」分区项。
Future<void> _scrollToText(WidgetTester tester, String text) async {
  await tester.scrollUntilVisible(
    find.text(text),
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
}
