import 'dart:io' show Platform, exit;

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
import 'platform/single_instance_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 先读偏好再解析路径（FR-UX33）：`settings.meme_dir` 决定表情包文件根目录。
  final preferences = await SharedPreferences.getInstance();
  final paths = await AppPaths.resolve(
    memeDir: preferences.getString('settings.meme_dir'),
  );
  await AppLogger.init(paths.logs);
  await paths.clearTmp();

  // 启动前注册默认字体（Noto Sans SC），保证首帧可用（FR-F05 / §7.7）；
  // 失败只记录日志，不阻塞启动。
  await _preloadDefaultFont();

  AppLogger.info(
    '${AppInfo.name} ${AppInfo.version} starting; data root: ${paths.root.path}',
  );

  // 单实例（FR-UX02）：非首实例通知已有实例唤起后退出，不初始化 UI。
  final singleInstance = singleInstanceServiceFor(
    isWindows: Platform.isWindows,
    isLinux: Platform.isLinux,
    isMacOS: Platform.isMacOS,
  );
  final isFirstInstance = await singleInstance.acquire();
  if (!isFirstInstance) {
    await singleInstance.notifyExisting();
    exit(0);
  }

  runApp(
    ProviderScope(
      overrides: [
        appPathsProvider.overrideWithValue(paths),
        sharedPreferencesProvider.overrideWithValue(preferences),
        singleInstanceServiceProvider.overrideWithValue(singleInstance),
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
