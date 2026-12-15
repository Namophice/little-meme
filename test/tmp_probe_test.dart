import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/core/db/app_database.dart' show Meme;
import 'package:little_meme/features/library/presentation/library_page.dart';
import 'package:little_meme/features/library/presentation/meme_grid.dart';
import 'package:prism_ui/prism_ui.dart';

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

void _dump(WidgetTester tester, String tag) {
  // ignore: avoid_print
  print('[$tag]');
  final probes = <String, Finder>{
    'LibraryPage': find.byType(LibraryPage),
    'SearchField': find.byType(SearchField),
    'MemeGrid': find.byType(MemeGrid),
    'GridView': find.byType(GridView),
    'countLabel': find.byKey(const ValueKey('library_count_label')),
    'countText': find.textContaining('张'),
  };
  probes.forEach((name, finder) {
    final rects = finder
        .evaluate()
        .map((_) => tester.getRect(finder.first))
        .toList();
    // ignore: avoid_print
    print('  $name: $rects');
  });
  final pageCtx = tester.element(find.byType(LibraryPage));
  final mq = MediaQuery.of(pageCtx);
  final theme = Theme.of(pageCtx);
  // ignore: avoid_print
  print('  mediaQuery.padding=${mq.padding} viewPadding=${mq.viewPadding}');
  // ignore: avoid_print
  print('  scaffoldBackgroundColor=${theme.colorScheme.surfaceContainerLowest}');
}

void main() {
  testWidgets('probe desktop', (tester) async {
    await pumpPrismApp(
      tester,
      viewSize: const Size(1400, 900),
      memeCount: 2,
      gridMemes: [_meme(1), _meme(2)],
    );
    _dump(tester, 'desktop');
  });

  testWidgets('probe mobile', (tester) async {
    await pumpPrismApp(
      tester,
      viewSize: const Size(400, 800),
      memeCount: 2,
      gridMemes: [_meme(1), _meme(2)],
    );
    _dump(tester, 'mobile');
  });
}
