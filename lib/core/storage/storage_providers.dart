import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_paths.dart';
import 'meme_directory_migrator.dart';
import 'meme_storage.dart';

/// 在 `main()` 中通过 `overrideWithValue` 注入已解析的路径。
final appPathsProvider = Provider<AppPaths>((ref) {
  throw UnimplementedError(
    'appPathsProvider must be overridden in main() before running the app.',
  );
});

final memeStorageProvider = Provider<MemeStorage>(
  (ref) => MemeStorage(ref.watch(appPathsProvider)),
);

/// 表情包文件目录迁移器（FR-UX34）；进度与取消信号由调用方按次传入。
final memeDirMigratorProvider = Provider<MemeDirMigrator>(
  (ref) => MemeDirMigrator(paths: ref.watch(appPathsProvider)),
);
