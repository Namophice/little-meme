import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/core/fonts/language_coverage.dart';

void main() {
  group('LanguageProbes.coversLanguage', () {
    test('中英探针都覆盖', () {
      final codepoints = <int>{
        ...LanguageProbes.zhProbe.runes,
        ...LanguageProbes.enProbe.runes,
      };
      expect(LanguageProbes.coversLanguage('zh', codepoints), isTrue);
      expect(LanguageProbes.coversLanguage('en', codepoints), isTrue);
    });

    test('只覆盖英文探针', () {
      final codepoints = <int>{...LanguageProbes.enProbe.runes};
      expect(LanguageProbes.coversLanguage('en', codepoints), isTrue);
      expect(LanguageProbes.coversLanguage('zh', codepoints), isFalse);
    });

    test('空覆盖', () {
      expect(LanguageProbes.coversLanguage('zh', const {}), isFalse);
      expect(LanguageProbes.coversLanguage('en', const {}), isFalse);
    });

    test('未知语言不参与过滤', () {
      expect(LanguageProbes.coversLanguage('fr', const {}), isTrue);
    });
  });
}
