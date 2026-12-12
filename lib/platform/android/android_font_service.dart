import '../../core/fonts/font_family_info.dart';
import '../font_service.dart';

/// Android 字体服务（T-F03）。
///
/// 本期只做通用字体族映射；系统字体全量枚举（FontManager.getSystemFonts，
/// API 29+）在后续阶段（T-F04）实现，API 28 及以下降级为通用族。
final class AndroidSystemFontService implements SystemFontService {
  const AndroidSystemFontService();

  static const sansSerifFamily = 'sans-serif';
  static const serifFamily = 'serif';
  static const monospaceFamily = 'monospace';

  @override
  List<GenericFontFamily> genericFamilies() => const [
    GenericFontFamily(
      kind: GenericFontFamilyKind.sansSerif,
      family: sansSerifFamily,
    ),
    GenericFontFamily(kind: GenericFontFamilyKind.serif, family: serifFamily),
    GenericFontFamily(
      kind: GenericFontFamilyKind.monospace,
      family: monospaceFamily,
    ),
  ];

  @override
  String get platformDefaultFamily => sansSerifFamily;

  @override
  Future<SystemFontEnumerationResult> enumerateInstalledFonts() async =>
      const SystemFontEnumerationResult.unsupported('Android 系统字体枚举将在后续阶段实现。');
}
