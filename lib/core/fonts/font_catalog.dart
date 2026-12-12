import 'package:flutter/foundation.dart';

import 'bundled_font.dart';
import 'font_config.dart';
import 'font_family_info.dart';
import 'font_preference.dart';
import 'language_coverage.dart';

/// 字体清单：合并开发者字体与通用字体族，标记默认字体（T-F01/FR-F03）。
@immutable
class FontCatalog {
  const FontCatalog({this.items = const []});

  static const empty = FontCatalog();

  final List<FontFamilyInfo> items;

  static FontCatalog build({
    required List<BundledFontAsset> bundled,
    required List<GenericFontFamily> generic,
    required BundledFontConfig? bundledDefault,
    required FontPreference configuredDefault,
  }) {
    final items = <FontFamilyInfo>[];
    for (final asset in bundled) {
      final isConfiguredDefault =
          configuredDefault.source == FontSource.bundled &&
          asset.family == configuredDefault.family;
      final isListedDefault =
          bundledDefault != null && asset.assetPath == bundledDefault.asset;
      items.add(
        FontFamilyInfo(
          source: FontSource.bundled,
          // 配置默认字体的族名以 AppConfig 为准，保证主题与注册一致。
          family: isConfiguredDefault ? configuredDefault.family : asset.family,
          displayName: isListedDefault
              ? bundledDefault.displayName
              : asset.displayName,
          assetPath: asset.assetPath,
          weightValue: isListedDefault
              ? bundledDefault.weightValue
              : asset.weightValue,
          italic: isListedDefault ? bundledDefault.italic : asset.italic,
          license: isListedDefault ? bundledDefault.license : null,
          licenseFile: isListedDefault ? bundledDefault.licenseFile : null,
          fallbackFamilies: isListedDefault
              ? bundledDefault.fallbackFamilies
              : const [],
          supportsZh: LanguageProbes.coversLanguage('zh', asset.codepoints),
          supportsEn: LanguageProbes.coversLanguage('en', asset.codepoints),
          isDefault: isConfiguredDefault,
        ),
      );
    }
    // 通用字体族按平台定义顺序（系统默认 / 衬线 / 等宽）。
    for (final family in generic) {
      items.add(
        FontFamilyInfo(
          source: FontSource.system,
          family: family.family,
          displayName: family.family,
          genericKind: family.kind,
          supportsZh: true,
          supportsEn: true,
        ),
      );
    }
    // 同一来源内按显示名称排序；开发者字体排在通用字体之前（FR-F03）。
    final bundledItems = items.where((item) => item.isBundled).toList()
      ..sort(
        (a, b) =>
            a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase()),
      );
    final systemItems = items.where((item) => !item.isBundled).toList();
    return FontCatalog(items: [...bundledItems, ...systemItems]);
  }

  FontFamilyInfo? findBy({required FontSource source, required String family}) {
    for (final item in items) {
      if (item.source == source && item.family == family) {
        return item;
      }
    }
    return null;
  }

  FontFamilyInfo? itemById(String id) {
    for (final item in items) {
      if (item.id == id) {
        return item;
      }
    }
    return null;
  }

  /// 按当前语言、显示全部开关与搜索词过滤（FR-F03）。
  List<FontFamilyInfo> visible({
    required String languageCode,
    required bool showAll,
    String query = '',
  }) {
    final q = query.trim().toLowerCase();
    return items.where((item) {
      if (!showAll && !item.supportsLanguage(languageCode)) {
        return false;
      }
      if (q.isEmpty) {
        return true;
      }
      return item.displayName.toLowerCase().contains(q) ||
          item.family.toLowerCase().contains(q);
    }).toList();
  }
}
