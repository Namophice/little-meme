import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/app/fonts/font_app_providers.dart';
import 'package:little_meme/core/fonts/font_preference.dart';
import 'package:little_meme/core/fonts/font_resolver.dart';
import 'package:little_meme/features/settings/application/settings_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/font_test_fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  ProviderContainer buildContainer(SharedPreferences preferences) {
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        ...fontTestOverrides(),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  Future<void> flushMicrotasks() => Future<void>.delayed(Duration.zero);

  group('ActiveFontController', () {
    test('已保存字体缺失时回退默认字体并提示', () async {
      SharedPreferences.setMockInitialValues({
        'settings.font_source': 'bundled',
        'settings.font_family': 'Ghost Font',
        'settings.font_language': 'zh',
      });
      final preferences = await SharedPreferences.getInstance();
      final container = buildContainer(preferences);

      final state = container.read(activeFontControllerProvider);
      expect(state.preference.family, 'Noto Sans SC');
      expect(state.notice, FontResolver.noticeMissing);

      // 提示消费后同步更新持久化（D-F16）。
      container.read(activeFontControllerProvider.notifier).clearNotice();
      await flushMicrotasks();

      expect(preferences.getString('settings.font_family'), 'Noto Sans SC');
      expect(preferences.getString('settings.font_source'), 'bundled');
      expect(container.read(activeFontControllerProvider).notice, isNull);
    });

    test('已保存字体可用时不回退', () async {
      SharedPreferences.setMockInitialValues({
        'settings.font_source': 'bundled',
        'settings.font_family': 'Iosevka Curly Medium',
        'settings.font_language': 'en',
        'settings.locale': 'en',
      });
      final preferences = await SharedPreferences.getInstance();
      final container = buildContainer(preferences);

      final state = container.read(activeFontControllerProvider);
      expect(state.preference.family, 'Iosevka Curly Medium');
      expect(state.notice, isNull);
    });

    test('applyFont 持久化选择并触发状态更新', () async {
      SharedPreferences.setMockInitialValues({'settings.locale': 'zh'});
      final preferences = await SharedPreferences.getInstance();
      final container = buildContainer(preferences);

      final catalog = container.read(fontCatalogProvider);
      final iosevka = catalog.findBy(
        source: FontSource.bundled,
        family: 'Iosevka Curly Medium',
      );
      expect(iosevka, isNotNull);

      await container
          .read(activeFontControllerProvider.notifier)
          .applyFont(iosevka!);
      await flushMicrotasks();

      expect(
        container.read(activeFontControllerProvider).preference.family,
        'Iosevka Curly Medium',
      );
      expect(
        preferences.getString('settings.font_family'),
        'Iosevka Curly Medium',
      );
      expect(preferences.getString('settings.font_language'), 'zh');
      expect(preferences.getInt('settings.font_selected_at'), isNotNull);
    });

    test('未选择字体时使用配置默认字体并给出回退链', () async {
      SharedPreferences.setMockInitialValues({'settings.locale': 'zh'});
      final preferences = await SharedPreferences.getInstance();
      final container = buildContainer(preferences);

      final state = container.read(activeFontControllerProvider);
      expect(state.preference.family, 'Noto Sans SC');
      expect(state.fallbackFamilies, isNot(contains('Noto Sans SC')));
      expect(state.fallbackFamilies, contains('sans-serif'));
    });
  });
}
