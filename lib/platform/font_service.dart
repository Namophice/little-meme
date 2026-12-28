import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/fonts/font_family_info.dart';
import 'android/android_font_service.dart';
import 'macos/macos_font_service.dart';
import 'windows/windows_font_service.dart';

/// 系统字体枚举结果（FR-F04）。
///
/// 本期不实现全量枚举（D-F01），接口先保留：
/// 枚举不可用 / 失败时返回空列表 + 可展示的原因，不得阻塞首启。
@immutable
class SystemFontEnumerationResult {
  const SystemFontEnumerationResult({
    this.fonts = const [],
    this.unsupportedReason,
  });

  const SystemFontEnumerationResult.unsupported(String reason)
    : this(fonts: const [], unsupportedReason: reason);

  final List<FontFamilyInfo> fonts;

  /// 非 null 表示该平台暂不支持枚举（可作为 UI 提示）。
  final String? unsupportedReason;
}

/// 系统字体能力抽象。
///
/// 本期提供通用字体族映射（T-F03）；系统已安装字体的全量枚举在
/// 后续阶段实现（T-F04），本期返回空列表 + 原因。
abstract interface class SystemFontService {
  /// 通用字体族（系统默认 / 衬线 / 等宽）的平台映射。
  List<GenericFontFamily> genericFamilies();

  /// 平台默认字体族（字体回退链的最终兜底，FR-F09）。
  String get platformDefaultFamily;

  /// 枚举系统已安装字体（后续阶段）。
  Future<SystemFontEnumerationResult> enumerateInstalledFonts();
}

/// 未支持平台的降级实现：通用族使用 Flutter 默认族名。
final class UnsupportedSystemFontService implements SystemFontService {
  const UnsupportedSystemFontService();

  @override
  List<GenericFontFamily> genericFamilies() => const [
    GenericFontFamily(
      kind: GenericFontFamilyKind.sansSerif,
      family: 'sans-serif',
    ),
    GenericFontFamily(kind: GenericFontFamilyKind.serif, family: 'serif'),
    GenericFontFamily(
      kind: GenericFontFamilyKind.monospace,
      family: 'monospace',
    ),
  ];

  @override
  String get platformDefaultFamily => 'sans-serif';

  @override
  Future<SystemFontEnumerationResult> enumerateInstalledFonts() async =>
      const SystemFontEnumerationResult.unsupported('此平台暂不支持系统字体枚举（后续阶段实现）。');
}

final systemFontServiceProvider = Provider<SystemFontService>((ref) {
  if (Platform.isWindows) {
    return const WindowsSystemFontService();
  }
  if (Platform.isAndroid) {
    return const AndroidSystemFontService();
  }
  if (Platform.isMacOS) {
    return const MacosSystemFontService();
  }
  return const UnsupportedSystemFontService();
});
