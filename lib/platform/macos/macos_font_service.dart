import '../../core/fonts/font_family_info.dart';
import '../font_service.dart';

/// macOS 字体服务（T-F03，实验性支持）。
///
/// 本期只做通用字体族映射；系统字体全量枚举在后续阶段实现。字体族映射为
/// 推荐值，未经真机验证（D-PKG-07）。
final class MacosSystemFontService implements SystemFontService {
  const MacosSystemFontService();

  /// macOS 通用族映射：无衬线 → PingFang SC、衬线 → Songti SC、等宽 → Menlo。
  static const sansSerifFamily = 'PingFang SC';
  static const serifFamily = 'Songti SC';
  static const monospaceFamily = 'Menlo';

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
      const SystemFontEnumerationResult.unsupported('macOS 系统字体枚举将在后续阶段实现。');
}
