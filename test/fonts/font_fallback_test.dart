import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/app/app.dart';
import 'package:little_meme/core/db/daos/tag_dao.dart';
import 'package:little_meme/core/db/database_providers.dart';
import 'package:little_meme/core/storage/app_paths.dart';
import 'package:little_meme/core/storage/storage_providers.dart';
import 'package:little_meme/features/settings/application/settings_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/font_test_fakes.dart';

/// 已选字体缺失时自动切回默认字体并提示（D-F16 / FR-F09）。
void main() {
  testWidgets('missing saved font falls back with a notice', (tester) async {
    SharedPreferences.setMockInitialValues({
      'settings.locale': 'zh',
      'settings.font_source': 'bundled',
      'settings.font_family': 'Ghost Font',
      'settings.font_language': 'zh',
      'onboarding.completed': true,
      'onboarding.typography_completed': true,
    });
    final preferences = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(preferences),
          appPathsProvider.overrideWithValue(_testPaths()),
          memeCountProvider.overrideWithValue(const AsyncData<int>(0)),
          tagSummariesProvider.overrideWithValue(
            const AsyncData<List<TagWithCount>>([]),
          ),
          ...fontTestOverrides(),
        ],
        child: const LittleMemeApp(),
      ),
    );
    await tester.pumpAndSettle();

    // 自动切回默认字体并提示用户。
    expect(find.text('之前选择的字体不可用，已自动切回默认字体。'), findsOneWidget);

    // 持久化值同步更新，避免下次启动重复触发。
    expect(preferences.getString('settings.font_family'), 'Noto Sans SC');
    expect(preferences.getString('settings.font_source'), 'bundled');

    // 清掉 SnackBar 定时器。
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });
}

AppPaths _testPaths() => AppPaths(
  root: Directory('/tmp/little_meme_test_root'),
  memes: Directory('/tmp/little_meme_test_root/memes'),
  thumbs: Directory('/tmp/little_meme_test_root/thumbs'),
  tmp: Directory('/tmp/little_meme_test_root/tmp'),
  logs: Directory('/tmp/little_meme_test_root/logs'),
);
