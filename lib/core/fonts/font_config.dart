import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show AssetBundle;

import '../logging/app_logger.dart';

/// `assets/fonts/fonts.json` 的内容：只登记内置默认字体的元数据（D-F08）。
///
/// 其余字体文件自动扫描并解析内部 `name` 表，不需要登记。
@immutable
class FontConfig {
  const FontConfig({this.defaultFont});

  /// 登记的内置默认字体；清单缺失或格式错误时为 null。
  final BundledFontConfig? defaultFont;

  static const empty = FontConfig();

  static Future<FontConfig> load(AssetBundle bundle) async {
    try {
      final raw = await bundle.loadString('assets/fonts/fonts.json');
      return parse(raw);
    } on Exception catch (error, stackTrace) {
      AppLogger.error(
        '加载 assets/fonts/fonts.json 失败，字体清单按空处理。',
        error,
        stackTrace,
      );
      return empty;
    }
  }

  static FontConfig parse(String raw) {
    final Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException catch (error, stackTrace) {
      AppLogger.error('fonts.json 不是合法 JSON。', error, stackTrace);
      return empty;
    }
    if (decoded is! Map<String, Object?>) {
      AppLogger.warning('fonts.json 顶层必须是 JSON 对象。');
      return empty;
    }
    final defaultFont = decoded['defaultFont'];
    if (defaultFont == null) {
      AppLogger.info('fonts.json 未登记默认字体，默认字体仅依赖 AppConfig。');
      return empty;
    }
    if (defaultFont is! Map<String, Object?>) {
      AppLogger.warning('fonts.json 的 defaultFont 必须是 JSON 对象。');
      return empty;
    }
    final config = BundledFontConfig.tryParse(defaultFont);
    if (config == null) {
      AppLogger.warning('fonts.json 的 defaultFont 字段无效，已忽略。');
      return empty;
    }
    return FontConfig(defaultFont: config);
  }
}

/// fonts.json 中登记的默认字体元数据。
@immutable
class BundledFontConfig {
  const BundledFontConfig({
    required this.family,
    required this.displayName,
    required this.asset,
    this.weightValue = 400,
    this.italic = false,
    this.license,
    this.licenseFile,
    this.fallbackFamilies = const [],
  });

  final String family;
  final String displayName;
  final String asset;
  final int weightValue;
  final bool italic;
  final String? license;
  final String? licenseFile;
  final List<String> fallbackFamilies;

  /// 校验并解析；无效时返回 null 并记录日志。
  static BundledFontConfig? tryParse(Map<String, Object?> json) {
    final family = _string(json['family']);
    final displayName = _string(json['displayName']);
    final asset = _string(json['asset']);
    if (family == null || displayName == null || asset == null) {
      return null;
    }
    final lower = asset.toLowerCase();
    if (!lower.endsWith('.ttf') && !lower.endsWith('.otf')) {
      AppLogger.warning('默认字体资产 $asset 不是 .ttf/.otf，已忽略。');
      return null;
    }
    var weightValue = 400;
    final weight = json['weight'];
    if (weight is int && weight >= 1 && weight <= 1000) {
      weightValue = weight;
    }
    final italic = json['style'] == 'italic';
    final fallbackFamilies = <String>[];
    final fallbackRaw = json['fallbackFamilies'];
    if (fallbackRaw is List) {
      for (final entry in fallbackRaw) {
        if (entry is String && entry.trim().isNotEmpty) {
          fallbackFamilies.add(entry.trim());
        }
      }
    }
    return BundledFontConfig(
      family: family,
      displayName: displayName,
      asset: asset,
      weightValue: weightValue,
      italic: italic,
      license: _string(json['license']),
      licenseFile: _string(json['licenseFile']),
      fallbackFamilies: fallbackFamilies,
    );
  }

  static String? _string(Object? value) {
    if (value is String && value.trim().isNotEmpty) {
      return value.trim();
    }
    return null;
  }
}
