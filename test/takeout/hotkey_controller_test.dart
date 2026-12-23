import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/app/shell/navigation_controller.dart';
import 'package:little_meme/app/shell/navigation_destinations.dart';
import 'package:little_meme/features/settings/application/settings_controller.dart';
import 'package:little_meme/features/takeout/application/hotkey_controller.dart';
import 'package:little_meme/platform/hotkey_service.dart';
import 'package:little_meme/platform/window_mode_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/takeout_test_fakes.dart';

/// 全局热键控制器（FR-M4-01 / FR-M4-02）：启动注册、改键、冲突保留旧键。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeHotkeyService hotkey;

  setUp(() {
    hotkey = FakeHotkeyService();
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
          tray: FakeTrayService(),
          windowMode: FakeWindowModeService(),
        ),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  /// 让出一次事件循环，汇合 `unawaited` 的偏好写入。
  Future<void> flush() => Future<void>.delayed(Duration.zero);

  group('启动注册（FR-M4-01）', () {
    test('注册持久化组合，成功后生效', () async {
      final container = await createContainer(
        initialValues: {'settings.hotkey_combo': 'ctrl+alt+p'},
      );
      final controller = container.read(hotkeyControllerProvider.notifier);

      await controller.registerInitial();
      final state = container.read(hotkeyControllerProvider);
      expect(state.registeredCombo?.serialized, 'ctrl+alt+p');
      expect(state.conflictCombo, isNull);
      expect(hotkey.activeCombo?.serialized, 'ctrl+alt+p');
    });

    test('缺省组合 Ctrl+Shift+M 启动注册', () async {
      final container = await createContainer();
      await container.read(hotkeyControllerProvider.notifier).registerInitial();
      expect(
        container.read(hotkeyControllerProvider).registeredCombo?.serialized,
        'ctrl+shift+m',
      );
    });

    test('注册冲突：不崩溃、暴露冲突组合、无生效键', () async {
      hotkey.conflictCombos = {'ctrl+shift+m'};
      final container = await createContainer();
      await container.read(hotkeyControllerProvider.notifier).registerInitial();

      final state = container.read(hotkeyControllerProvider);
      expect(state.registeredCombo, isNull);
      expect(state.conflictCombo?.serialized, 'ctrl+shift+m');
    });

    test('不支持的平台不注册', () async {
      hotkey.isSupported = false;
      final container = await createContainer();
      await container.read(hotkeyControllerProvider.notifier).registerInitial();
      expect(hotkey.log, isEmpty);
    });
  });

  group('录制式改键（FR-M4-02 / AC-M4-02）', () {
    test('改键成功：新键立即生效并持久化', () async {
      final container = await createContainer();
      final controller = container.read(hotkeyControllerProvider.notifier);
      await controller.registerInitial();

      final ok = await controller.applyCombo(HotkeyCombo.tryParse('ctrl+alt+p')!);
      expect(ok, isTrue);
      await flush();
      final state = container.read(hotkeyControllerProvider);
      expect(state.registeredCombo?.serialized, 'ctrl+alt+p');
      expect(state.conflictCombo, isNull);
      expect(
        container.read(settingsControllerProvider).hotkeyCombo.serialized,
        'ctrl+alt+p',
      );
    });

    test('新键被占用：旧键继续生效，冲突组合暴露给 UI', () async {
      final container = await createContainer();
      final controller = container.read(hotkeyControllerProvider.notifier);
      await controller.registerInitial();

      hotkey.conflictCombos = {'ctrl+alt+p'};
      final ok = await controller.applyCombo(HotkeyCombo.tryParse('ctrl+alt+p')!);
      expect(ok, isFalse);
      await flush();
      final state = container.read(hotkeyControllerProvider);
      expect(state.registeredCombo?.serialized, 'ctrl+shift+m');
      expect(state.conflictCombo?.serialized, 'ctrl+alt+p');
      expect(
        container.read(settingsControllerProvider).hotkeyCombo.serialized,
        'ctrl+shift+m',
        reason: '冲突时不写入偏好（旧键继续生效）',
      );
    });

    test('恢复默认走同一路径（FR-M4-02）', () async {
      final container = await createContainer(
        initialValues: {'settings.hotkey_combo': 'ctrl+alt+p'},
      );
      final controller = container.read(hotkeyControllerProvider.notifier);
      await controller.registerInitial();

      final ok = await controller.restoreDefault();
      expect(ok, isTrue);
      await flush();
      expect(
        container.read(hotkeyControllerProvider).registeredCombo?.serialized,
        'ctrl+shift+m',
      );
    });
  });

  group('热键 → 唤起主窗 + 切表情库（FR-UX04）', () {
    test('onPressed 切到表情库页并显示主窗', () async {
      final container = await createContainer();
      final windowMode = container.read(windowModeServiceProvider);
      await container.read(hotkeyControllerProvider.notifier).registerInitial();

      // 先切到设置页，验证快捷键切回库页。
      container
          .read(navigationControllerProvider.notifier)
          .select(AppSection.settings);

      hotkey.onPressed?.call();
      await Future<void>.delayed(Duration.zero);

      expect(
        container.read(navigationControllerProvider),
        AppSection.library,
      );
      expect(
        (windowMode as FakeWindowModeService).log,
        contains('showWindow'),
      );
    });
  });
}
