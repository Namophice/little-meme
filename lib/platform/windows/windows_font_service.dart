import '../../core/fonts/font_family_info.dart';
import '../font_service.dart';

/// Windows 字体服务（T-F03）。
///
/// 本期只做通用字体族映射；系统字体全量枚举（DirectWrite）在
/// 后续阶段（T-F04）通过 MethodChannel 实现。
final class WindowsSystemFontService implements SystemFontService {
  const WindowsSystemFontService();

  /// Windows 通用族映射：系统默认 → Segoe UI、衬线 → Georgia、等宽 → Consolas。
  static const sansSerifFamily = 'Segoe UI';
  static const serifFamily = 'Georgia';
  static const monospaceFamily = 'Consolas';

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
      const SystemFontEnumerationResult.unsupported('Windows 系统字体枚举将在后续阶段实现。');
}
