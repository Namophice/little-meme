import 'package:flutter/foundation.dart';

import 'font_preference.dart';

/// 通用字体族种类（平台层映射到各平台实际字体族，T-F03）。
enum GenericFontFamilyKind { sansSerif, serif, monospace }

/// 通用字体族的平台映射结果。
@immutable
class GenericFontFamily {
  const GenericFontFamily({required this.kind, required this.family});

  final GenericFontFamilyKind kind;

  /// 平台映射后的实际字体族名（`TextStyle(fontFamily:)` 可用）。
  final String family;
}

/// 字体清单中的一项：开发者字体或（通用 / 后续阶段的系统）字体。
///
/// 唯一标识为“来源 + 字体族名”（FR-F03）。
@immutable
class FontFamilyInfo {
  const FontFamilyInfo({
    required this.source,
    required this.family,
    required this.displayName,
    this.genericKind,
    this.assetPath,
    this.weightValue,
    this.italic = false,
    this.license,
    this.licenseFile,
    this.fallbackFamilies = const [],
    this.supportsZh = true,
    this.supportsEn = true,
    this.isDefault = false,
  });

  /// 来源：开发者随包字体 / 系统（通用族）字体。
  final FontSource source;

  /// 字体族名，用于 `TextStyle(fontFamily:)`。
  final String family;

  /// 展示名称；通用字体族由 UI 按 [genericKind] 本地化。
  final String displayName;

  final GenericFontFamilyKind? genericKind;

  /// 开发者字体的资源路径（bundled 专用）。
  final String? assetPath;

  /// OS/2 usWeightClass（100–900）。
  final int? weightValue;

  final bool italic;

  final String? license;
  final String? licenseFile;

  /// 缺字时的回退字体族（来自开发者配置）。
  final List<String> fallbackFamilies;

  /// 是否覆盖简体中文常用字形（探针检测）。
  final bool supportsZh;

  /// 是否覆盖英文 / 数字 / 常用标点字形（探针检测）。
  final bool supportsEn;

  /// 是否为当前配置的默认字体。
  final bool isDefault;

  String get id => idOf(source, family);

  static String idOf(FontSource source, String family) =>
      '${source.name}:$family';

  bool get isBundled => source == FontSource.bundled;

  /// 是否覆盖指定界面语言的字形；未知语言一律视为覆盖。
  bool supportsLanguage(String languageCode) =>
      languageCode == 'zh' ? supportsZh : supportsEn;
}
