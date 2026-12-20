import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/features/settings/application/settings_controller.dart';
import 'package:little_meme/features/takeout/application/window_mode_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/takeout_test_fakes.dart';

/// 窗口形态状态机（D-M4-07 / take-out §4.2）：toggle、唤起前形态记忆、
/// 关窗分流、失焦、托盘与退出路径。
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

  group('面板 toggle（FR-M4-03）', () {
    test('normal → panel → normal：唤起前可见则恢复常规形态', () async {
      final container = await createContainer();
      final controller = container.read(windowModeControllerProvider.notifier);

      await controller.togglePanel();
      var state = container.read(windowModeControllerProvider);
      expect(state.mode, WindowMode.panel);
      expect(state.wasNormalBeforePanel, isTrue);
      expect(windowMode.log, ['enterPanel']);

      await controller.togglePanel();
      state = container.read(windowModeControllerProvider);
      expect(state.mode, WindowMode.normal);
      expect(windowMode.log, ['enterPanel', 'exitPanel', 'showWindow']);
    });

    test('hidden → panel → hidden：唤起前不可见则回到托盘驻留', () async {
      final container = await createContainer();
      final controller = container.read(windowModeControllerProvider.notifier);

      await controller.hideToTray();
      await controller.togglePanel();
      var state = container.read(windowModeControllerProvider);
      expect(state.mode, WindowMode.panel);
      expect(state.wasNormalBeforePanel, isFalse);

      await controller.togglePanel();
      state = container.read(windowModeControllerProvider);
      expect(state.mode, WindowMode.hidden);
      expect(windowMode.log, [
        'hideToTray',
        'enterPanel',
        'exitPanel',
        'hideToTray',
      ]);
    });

    test('连续 enterPanel 幂等由服务保证；状态机不重复进入', () async {
      final container = await createContainer();
      final controller = container.read(windowModeControllerProvider.notifier);
      await controller.togglePanel();
      await controller.togglePanel();
      await controller.togglePanel();
      expect(windowMode.log, ['enterPanel', 'exitPanel', 'showWindow', 'enterPanel']);
    });
  });

  group('关窗分流（FR-M4-05 / AC-M4-06）', () {
    test('close_to_tray 开 → 驻留托盘并取消关闭', () async {
      final container = await createContainer(
        initialValues: {'settings.close_to_tray': true},
      );
      final controller = container.read(windowModeControllerProvider.notifier);

      final allowClose = await controller.handleCloseRequest();
      expect(allowClose, isFalse);
      expect(windowMode.log, ['hideToTray']);
      expect(
        container.read(windowModeControllerProvider).mode,
        WindowMode.hidden,
      );
    });

    test('close_to_tray 关 → 放行关闭（直接退出）', () async {
      final container = await createContainer(
        initialValues: {'settings.close_to_tray': false},
      );
      final controller = container.read(windowModeControllerProvider.notifier);

      final allowClose = await controller.handleCloseRequest();
      expect(allowClose, isTrue);
      expect(windowMode.log, isEmpty);
    });

    test('托盘不可用时始终放行关闭，避免应用无法退出', () async {
      tray.isSupported = false;
      final container = await createContainer(
        initialValues: {'settings.close_to_tray': true},
      );
      final controller = container.read(windowModeControllerProvider.notifier);

      expect(await controller.handleCloseRequest(), isTrue);
      expect(windowMode.log, isEmpty);
    });
  });

  group('失焦与托盘（R-M4-05 / FR-M4-05）', () {
    test('面板形态失焦 → 面板收盘回唤起前形态', () async {
      final container = await createContainer();
      final controller = container.read(windowModeControllerProvider.notifier);
      await controller.togglePanel();

      controller.onWindowBlur();
      await flush();
      expect(
        container.read(windowModeControllerProvider).mode,
        WindowMode.normal,
      );
      expect(windowMode.log, ['enterPanel', 'exitPanel', 'showWindow']);
    });

    test('非面板形态失焦不触发动作', () async {
      final container = await createContainer();
      final controller = container.read(windowModeControllerProvider.notifier);
      controller.onWindowBlur();
      await flush();
      expect(windowMode.log, isEmpty);
    });

    test('托盘打开主窗口 → 恢复常规形态', () async {
      final container = await createContainer();
      final controller = container.read(windowModeControllerProvider.notifier);
      await controller.hideToTray();

      await controller.openMainWindow();
      expect(
        container.read(windowModeControllerProvider).mode,
        WindowMode.normal,
      );
      expect(windowMode.log, ['hideToTray', 'showWindow']);
    });
  });

  group('退出路径（take-out §4.3）', () {
    test('quit 依次注销热键、销毁托盘并退出窗口', () async {
      final container = await createContainer();
      final controller = container.read(windowModeControllerProvider.notifier);

      await controller.quit();
      expect(hotkey.log.single, startsWith('unregister'));
      expect(tray.disposed, isTrue);
      expect(windowMode.log, ['quit']);
    });
  });
}
