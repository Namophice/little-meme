import 'package:flutter/foundation.dart';

import 'language_coverage.dart';

/// 解析完成的开发者字体资产（`assets/fonts/` 下的 .ttf / .otf）。
@immutable
class BundledFontAsset {
  const BundledFontAsset({
    required this.assetPath,
    required this.family,
    required this.displayName,
    this.weightValue,
    this.italic = false,
    this.codepoints = const {},
  });

  final String assetPath;

  /// 从内部 `name` 表解析出的字体族名。
  final String family;

  /// 显示名（fullName，缺失时退回 family）。
  final String displayName;

  /// OS/2 usWeightClass（100–900）。
  final int? weightValue;

  final bool italic;

  /// cmap 字形覆盖码位集合。
  final Set<int> codepoints;

  bool coversLanguage(String languageCode) =>
      LanguageProbes.coversLanguage(languageCode, codepoints);
}
