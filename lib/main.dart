import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'app/app_config.dart';
import 'app/app_info.dart';
import 'core/fonts/bundled_font_loader.dart';
import 'core/fonts/font_config.dart';
import 'core/logging/app_logger.dart';
import 'core/storage/app_paths.dart';
import 'core/storage/storage_providers.dart';
import 'features/settings/application/settings_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final paths = await AppPaths.resolve();
  await AppLogger.init(paths.logs);
  await paths.clearTmp();

  // 启动前注册默认字体（Noto Sans SC），保证首帧可用（FR-F05 / §7.7）；
  // 失败只记录日志，不阻塞启动。
  await _preloadDefaultFont();

  final preferences = await SharedPreferences.getInstance();
  AppLogger.info(
    '${AppInfo.name} ${AppInfo.version} starting; data root: ${paths.root.path}',
  );

  runApp(
    ProviderScope(
      overrides: [
        appPathsProvider.overrideWithValue(paths),
        sharedPreferencesProvider.overrideWithValue(preferences),
      ],
      child: const LittleMemeApp(),
    ),
  );
}

Future<void> _preloadDefaultFont() async {
  try {
    final config = await FontConfig.load(rootBundle)
        .timeout(const Duration(seconds: 5));
    final defaultFont = config.defaultFont;
    if (defaultFont == null) {
      AppLogger.warning('fonts.json 未登记默认字体，跳过启动预加载。');
      return;
    }
    final family = AppConfig.defaultFont.family;
    if (defaultFont.family != family) {
      AppLogger.warning(
        'fonts.json 默认字体族 ${defaultFont.family} 与 AppConfig 的 '
        '$family 不一致，以 AppConfig 为准。',
      );
    }
    final loader = BundledFontLoader();
    await loader
        .register(assetPath: defaultFont.asset, family: family)
        .timeout(const Duration(seconds: 10));
  } on Exception catch (error, stackTrace) {
    AppLogger.error('默认字体预加载失败，使用平台默认字体。', error, stackTrace);
  }
}
