import 'package:flutter/foundation.dart'
    show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/features/settings/application/settings_controller.dart';
import 'package:little_meme/platform/hide_from_recents_service.dart';
import 'package:prism_ui/prism_ui.dart'
    show Checkbox, ListRow, NavigationDock, TextButton;
import 'package:shared_preferences/shared_preferences.dart';

import 'support/pump_prism_app.dart';

class _FakeHideFromRecentsService implements HideFromRecentsService {
  _FakeHideFromRecentsService({this.failOnSet = false});

  final bool failOnSet;
  final List<bool> setCalls = [];

  @override
  bool get isSupported => true;

  @override
  Future<bool> setEnabled(bool enabled) async {
    setCalls.add(enabled);
    return !failOnSet;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('hideFromRecentsServiceFor', () {
    test('Android 选原生实现，其他平台不支持', () {
      expect(
        hideFromRecentsServiceFor(isAndroid: true),
        isA<AndroidHideFromRecentsService>(),
      );
      expect(
        hideFromRecentsServiceFor(isAndroid: false),
        isA<UnsupportedHideFromRecentsService>(),
      );
    });
  });

  group('SettingsController.setHideFromRecents', () {
    Future<SharedPreferences> preferences([
      Map<String, Object> initial = const {},
    ]) async {
      SharedPreferences.setMockInitialValues(initial);
      return SharedPreferences.getInstance();
    }

    test('开启成功：调用平台并持久化（FR-UX41）', () async {
      final prefs = await preferences();
      final fake = _FakeHideFromRecentsService();
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          hideFromRecentsServiceProvider.overrideWithValue(fake),
        ],
      );
      addTearDown(container.dispose);

      final ok = await container
          .read(settingsControllerProvider.notifier)
          .setHideFromRecents(true);

      expect(ok, isTrue);
      expect(fake.setCalls, [true]);
      expect(prefs.getBool('settings.hide_from_recents'), isTrue);
      expect(container.read(settingsControllerProvider).hideFromRecents, isTrue);
    });

    test('平台失败：不持久化且开关回退（FR-UX41）', () async {
      final prefs = await preferences();
      final fake = _FakeHideFromRecentsService(failOnSet: true);
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          hideFromRecentsServiceProvider.overrideWithValue(fake),
        ],
      );
      addTearDown(container.dispose);

      final ok = await container
          .read(settingsControllerProvider.notifier)
          .setHideFromRecents(true);

      expect(ok, isFalse);
      expect(prefs.getBool('settings.hide_from_recents'), isNull);
      expect(
        container.read(settingsControllerProvider).hideFromRecents,
        isFalse,
      );
    });

    test('关闭：直接生效并持久化为 false', () async {
      final prefs = await preferences({'settings.hide_from_recents': true});
      final fake = _FakeHideFromRecentsService();
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          hideFromRecentsServiceProvider.overrideWithValue(fake),
        ],
      );
      addTearDown(container.dispose);

      final ok = await container
          .read(settingsControllerProvider.notifier)
          .setHideFromRecents(false);

      expect(ok, isTrue);
      expect(fake.setCalls, [false]);
      expect(prefs.getBool('settings.hide_from_recents'), isFalse);
    });

    test('启动同步失败：偏好回退为关', () async {
      final prefs = await preferences({'settings.hide_from_recents': true});
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
        ],
      );
      addTearDown(container.dispose);

      container
          .read(settingsControllerProvider.notifier)
          .markHideFromRecentsOff();

      expect(prefs.getBool('settings.hide_from_recents'), isFalse);
    });
  });

  group('设置页隐藏后台开关（Android）', () {
    testWidgets('默认关，开启前二次确认，取消不生效，确认后生效', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final fake = _FakeHideFromRecentsService();
      await pumpPrismApp(
        tester,
        viewSize: const Size(400, 800),
        extraOverrides: [
          hideFromRecentsServiceProvider.overrideWithValue(fake),
        ],
      );
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationDock),
          matching: find.text('设置'),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('隐藏程序后台界面'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      final row = find.ancestor(
        of: find.text('隐藏程序后台界面'),
        matching: find.byType(ListRow),
      );
      final toggle = find.descendant(of: row, matching: find.byType(Checkbox));
      expect(tester.widget<Checkbox>(toggle).value, isFalse);

      // 点击开启 → 弹二次确认。
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(find.text('隐藏程序后台界面？'), findsOneWidget);

      // 取消：开关保持关、不写平台。
      await tester.tap(find.widgetWithText(TextButton, '取消'));
      await tester.pumpAndSettle();
      expect(tester.widget<Checkbox>(toggle).value, isFalse);
      expect(fake.setCalls, isEmpty);

      // 再次开启 → 确认：写平台并置为开。
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, '已锁定，开启'));
      await tester.pumpAndSettle();
      expect(fake.setCalls, [true]);
      expect(tester.widget<Checkbox>(toggle).value, isTrue);
    });
  });
}
