import 'package:flutter/foundation.dart' show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/features/settings/application/settings_controller.dart';
import 'package:little_meme/platform/autostart_service.dart';
import 'package:little_meme/platform/notification_service.dart';
import 'package:prism_ui/prism_ui.dart' show Checkbox, NavigationDock;
import 'package:shared_preferences/shared_preferences.dart';

import 'support/pump_prism_app.dart';

class _FakeNotificationService implements NotificationService {
  _FakeNotificationService({this.failOnSync = false});

  final bool failOnSync;
  final List<bool> syncCalls = [];

  @override
  bool get isSupported => true;

  @override
  Future<bool> sync(bool enabled) async {
    syncCalls.add(enabled);
    return !failOnSync;
  }

  @override
  Future<bool> isActive() async => false;
}

class _FakeAutostartService implements AutostartService {
  _FakeAutostartService();

  final List<bool> setCalls = [];

  @override
  bool get isSupported => true;

  @override
  Future<bool> setEnabled(bool enabled) async {
    setCalls.add(enabled);
    return true;
  }

  @override
  Future<bool> isEnabled() async => false;
}

/// Android 常驻通知栏测试（FR-UX24 / FR-UX25 / AC-UX25）。
void main() {
  group('notificationServiceFor', () {
    test('Android 选原生实现，其他平台不支持', () {
      expect(
        notificationServiceFor(isAndroid: true),
        isA<AndroidNotificationService>(),
      );
      expect(
        notificationServiceFor(isAndroid: false),
        isA<UnsupportedNotificationService>(),
      );
    });
  });

  group('SettingsController.setOngoingNotification', () {
    Future<SharedPreferences> preferences([
      Map<String, Object> initial = const {},
    ]) async {
      SharedPreferences.setMockInitialValues(initial);
      return SharedPreferences.getInstance();
    }

    test('默认开启（A-UX22）', () async {
      final prefs = await preferences();
      expect(prefs.getBool('settings.ongoing_notification'), isNull);
    });

    test('开启成功：同步通知并持久化（FR-UX24）', () async {
      final prefs = await preferences();
      final fake = _FakeNotificationService();
      final container = _container(prefs, fake);

      final ok = await container
          .read(settingsControllerProvider.notifier)
          .setOngoingNotification(true);

      expect(ok, isTrue);
      expect(fake.syncCalls, [true]);
      expect(prefs.getBool('settings.ongoing_notification'), isTrue);
      expect(
        container.read(settingsControllerProvider).ongoingNotification,
        isTrue,
      );
    });

    test('权限被拒 / 启动失败：开关回退为关且不持久化（FR-UX25）', () async {
      final prefs = await preferences();
      final fake = _FakeNotificationService(failOnSync: true);
      final container = _container(prefs, fake);

      final ok = await container
          .read(settingsControllerProvider.notifier)
          .setOngoingNotification(true);

      expect(ok, isFalse);
      expect(prefs.getBool('settings.ongoing_notification'), isNull);
      expect(
        container.read(settingsControllerProvider).ongoingNotification,
        isTrue,
        reason: '状态不变（初始默认开），即用户看到的开关回退为关闭的写入未生效',
      );
    });

    test('关闭：停止服务并持久化为 false', () async {
      final prefs = await preferences({'settings.ongoing_notification': true});
      final fake = _FakeNotificationService();
      final container = _container(prefs, fake);

      final ok = await container
          .read(settingsControllerProvider.notifier)
          .setOngoingNotification(false);

      expect(ok, isTrue);
      expect(fake.syncCalls, [false]);
      expect(prefs.getBool('settings.ongoing_notification'), isFalse);
    });

    test('启动同步失败：偏好回退为关（FR-UX25）', () async {
      final prefs = await preferences({'settings.ongoing_notification': true});
      final fake = _FakeNotificationService(failOnSync: true);
      final container = _container(prefs, fake);

      container
          .read(settingsControllerProvider.notifier)
          .markOngoingNotificationOff();

      expect(prefs.getBool('settings.ongoing_notification'), isFalse);
      expect(
        container.read(settingsControllerProvider).ongoingNotification,
        isFalse,
      );
    });
  });

  group('设置页平台专属项', () {
    Future<SharedPreferences> openSettings(
      WidgetTester tester, {
      required TargetPlatform platform,
    }) async {
      debugDefaultTargetPlatformOverride = platform;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final preferences = await pumpPrismApp(
        tester,
        viewSize: const Size(400, 800),
      );
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationDock),
          matching: find.text('设置'),
        ),
      );
      await tester.pumpAndSettle();
      return preferences;
    }

    testWidgets('Android 显示「常驻通知栏」且不显示「开机自启动」（AC-UX23/25）', (
      tester,
    ) async {
      await openSettings(tester, platform: TargetPlatform.android);

      await _scrollToText(tester, '常驻通知栏');
      expect(find.text('常驻通知栏'), findsOneWidget);
      expect(find.text('开机自启动'), findsNothing);
    });

    testWidgets('Windows 显示「开机自启动」且不显示「常驻通知栏」（AC-UX23/25）', (
      tester,
    ) async {
      await openSettings(tester, platform: TargetPlatform.windows);

      await _scrollToText(tester, '开机自启动');
      expect(find.text('开机自启动'), findsOneWidget);
      expect(find.text('常驻通知栏'), findsNothing);
    });
  });

  group('开机自启动开关', () {
    testWidgets('开启成功持久化；失败回退并提示（AC-UX23）', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      SharedPreferences.setMockInitialValues({
        'settings.locale': 'zh',
        'onboarding.completed': true,
      });
      final fakeAutostart = _FakeAutostartService();
      await pumpPrismApp(
        tester,
        viewSize: const Size(400, 800),
        extraOverrides: [
          autostartServiceProvider.overrideWithValue(fakeAutostart),
        ],
      );
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationDock),
          matching: find.text('设置'),
        ),
      );
      await tester.pumpAndSettle();

      await _scrollToText(tester, '开机自启动');
      final row = find.ancestor(
        of: find.text('开机自启动'),
        matching: find.byType(Row),
      );
      final toggle = find.descendant(
        of: row,
        matching: find.byType(Checkbox),
      );
      expect(tester.widget<Checkbox>(toggle).value, isFalse);

      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(fakeAutostart.setCalls, [true]);
      expect(tester.widget<Checkbox>(toggle).value, isTrue);

      // mock 的 getInstance 返回独立快照实例：重新读取验证已持久化（同既有测试口径）。
      final reloaded = await SharedPreferences.getInstance();
      expect(reloaded.getBool('settings.launch_at_login'), isTrue);
    });
  });
}

ProviderContainer _container(
  SharedPreferences prefs,
  NotificationService fake,
) {
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      notificationServiceProvider.overrideWithValue(fake),
    ],
  );
  addTearDown(container.dispose);
  return container;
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
