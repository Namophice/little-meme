import 'package:flutter/foundation.dart';

/// 字体来源：开发者随包字体 / 系统字体。
enum FontSource { bundled, system }

/// 字体选择（来源 + 字体族名）。
///
/// 以“来源 + 字体族名”作为唯一标识，避免开发者字体与系统字体同名时
/// 冲突（FR-F03）。
@immutable
class FontPreference {
  const FontPreference({
    required this.source,
    required this.family,
    this.fallbackFamilies = const [],
  });

  final FontSource source;

  /// 字体族名，用于 `TextStyle(fontFamily:)`。
  final String family;

  /// 缺字时的回退字体族（可选，来自开发者配置）。
  final List<String> fallbackFamilies;

  @override
  bool operator ==(Object other) =>
      other is FontPreference &&
      other.source == source &&
      other.family == family;

  @override
  int get hashCode => Object.hash(source, family);

  @override
  String toString() => 'FontPreference(${source.name}: $family)';
}
