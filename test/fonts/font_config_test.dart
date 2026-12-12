import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/core/fonts/font_config.dart';

void main() {
  group('FontConfig.parse', () {
    test('解析合法清单', () {
      const raw = '''
{
  "defaultFont": {
    "family": "Noto Sans SC",
    "displayName": "Noto Sans SC",
    "asset": "assets/fonts/NotoSansSC-Regular.ttf",
    "weight": 400,
    "style": "normal",
    "license": "SIL Open Font License 1.1",
    "licenseFile": "assets/fonts/NotoSansSC-LICENSE.txt",
    "fallbackFamilies": ["Microsoft YaHei UI", "sans-serif"]
  }
}
''';
      final config = FontConfig.parse(raw);
      final font = config.defaultFont;
      expect(font, isNotNull);
      expect(font!.family, 'Noto Sans SC');
      expect(font.displayName, 'Noto Sans SC');
      expect(font.asset, 'assets/fonts/NotoSansSC-Regular.ttf');
      expect(font.weightValue, 400);
      expect(font.italic, isFalse);
      expect(font.license, 'SIL Open Font License 1.1');
      expect(font.licenseFile, 'assets/fonts/NotoSansSC-LICENSE.txt');
      expect(font.fallbackFamilies, ['Microsoft YaHei UI', 'sans-serif']);
    });

    test('非法 JSON 返回空清单', () {
      expect(FontConfig.parse('not json').defaultFont, isNull);
    });

    test('顶层不是对象返回空清单', () {
      expect(FontConfig.parse('[1,2,3]').defaultFont, isNull);
    });

    test('缺少 defaultFont 返回空清单', () {
      expect(FontConfig.parse('{}').defaultFont, isNull);
    });

    test('defaultFont 字段无效返回空清单', () {
      const raw = '{"defaultFont": {"family": "X"}}';
      expect(FontConfig.parse(raw).defaultFont, isNull);
    });

    test('字体资产不是 .ttf/.otf 时忽略', () {
      const raw =
          '{"defaultFont": {"family": "X", "displayName": "X", '
          '"asset": "assets/fonts/x.woff2"}}';
      expect(FontConfig.parse(raw).defaultFont, isNull);
    });

    test('字重越界回退到 400', () {
      const raw =
          '{"defaultFont": {"family": "X", "displayName": "X", '
          '"asset": "assets/fonts/x.ttf", "weight": 5000}}';
      final font = FontConfig.parse(raw).defaultFont;
      expect(font!.weightValue, 400);
    });

    test('style italic 生效', () {
      const raw =
          '{"defaultFont": {"family": "X", "displayName": "X", '
          '"asset": "assets/fonts/x.ttf", "style": "italic"}}';
      expect(FontConfig.parse(raw).defaultFont!.italic, isTrue);
    });

    test('fallbackFamilies 过滤非字符串项', () {
      const raw =
          '{"defaultFont": {"family": "X", "displayName": "X", '
          '"asset": "assets/fonts/x.ttf", '
          '"fallbackFamilies": ["A", 1, "", "B"]}}';
      expect(FontConfig.parse(raw).defaultFont!.fallbackFamilies, ['A', 'B']);
    });
  });
}
