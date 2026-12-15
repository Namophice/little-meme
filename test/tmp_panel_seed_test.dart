// 临时冒烟：1 万条种子验证面板收藏优先查询与计数不全量加载（AC-M4-09）。
// 跑完即删，不入库。
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/core/db/app_database.dart';
import 'package:little_meme/core/db/meme_filter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('1 万条种子：面板查询与计数计时', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);

    final swInsert = Stopwatch()..start();
    await database.batch((batch) {
      for (var i = 0; i < 10000; i++) {
        batch.insert(
          database.memes,
          MemesCompanion.insert(
            fileName: 'm$i.png',
            contentHash: 'h$i',
            format: 'png',
            width: 16,
            height: 16,
            byteSize: 1,
            importedAt: i,
            favoritedAt: Value(i.isOdd ? i : null),
          ),
        );
      }
    });
    swInsert.stop();

    final filter = const MemeFilter();
    // 首屏 120。
    final swPage = Stopwatch()..start();
    final page = await database.memeDao
        .watchFavoritesFirstPage(filter, limit: 120)
        .first;
    swPage.stop();
    expect(page.length, 120);
    // 收藏优先：前 120 全部为收藏项，且按导入时间倒序。
    expect(page.every((m) => m.favoritedAt != null), isTrue);
    for (var i = 1; i < page.length; i++) {
      expect(page[i - 1].importedAt > page[i].importedAt, isTrue);
    }

    final swCount = Stopwatch()..start();
    final count = await database.memeDao.watchFilteredCount(filter).first;
    swCount.stop();
    expect(count, 10000);

    final swTagless = Stopwatch()..start();
    final full = await database.memeDao
        .watchFavoritesFirstPage(filter, limit: 10000)
        .first;
    swTagless.stop();
    expect(full.length, 10000);

    // ignore: avoid_print
    print(
      'insert=${swInsert.elapsedMilliseconds}ms '
      'page120=${swPage.elapsedMilliseconds}ms '
      'count=${swCount.elapsedMilliseconds}ms '
      'full10000=${swTagless.elapsedMilliseconds}ms',
    );
  });
}
