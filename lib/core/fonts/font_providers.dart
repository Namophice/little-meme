import 'package:flutter/services.dart' show AssetBundle, rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'bundled_font.dart';
import 'bundled_font_loader.dart';
import 'font_config.dart';

/// 字体资源 bundle；测试中可覆盖以避免真实 I/O。
final fontAssetBundleProvider = Provider<AssetBundle>((ref) => rootBundle);

/// 开发者字体加载器（扫描 / 解析 / 懒加载注册）。
final bundledFontLoaderProvider = Provider<BundledFontLoader>(
  (ref) => BundledFontLoader(bundle: ref.watch(fontAssetBundleProvider)),
);

/// `assets/fonts/fonts.json` 解析结果（默认字体元数据）。
final fontConfigProvider = FutureProvider<FontConfig>(
  (ref) => FontConfig.load(ref.watch(fontAssetBundleProvider)),
);

/// 已解析的开发者字体列表（含内部 name / cmap 解析结果）。
final bundledFontsProvider = FutureProvider<List<BundledFontAsset>>(
  (ref) => ref.watch(bundledFontLoaderProvider).parseAll(),
);
