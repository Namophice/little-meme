import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/services.dart'
    show AssetBundle, AssetManifest, ByteData, FontLoader, rootBundle;

import '../logging/app_logger.dart';
import 'bundled_font.dart';
import 'sfnt_parser.dart';

/// 扫描 `assets/fonts/`、解析字体元数据并按需用 [FontLoader] 动态注册。
///
/// - 启动时只注册默认字体（见 `main()` 预加载）；
/// - 打开字体选择器或选中某字体时再加载对应文件（懒加载，FR-F05）；
/// - 单个字体失败只影响自身，不阻塞应用（FR-F09）。
class BundledFontLoader {
  BundledFontLoader({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;

  /// 会话内已注册的字体族，避免重复加载（main 预加载与 Provider 实例共享）。
  static final Set<String> loadedFamilies = {};

  static bool _isSupported(String assetPath) {
    final lower = assetPath.toLowerCase();
    return lower.endsWith('.ttf') || lower.endsWith('.otf');
  }

  /// 扫描 `assets/fonts/` 下的字体资源路径（仅 .ttf / .otf，D-F12）。
  Future<List<String>> scan() async {
    try {
      final manifest = await AssetManifest.loadFromAssetBundle(_bundle);
      final paths =
          manifest
              .listAssets()
              .where(
                (path) =>
                    path.startsWith('assets/fonts/') && _isSupported(path),
              )
              .toList()
            ..sort();
      AppLogger.info('扫描到 ${paths.length} 个开发者字体资产。');
      return paths;
    } on Exception catch (error, stackTrace) {
      AppLogger.error('扫描 assets/fonts/ 失败，按无字体处理。', error, stackTrace);
      return const [];
    }
  }

  /// 解析全部字体文件（isolate 中解析 name/cmap，不阻塞 UI）。
  ///
  /// 解析失败或无法读取族名的文件会被跳过并记录日志。
  Future<List<BundledFontAsset>> parseAll() async {
    final paths = await scan();
    final assets = <BundledFontAsset>[];
    for (final path in paths) {
      try {
        final bytes = await _bundle.load(path);
        final raw = Uint8List.sublistView(
          bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
        );
        final info = await compute(_parseInIsolate, raw);
        final family = info.family;
        if (family == null || family.isEmpty) {
          AppLogger.warning('字体 $path 无法解析族名，已跳过。');
          continue;
        }
        assets.add(
          BundledFontAsset(
            assetPath: path,
            family: family,
            displayName: info.fullName ?? family,
            weightValue: info.weightValue,
            italic: info.italic,
            codepoints: info.codepoints,
          ),
        );
      } on Exception catch (error, stackTrace) {
        AppLogger.error('解析字体 $path 失败，已跳过。', error, stackTrace);
      }
    }
    assets.sort(
      (a, b) =>
          a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase()),
    );
    return assets;
  }

  /// 动态注册字体族；同一族已注册过会跳过。失败只记录日志，不抛出。
  Future<void> register({
    required String assetPath,
    required String family,
  }) async {
    if (loadedFamilies.contains(family)) {
      return;
    }
    try {
      final bytes = await _bundle.load(assetPath);
      final loader = FontLoader(family)..addFont(Future<ByteData>.value(bytes));
      await loader.load();
      loadedFamilies.add(family);
      AppLogger.info('字体族已注册：$family（$assetPath）');
    } on Exception catch (error, stackTrace) {
      AppLogger.error('字体族注册失败：$family（$assetPath）。', error, stackTrace);
    }
  }
}

SfntFontInfo _parseInIsolate(Uint8List bytes) => parseSfntFont(bytes);
