import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/core/fonts/font_catalog.dart';
import 'package:little_meme/core/fonts/font_family_info.dart';
import 'package:little_meme/core/fonts/font_preference.dart';

import '../support/font_test_fakes.dart';

void main() {
  FontCatalog buildCatalog() => FontCatalog.build(
    bundled: [testIosevkaAsset(), testNotoAsset()],
    generic: const [
      GenericFontFamily(
        kind: GenericFontFamilyKind.sansSerif,
        family: 'sans-serif',
      ),
      GenericFontFamily(kind: GenericFontFamilyKind.serif, family: 'serif'),
      GenericFontFamily(
        kind: GenericFontFamilyKind.monospace,
        family: 'monospace',
      ),
    ],
    bundledDefault: testFontConfig.defaultFont,
    configuredDefault: const FontPreference(
      source: FontSource.bundled,
      family: 'Noto Sans SC',
    ),
  );

  group('FontCatalog.build', () {
    test('开发者字体在前并按显示名排序，通用族保持平台顺序', () {
      final catalog = buildCatalog();
      final families = catalog.items.map((item) => item.family).toList();
      expect(families, [
        'Iosevka Curly Medium',
        'Noto Sans SC',
        'sans-serif',
        'serif',
        'monospace',
      ]);
    });

    test('配置默认字体被标记 isDefault 且族名以 AppConfig 为准', () {
      final catalog = buildCatalog();
      final noto = catalog.findBy(
        source: FontSource.bundled,
        family: 'Noto Sans SC',
      );
      expect(noto, isNotNull);
      expect(noto!.isDefault, isTrue);
      expect(noto.displayName, 'Noto Sans SC');
      expect(noto.license, 'SIL Open Font License 1.1');
      expect(noto.fallbackFamilies, ['Microsoft YaHei UI', 'sans-serif']);
    });

    test('非默认开发者字体使用解析元数据', () {
      final catalog = buildCatalog();
      final iosevka = catalog.findBy(
        source: FontSource.bundled,
        family: 'Iosevka Curly Medium',
      );
      expect(iosevka, isNotNull);
      expect(iosevka!.isDefault, isFalse);
      expect(iosevka.weightValue, 500);
      expect(iosevka.license, isNull);
    });
  });

  group('FontCatalog.visible', () {
    test('默认按当前语言过滤缺字字体', () {
      final catalog = buildCatalog();
      final zhVisible = catalog
          .visible(languageCode: 'zh', showAll: false)
          .map((item) => item.family)
          .toList();
      expect(zhVisible, isNot(contains('Iosevka Curly Medium')));
      expect(zhVisible, contains('Noto Sans SC'));

      final enVisible = catalog
          .visible(languageCode: 'en', showAll: false)
          .map((item) => item.family)
          .toList();
      expect(enVisible, contains('Iosevka Curly Medium'));
    });

    test('显示全部时包含缺字字体', () {
      final catalog = buildCatalog();
      final visible = catalog.visible(languageCode: 'zh', showAll: true);
      expect(
        visible.map((item) => item.family),
        contains('Iosevka Curly Medium'),
      );
    });

    test('搜索不区分大小写并匹配族名与显示名', () {
      final catalog = buildCatalog();
      final byDisplay = catalog.visible(
        languageCode: 'zh',
        showAll: true,
        query: 'ios',
      );
      expect(byDisplay, hasLength(1));
      expect(byDisplay.single.family, 'Iosevka Curly Medium');

      final byFamily = catalog.visible(
        languageCode: 'zh',
        showAll: false,
        query: 'noto',
      );
      expect(byFamily.single.family, 'Noto Sans SC');
    });
  });

  test('findBy 与 itemById', () {
    final catalog = buildCatalog();
    final item = catalog.findBy(source: FontSource.system, family: 'serif');
    expect(item, isNotNull);
    expect(catalog.itemById(item!.id), same(item));
    expect(catalog.findBy(source: FontSource.bundled, family: 'Ghost'), isNull);
  });
}
