import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_paths.dart';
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
