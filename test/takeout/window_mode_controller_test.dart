import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/features/common/progress_lock.dart';
import 'package:little_meme/features/settings/application/settings_controller.dart';
import 'package:little_meme/features/takeout/application/window_mode_controller.dart';
import 'package:little_meme/platform/window_mode_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/takeout_test_fakes.dart';

/// 窗口形态状态机（D-UX03 简化为 normal ↔ hidden）：关窗分流、bounds 持久化、
/// 托盘与退出路径。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeHotkeyService hotkey;
  late FakeTrayService tray;
  late FakeWindowModeService windowMode;

  setUp(() {
    hotkey = FakeHotkeyService();
    tray = FakeTrayService();
    windowMode = FakeWindowModeService();
  });

  Future<ProviderContainer> createContainer({
    Map<String, Object> initialValues = const {},
  }) async {
    SharedPreferences.setMockInitialValues(initialValues);
    final preferences = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        ...takeoutTestOverrides(
          hotkey: hotkey,
          tray: tray,
          windowMode: windowMode,
        ),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  /// 假件方法均为微任务完成；让出一次事件循环以汇合未 await 的编排。
  Future<void> flush() => Future<void>.delayed(Duration.zero);

  group('关窗分流（FR-UX06 固定托盘驻留）', () {
    test('托盘可用 → 驻留托盘并取消关闭（不再读取 close_to_tray 偏好）', () async {
      final container = await createContainer(
        initialValues: {'settings.close_to_tray': false},
      );
      final controller = container.read(windowModeControllerProvider.notifier);

      final allowClose = await controller.handleCloseRequest();
      expect(allowClose, isFalse);
      expect(
        container.read(windowModeControllerProvider).mode,
        WindowMode.hidden,
      );
      expect(windowMode.log, contains('hideToTray'));
    });

    test('托盘不可用时始终放行关闭，避免应用无法退出', () async {
      tray.isSupported = false;
      final container = await createContainer();
      final controller = container.read(windowModeControllerProvider.notifier);

      expect(await controller.handleCloseRequest(), isTrue);
      expect(windowMode.log, isEmpty);
    });
  });

  group('形态流转（normal ↔ hidden）', () {
    test('托盘打开主窗口 → 恢复常规形态', () async {
      final container = await createContainer();
      final controller = container.read(windowModeControllerProvider.notifier);
      await controller.hideToTray();

      await controller.openMainWindow();
      expect(
        container.read(windowModeControllerProvider).mode,
        WindowMode.normal,
      );
      expect(windowMode.log, contains('showWindow'));
    });
  });

  group('bounds 持久化（FR-UX05）', () {
    test('关窗时保存当前 bounds 到偏好', () async {
      windowMode.bounds = const WindowBounds(
        x: 10,
        y: 20,
        width: 800,
        height: 600,
        maximized: false,
      );
      final container = await createContainer();
      final controller = container.read(windowModeControllerProvider.notifier);

      await controller.hideToTray();
      await flush();

      final saved = container
          .read(sharedPreferencesProvider)
          .getString('settings.window_bounds');
      expect(saved, isNotNull);
      expect(
        WindowBounds.tryParse(saved!),
        const WindowBounds(
          x: 10,
          y: 20,
          width: 800,
          height: 600,
          maximized: false,
        ),
      );
    });

    test('启动恢复：读取偏好并 applyBounds', () async {
      final container = await createContainer(
        initialValues: {
          'settings.window_bounds':
              '{"x":1,"y":2,"width":640,"height":480,"maximized":false}',
        },
      );
      final controller = container.read(windowModeControllerProvider.notifier);

      await controller.restoreInitialBounds();

      expect(windowMode.appliedBounds, isNotNull);
      expect(windowMode.appliedBounds!.x, 1);
      expect(windowMode.appliedBounds!.y, 2);
      expect(windowMode.appliedBounds!.width, 640);
      expect(windowMode.appliedBounds!.height, 480);
      expect(windowMode.appliedBounds!.maximized, isFalse);
    });

    test('缺键时不 applyBounds（回退默认位置）', () async {
      final container = await createContainer();
      final controller = container.read(windowModeControllerProvider.notifier);

      await controller.restoreInitialBounds();
      expect(windowMode.appliedBounds, isNull);
    });
  });

  group('退出路径（take-out §4.3）', () {
    test('quit 依次保存 bounds、注销热键、销毁托盘并退出窗口', () async {
      windowMode.bounds = const WindowBounds(
        x: 0,
        y: 0,
        width: 800,
        height: 600,
        maximized: true,
      );
      final container = await createContainer();
      final controller = container.read(windowModeControllerProvider.notifier);

      await controller.quit();
      expect(hotkey.log.single, startsWith('unregister'));
      expect(tray.disposed, isTrue);
      expect(windowMode.log, contains('quit'));
      expect(
        container
            .read(sharedPreferencesProvider)
            .getString('settings.window_bounds'),
        isNotNull,
      );
    });
  });

  group('进度锁定拦截（D-PDG-01）', () {
    test('锁定期间关窗不放行且不驻留托盘', () async {
      final container = await createContainer();
      final controller = container.read(windowModeControllerProvider.notifier);
      container.read(progressLockProvider.notifier).acquire('import');

      expect(await controller.handleCloseRequest(), isFalse);
      expect(windowMode.log, isNot(contains('hideToTray')));
      expect(
        container.read(windowModeControllerProvider).mode,
        WindowMode.normal,
      );
    });

    test('锁定期间托盘退出被拦截', () async {
      final container = await createContainer();
      final controller = container.read(windowModeControllerProvider.notifier);
      container.read(progressLockProvider.notifier).acquire('import');

      await controller.quit();
      expect(hotkey.log, isEmpty); // 未注销热键
      expect(tray.disposed, isFalse); // 未销毁托盘
      expect(windowMode.log, isNot(contains('quit')));
    });

    test('解锁后关窗恢复驻留托盘', () async {
      final container = await createContainer();
      final controller = container.read(windowModeControllerProvider.notifier);
      final lock = container.read(progressLockProvider.notifier);
      lock.acquire('import');
      lock.release('import');
      await Future<void>.delayed(Duration.zero);

      expect(await controller.handleCloseRequest(), isFalse);
      expect(windowMode.log, contains('hideToTray'));
    });
  });
}
