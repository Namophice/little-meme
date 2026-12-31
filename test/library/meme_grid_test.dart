import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/core/db/app_database.dart' show Meme;
import 'package:little_meme/features/library/presentation/meme_grid.dart';

import '../support/pump_prism_app.dart';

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
  testWidgets('库页非空时渲染只读网格（D-P07）', (tester) async {
    await pumpPrismApp(
      tester,
      viewSize: const Size(1400, 900),
      memeCount: 2,
      gridMemes: [_meme(1), _meme(2)],
    );

    expect(find.byType(MemeGrid), findsOneWidget);
    expect(find.text('gridComingSoon'), findsNothing);
    // 瓦片存在（图片在 FakeAsync 中保持加载态，不影响结构断言）。
    expect(find.byType(ClipRRect), findsNWidgets(2));
    expect(find.textContaining('共 2 张'), findsOneWidget);
  });

  testWidgets('筛选激活时不再显示 M3 提示，计数随筛选口径（FR-M3-15）', (
    tester,
  ) async {
    await pumpPrismApp(
      tester,
      viewSize: const Size(1400, 900),
      memeCount: 1,
      gridMemes: [_meme(1)],
    );

    // 库页筛选行的「仅收藏」胶囊（D-TS-03）。
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('library_filter_row')),
        matching: find.text('仅收藏'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('筛选将在 M3 上线'), findsNothing);
    expect(find.byType(MemeGrid), findsOneWidget);
    expect(find.textContaining('筛选出 1 张'), findsOneWidget);
  });

  testWidgets('空库显示空状态而非网格', (tester) async {
    await pumpPrismApp(tester, viewSize: const Size(1400, 900));

    expect(find.byType(MemeGrid), findsNothing);
    expect(find.text('还没有表情'), findsOneWidget);
  });
}
