import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/app/app_shell.dart';
import 'package:little_meme/app/l10n/generated/app_localizations.dart';
import 'package:little_meme/app/theme/app_theme.dart';
import 'package:little_meme/core/db/daos/tag_dao.dart';
import 'package:little_meme/core/db/database_providers.dart';
import 'package:little_meme/core/storage/app_paths.dart';
import 'package:little_meme/core/storage/storage_providers.dart';
import 'package:little_meme/features/settings/application/settings_controller.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/font_test_fakes.dart';

void main() {
  testWidgets('debug shell', (tester) async {
    SharedPreferences.setMockInitialValues({'settings.locale': 'zh'});
    final preferences = await SharedPreferences.getInstance();

    final paths = AppPaths(
      root: Directory('/tmp/little_meme_test_root'),
      memes: Directory('/tmp/little_meme_test_root/memes'),
      thumbs: Directory('/tmp/little_meme_test_root/thumbs'),
      tmp: Directory('/tmp/little_meme_test_root/tmp'),
      logs: Directory('/tmp/little_meme_test_root/logs'),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(preferences),
          appPathsProvider.overrideWithValue(paths),
          memeCountProvider.overrideWithValue(const AsyncData<int>(0)),
          tagSummariesProvider.overrideWithValue(
            const AsyncData<List<TagWithCount>>([]),
          ),
          ...fontTestOverrides(),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('zh'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          home: const AppShell(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('还没有表情'), findsOneWidget);
    expect(find.text('导入表情'), findsWidgets);
    expect(find.text('标签管理'), findsOneWidget);
    expect(find.text('设置'), findsOneWidget);
  });
}
