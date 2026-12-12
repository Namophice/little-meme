import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:little_meme/core/fonts/bundled_font.dart';
import 'package:little_meme/core/fonts/bundled_font_loader.dart';
import 'package:little_meme/core/fonts/font_config.dart';
import 'package:little_meme/core/fonts/font_family_info.dart';
import 'package:little_meme/core/fonts/font_providers.dart';
import 'package:little_meme/core/fonts/language_coverage.dart';
import 'package:little_meme/platform/font_service.dart';

/// widget 测试用假字体数据与覆盖：避免真实资源 I/O 与 FontLoader 注册。

class StubSystemFontService implements SystemFontService {
  const StubSystemFontService();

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
      const SystemFontEnumerationResult.unsupported('test stub');
}

class StubBundledFontLoader extends BundledFontLoader {
  StubBundledFontLoader() : super(bundle: _NeverAssetBundle());

  @override
  Future<void> register({
    required String assetPath,
    required String family,
  }) async {
    // 测试环境不执行真实 FontLoader 注册。
  }
}

class _NeverAssetBundle extends AssetBundle {
  @override
  Future<ByteData> load(String key) async {
    throw UnsupportedError('test asset bundle');
  }
}

/// 覆盖 zh/en 探针的“Noto Sans SC”假资产。
BundledFontAsset testNotoAsset() => BundledFontAsset(
  assetPath: 'assets/fonts/NotoSansSC-Regular.ttf',
  family: 'Noto Sans SC',
  displayName: 'Noto Sans SC',
  weightValue: 400,
  codepoints: _probeCodepoints(LanguageProbes.zhProbe, LanguageProbes.enProbe),
);

/// 只覆盖英文探针的“Iosevka Curly Medium”假资产（缺中文字形）。
BundledFontAsset testIosevkaAsset() => BundledFontAsset(
  assetPath: 'assets/fonts/IosevkaCurly-Medium.ttf',
  family: 'Iosevka Curly Medium',
  displayName: 'Iosevka Curly Medium',
  weightValue: 500,
  codepoints: _probeCodepoints(LanguageProbes.enProbe),
);

Set<int> _probeCodepoints(String a, [String? b]) {
  final result = <int>{...a.runes};
  if (b != null) {
    result.addAll(b.runes);
  }
  return result;
}

/// 与 `assets/fonts/fonts.json` 一致的测试配置。
const testFontConfig = FontConfig(
  defaultFont: BundledFontConfig(
    family: 'Noto Sans SC',
    displayName: 'Noto Sans SC',
    asset: 'assets/fonts/NotoSansSC-Regular.ttf',
    weightValue: 400,
    italic: false,
    license: 'SIL Open Font License 1.1',
    licenseFile: 'assets/fonts/NotoSansSC-LICENSE.txt',
    fallbackFamilies: ['Microsoft YaHei UI', 'sans-serif'],
  ),
);

/// widget 测试中覆盖全部字体数据源（无 I/O）。
List<Override> fontTestOverrides() => [
  systemFontServiceProvider.overrideWithValue(const StubSystemFontService()),
  bundledFontLoaderProvider.overrideWithValue(StubBundledFontLoader()),
  fontConfigProvider.overrideWithValue(
    const AsyncData<FontConfig>(testFontConfig),
  ),
  bundledFontsProvider.overrideWithValue(
    AsyncData<List<BundledFontAsset>>([testNotoAsset(), testIosevkaAsset()]),
  ),
];
