import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/core/db/app_database.dart' show Meme;

import 'support/pump_prism_app.dart';

Meme _meme(int id) => Meme(
  id: id,
  fileName: 'ab/cd/file$id.png',
  thumbName: null,
  contentHash: 'hash-$id',
  format: 'png',
  isAnimated: false,
  width: 16,
  height: 16,
  byteSize: 10,
  importedAt: id,
  favoritedAt: null,
);

void main() {
  for (final dark in [false, true]) {
    testWidgets('golden ${dark ? 'dark' : 'light'} desktop', (tester) async {
      await pumpPrismApp(
        tester,
        initialValues: {
          'settings.locale': 'zh',
          'onboarding.completed': true,
          'settings.theme_mode': dark ? 'dark' : 'light',
        },
        viewSize: const Size(1400, 900),
        memeCount: 6,
        gridMemes: List.generate(6, (i) => _meme(i + 1)),
      );
      await expectLater(
        find.byType(WidgetsApp),
        matchesGoldenFile('tmp_goldens/desktop_${dark ? 'dark' : 'light'}.png'),
      );
    });
  }

  testWidgets('golden mobile', (tester) async {
    await pumpPrismApp(
      tester,
      viewSize: const Size(400, 800),
      memeCount: 6,
      gridMemes: List.generate(6, (i) => _meme(i + 1)),
    );
    await expectLater(
      find.byType(WidgetsApp),
      matchesGoldenFile('tmp_goldens/mobile_light.png'),
    );
  });
}
