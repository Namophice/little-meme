import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/core/fonts/font_catalog.dart';
import 'package:little_meme/core/fonts/font_family_info.dart';
import 'package:little_meme/core/fonts/font_preference.dart';
import 'package:little_meme/core/fonts/font_resolver.dart';

const _configuredDefault = FontPreference(
  source: FontSource.bundled,
  family: 'Noto Sans SC',
);

const _platformDefault = FontPreference(
  source: FontSource.system,
  family: 'sans-serif',
);

FontCatalog _catalog() => FontCatalog(
  items: const [
    FontFamilyInfo(
      source: FontSource.bundled,
      family: 'Noto Sans SC',
      displayName: 'Noto Sans SC',
      supportsZh: true,
      supportsEn: true,
    ),
    FontFamilyInfo(
      source: FontSource.bundled,
      family: 'Latin Only',
      displayName: 'Latin Only',
      supportsZh: false,
      supportsEn: true,
    ),
    FontFamilyInfo(
      source: FontSource.system,
      family: 'sans-serif',
      displayName: 'sans-serif',
    ),
  ],
);

void main() {
  group('FontResolver.resolve', () {
    test('已保存且可用时原样返回', () {
      const saved = FontPreference(
        source: FontSource.bundled,
        family: 'Noto Sans SC',
      );
      final result = FontResolver.resolve(
        saved: saved,
        savedLanguage: 'zh',
        catalog: _catalog(),
        configuredDefault: _configuredDefault,
        platformDefault: _platformDefault,
        languageCode: 'zh',
        catalogReady: true,
      );
      expect(result.preference, saved);
      expect(result.notice, isNull);
    });

    test('已保存字体缺失时回退默认字体并提示', () {
      const saved = FontPreference(source: FontSource.bundled, family: 'Ghost');
      final result = FontResolver.resolve(
        saved: saved,
        savedLanguage: 'zh',
        catalog: _catalog(),
        configuredDefault: _configuredDefault,
        platformDefault: _platformDefault,
        languageCode: 'zh',
        catalogReady: true,
      );
      expect(result.preference, _configuredDefault);
      expect(result.notice, FontResolver.noticeMissing);
    });

    test('目录未就绪时按默认渲染且不提示', () {
      const saved = FontPreference(source: FontSource.bundled, family: 'Ghost');
      final result = FontResolver.resolve(
        saved: saved,
        savedLanguage: 'zh',
        catalog: FontCatalog.empty,
        configuredDefault: _configuredDefault,
        platformDefault: _platformDefault,
        languageCode: 'zh',
        catalogReady: false,
      );
      expect(result.preference, _platformDefault);
      expect(result.notice, isNull);
    });

    test('切换语言后缺字时回退并提示', () {
      const saved = FontPreference(
        source: FontSource.bundled,
        family: 'Latin Only',
      );
      final result = FontResolver.resolve(
        saved: saved,
        savedLanguage: 'en',
        catalog: _catalog(),
        configuredDefault: _configuredDefault,
        platformDefault: _platformDefault,
        languageCode: 'zh',
        catalogReady: true,
      );
      expect(result.preference, _configuredDefault);
      expect(result.notice, FontResolver.noticeLanguage);
    });

    test('用户在当前语言下主动选择缺字字体时尊重选择', () {
      const saved = FontPreference(
        source: FontSource.bundled,
        family: 'Latin Only',
      );
      final result = FontResolver.resolve(
        saved: saved,
        savedLanguage: 'en',
        catalog: _catalog(),
        configuredDefault: _configuredDefault,
        platformDefault: _platformDefault,
        languageCode: 'en',
        catalogReady: true,
      );
      expect(result.preference, saved);
      expect(result.notice, isNull);
    });

    test('未选择时使用配置默认字体', () {
      final result = FontResolver.resolve(
        saved: null,
        savedLanguage: null,
        catalog: _catalog(),
        configuredDefault: _configuredDefault,
        platformDefault: _platformDefault,
        languageCode: 'zh',
        catalogReady: true,
      );
      expect(result.preference, _configuredDefault);
      expect(result.notice, isNull);
    });

    test('配置默认字体缺失时静默回退平台默认', () {
      final result = FontResolver.resolve(
        saved: null,
        savedLanguage: null,
        catalog: FontCatalog(
          items: const [
            FontFamilyInfo(
              source: FontSource.system,
              family: 'sans-serif',
              displayName: 'sans-serif',
            ),
          ],
        ),
        configuredDefault: _configuredDefault,
        platformDefault: _platformDefault,
        languageCode: 'zh',
        catalogReady: true,
      );
      expect(result.preference, _platformDefault);
      expect(result.notice, isNull);
    });

    test('配置默认字体为系统字体时直接采用', () {
      const systemDefault = FontPreference(
        source: FontSource.system,
        family: 'Serif UI',
      );
      final result = FontResolver.resolve(
        saved: null,
        savedLanguage: null,
        catalog: FontCatalog.empty,
        configuredDefault: systemDefault,
        platformDefault: _platformDefault,
        languageCode: 'zh',
        catalogReady: true,
      );
      expect(result.preference, systemDefault);
    });
  });
}
