import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/features/settings/application/settings_controller.dart';
import 'package:little_meme/platform/autostart_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAutostartService implements AutostartService {
  _FakeAutostartService({this.failOnSet = false});

  @override
  bool get isSupported => true;

  final bool failOnSet;

  final List<bool> setCalls = [];

  @override
  Future<bool> setEnabled(bool enabled) async {
    setCalls.add(enabled);
    return !failOnSet;
  }

  @override
  Future<bool> isEnabled() async => false;
}

void main() {
  // SettingsRepository.load 读系统语言，需要绑定初始化（同 hotkey_controller_test）。
  TestWidgetsFlutterBinding.ensureInitialized();

  group('autostartServiceFor', () {
    test('按平台标志选择 Windows / Linux / 其他实现', () {
      expect(
        autostartServiceFor(isWindows: true, isLinux: false),
        isA<WindowsAutostartService>(),
      );
      expect(
        autostartServiceFor(isWindows: false, isLinux: true),
        isA<LinuxAutostartService>(),
      );
      expect(
        autostartServiceFor(isWindows: false, isLinux: false),
        isA<UnsupportedAutostartService>(),
      );
    });
  });

  group('SettingsController.setLaunchAtLogin', () {
    Future<SharedPreferences> preferences() async {
      SharedPreferences.setMockInitialValues({});
      return SharedPreferences.getInstance();
    }

    test('开启成功：写系统启动项并持久化（FR-UX22）', () async {
      final prefs = await preferences();
      final fake = _FakeAutostartService();
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          autostartServiceProvider.overrideWithValue(fake),
        ],
      );
      addTearDown(container.dispose);

      final controller = container.read(settingsControllerProvider.notifier);
      final ok = await controller.setLaunchAtLogin(true);

      expect(ok, isTrue);
      expect(fake.setCalls, [true]);
      expect(prefs.getBool('settings.launch_at_login'), isTrue);
      expect(container.read(settingsControllerProvider).launchAtLogin, isTrue);
    });

    test('写入失败：不持久化且开关回退（FR-UX23）', () async {
      final prefs = await preferences();
      final fake = _FakeAutostartService(failOnSet: true);
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          autostartServiceProvider.overrideWithValue(fake),
        ],
      );
      addTearDown(container.dispose);

      final controller = container.read(settingsControllerProvider.notifier);
      final ok = await controller.setLaunchAtLogin(true);

      expect(ok, isFalse);
      expect(prefs.getBool('settings.launch_at_login'), isNull);
      expect(container.read(settingsControllerProvider).launchAtLogin, isFalse);
    });

    test('关闭：移除启动项并持久化为 false', () async {
      SharedPreferences.setMockInitialValues({
        'settings.launch_at_login': true,
      });
      final prefs = await SharedPreferences.getInstance();
      final fake = _FakeAutostartService();
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          autostartServiceProvider.overrideWithValue(fake),
        ],
      );
      addTearDown(container.dispose);

      final controller = container.read(settingsControllerProvider.notifier);
      final ok = await controller.setLaunchAtLogin(false);

      expect(ok, isTrue);
      expect(fake.setCalls, [false]);
      expect(prefs.getBool('settings.launch_at_login'), isFalse);
    });
  });
}
