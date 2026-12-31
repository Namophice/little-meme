import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/core/fonts/font_preference.dart';
import 'package:little_meme/features/settings/data/settings_repository.dart';
import 'package:little_meme/features/settings/domain/app_settings.dart';
import 'package:little_meme/platform/hotkey_service.dart';
import 'package:little_meme/platform/window_mode_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('resolveLocaleCode', () {
    test('用户已保存的语言优先', () {
      expect(resolveLocaleCode(saved: 'en', systemLanguageCode: 'zh'), 'en');
    });

    test('未保存时跟随 zh/en 系统语言', () {
      expect(resolveLocaleCode(systemLanguageCode: 'zh'), 'zh');
      expect(resolveLocaleCode(systemLanguageCode: 'en'), 'en');
    });

    test('系统语言不是 zh/en 时回退', () {
      expect(resolveLocaleCode(systemLanguageCode: 'de'), 'zh');
      expect(
        resolveLocaleCode(
          systemLanguageCode: 'de',
          followSystemLocale: false,
          fallback: 'en',
        ),
        'en',
      );
    });
  });

  group('SettingsRepository 字体选择持久化', () {
    test('保存与读取回环', () async {
      SharedPreferences.setMockInitialValues({});
      final preferences = await SharedPreferences.getInstance();
      final repository = SettingsRepository(preferences);

      await repository.saveFontSelection(
        source: FontSource.bundled,
        family: 'Iosevka Curly Medium',
        language: 'en',
        selectedAt: 1234,
      );
      final loaded = repository.load(systemLanguageCode: 'zh');
      expect(loaded.fontPreference, isNotNull);
      expect(loaded.fontPreference!.source, FontSource.bundled);
      expect(loaded.fontPreference!.family, 'Iosevka Curly Medium');
      expect(loaded.fontLanguage, 'en');
      expect(loaded.fontSelectedAt, 1234);
    });

    test('清除字体选择（恢复默认）', () async {
      SharedPreferences.setMockInitialValues({
        'settings.font_source': 'bundled',
        'settings.font_family': 'Noto Sans SC',
        'settings.font_language': 'zh',
        'settings.font_selected_at': 1234,
      });
      final preferences = await SharedPreferences.getInstance();
      final repository = SettingsRepository(preferences);

      await repository.saveFontSelection();
      final loaded = repository.load(systemLanguageCode: 'zh');
      expect(loaded.fontPreference, isNull);
      expect(loaded.fontLanguage, isNull);
      expect(loaded.fontSelectedAt, isNull);
    });

    test('损坏的字体来源枚举回退为未选择', () async {
      SharedPreferences.setMockInitialValues({
        'settings.font_source': 'cloud',
        'settings.font_family': 'Noto Sans SC',
      });
      final preferences = await SharedPreferences.getInstance();
      final repository = SettingsRepository(preferences);
      final loaded = repository.load(systemLanguageCode: 'zh');
      expect(loaded.fontPreference, isNull);
    });

    test('语言与字体步骤完成标记独立持久化', () async {
      SharedPreferences.setMockInitialValues({});
      final preferences = await SharedPreferences.getInstance();
      final repository = SettingsRepository(preferences);

      await repository.saveTypographyCompleted(true);
      final loaded = repository.load(systemLanguageCode: 'zh');
      expect(loaded.typographyCompleted, isTrue);
      expect(loaded.onboardingCompleted, isFalse);
    });
  });

  group('SettingsRepository 表情库筛选偏好持久化（D-TS-04）', () {
    test('缺键回退「全部」，保存与读取回环', () async {
      SharedPreferences.setMockInitialValues({});
      final preferences = await SharedPreferences.getInstance();
      final repository = SettingsRepository(preferences);

      expect(repository.readLibraryFilter(), LibraryFilterPreference.all);

      await repository.saveLibraryFilter(LibraryFilterPreference.favorites);
      expect(repository.readLibraryFilter(), LibraryFilterPreference.favorites);
      expect(preferences.getString('settings.library_filter'), 'favorites');

      await repository.saveLibraryFilter(LibraryFilterPreference.all);
      expect(repository.readLibraryFilter(), LibraryFilterPreference.all);
      expect(preferences.getString('settings.library_filter'), 'all');
    });

    test('重启从本地偏好恢复，非法值回退「全部」', () async {
      SharedPreferences.setMockInitialValues({
        'settings.library_filter': 'favorites',
      });
      final preferences = await SharedPreferences.getInstance();
      final repository = SettingsRepository(preferences);
      expect(repository.readLibraryFilter(), LibraryFilterPreference.favorites);

      await preferences.setString('settings.library_filter', 'broken');
      expect(repository.readLibraryFilter(), LibraryFilterPreference.all);

      await preferences.setInt('settings.library_filter', 123);
      expect(repository.readLibraryFilter(), LibraryFilterPreference.all);
    });
  });

  group('SettingsRepository 快捷键与窗口 bounds（M4 / UX）', () {
    test('缺键回退默认：Ctrl+Shift+M（Q39 不写入覆盖）', () async {
      SharedPreferences.setMockInitialValues({});
      final preferences = await SharedPreferences.getInstance();
      final repository = SettingsRepository(preferences);

      final loaded = repository.load(systemLanguageCode: 'zh');
      expect(loaded.hotkeyCombo.serialized, 'ctrl+shift+m');
      expect(preferences.getString('settings.hotkey_combo'), isNull);
    });

    test('快捷键保存与读取回环', () async {
      SharedPreferences.setMockInitialValues({});
      final preferences = await SharedPreferences.getInstance();
      final repository = SettingsRepository(preferences);

      final combo = HotkeyCombo.tryParse('ctrl+alt+p')!;
      await repository.saveHotkeyCombo(combo);
      expect(
        repository.load(systemLanguageCode: 'zh').hotkeyCombo.serialized,
        'ctrl+alt+p',
      );
      expect(preferences.getString('settings.hotkey_combo'), 'ctrl+alt+p');
    });

    test('损坏的快捷键值回退默认且不抛', () async {
      SharedPreferences.setMockInitialValues({'settings.hotkey_combo': 'ctrl+'});
      final preferences = await SharedPreferences.getInstance();
      final repository = SettingsRepository(preferences);

      expect(
        repository.load(systemLanguageCode: 'zh').hotkeyCombo.serialized,
        'ctrl+shift+m',
      );
    });

    test('窗口 bounds 保存与读取回环', () async {
      SharedPreferences.setMockInitialValues({});
      final preferences = await SharedPreferences.getInstance();
      final repository = SettingsRepository(preferences);

      const bounds = WindowBounds(
        x: 1,
        y: 2,
        width: 800,
        height: 600,
        maximized: true,
      );
      await repository.saveWindowBounds(bounds);
      expect(repository.readWindowBounds(), bounds);
    });

    test('缺键或损坏的窗口 bounds 回退 null（默认位置）', () async {
      SharedPreferences.setMockInitialValues({});
      final preferences = await SharedPreferences.getInstance();
      final repository = SettingsRepository(preferences);

      expect(repository.readWindowBounds(), isNull);

      await preferences.setString('settings.window_bounds', 'not-json');
      expect(repository.readWindowBounds(), isNull);
    });
  });

  group('SettingsRepository 主题色持久化', () {
    test('保存与读取预设 ID', () async {
      SharedPreferences.setMockInitialValues({});
      final preferences = await SharedPreferences.getInstance();
      final repository = SettingsRepository(preferences);

      expect(
        repository.load(systemLanguageCode: 'zh').themeColorId,
        AppSettings.defaultThemeColorId,
      );
      await repository.saveThemeColor('iris');
      expect(repository.load(systemLanguageCode: 'zh').themeColorId, 'iris');
      expect(preferences.getString('settings.theme_color'), 'iris');
    });

    test('无主题色键的新安装落到默认天青', () async {
      SharedPreferences.setMockInitialValues({});
      final preferences = await SharedPreferences.getInstance();
      final repository = SettingsRepository(preferences);

      expect(AppSettings.defaultThemeColorId, 'sky');
      expect(repository.load(systemLanguageCode: 'zh').themeColorId, 'sky');
    });

    test('已保存的主题色不被默认值覆盖', () async {
      // 存量用户（含历史首启写入的 warmOrange）保留原选择（D-V12）。
      for (final saved in ['warmOrange', 'sakura']) {
        SharedPreferences.setMockInitialValues({
          'settings.theme_color': saved,
        });
        final preferences = await SharedPreferences.getInstance();
        final repository = SettingsRepository(preferences);

        expect(repository.load(systemLanguageCode: 'zh').themeColorId, saved);
      }
    });

    test('损坏的预设 ID 回退默认天青', () async {
      SharedPreferences.setMockInitialValues({
        'settings.theme_color': '#ff0000',
      });
      final preferences = await SharedPreferences.getInstance();
      final repository = SettingsRepository(preferences);

      expect(
        repository.load(systemLanguageCode: 'zh').themeColorId,
        AppSettings.defaultThemeColorId,
      );
    });

    test('拒绝写入白名单外的预设 ID', () async {
      SharedPreferences.setMockInitialValues({});
      final preferences = await SharedPreferences.getInstance();
      final repository = SettingsRepository(preferences);

      expect(
        () => repository.saveThemeColor('custom'),
        throwsArgumentError,
      );
      expect(preferences.getString('settings.theme_color'), isNull);
    });
  });
}
