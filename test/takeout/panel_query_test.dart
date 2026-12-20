import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/core/db/app_database.dart';
import 'package:little_meme/core/db/meme_filter.dart';
import 'package:little_meme/core/db/sort.dart';

/// 快捷面板查询契约（take-out FR-M4-04）：收藏优先展示排序、与库页共享筛选、
/// 仅 `limit` 递增分页。
void main() {
  Future<int> insertMeme(
    AppDatabase database, {
    required String fileName,
    required String contentHash,
    int importedAt = 0,
    int? favoritedAt,
    String format = 'png',
  }) {
    return database.memeDao.insertMeme(
      MemesCompanion.insert(
        fileName: fileName,
        contentHash: contentHash,
        format: format,
        width: 16,
        height: 16,
        byteSize: 1,
        importedAt: importedAt,
        favoritedAt: Value(favoritedAt),
      ),
    );
  }

  group('收藏优先展示排序（A-M4-04）', () {
    test('收藏在前，其余按导入时间倒序；忽略 filter.sort', () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      // 乱序插入：老收藏、新普通、旧普通、新收藏。
      final oldFav = await insertMeme(
        database,
        fileName: 'old_fav.png',
        contentHash: 'h1',
        importedAt: 100,
        favoritedAt: 150,
      );
      final newPlain = await insertMeme(
        database,
        fileName: 'new_plain.png',
        contentHash: 'h2',
        importedAt: 300,
      );
      final oldPlain = await insertMeme(
        database,
        fileName: 'old_plain.png',
        contentHash: 'h3',
        importedAt: 50,
      );
      final newFav = await insertMeme(
        database,
        fileName: 'new_fav.png',
        contentHash: 'h4',
        importedAt: 200,
        favoritedAt: 250,
      );

      for (final sort in MemeSort.values) {
        final page = await database.memeDao
            .watchFavoritesFirstPage(
              MemeFilter(sort: sort, randomSeed: 42),
              limit: 10,
            )
            .first;
        expect(
          page.map((meme) => meme.id).toList(),
          // 收藏优先（组内按导入时间倒序）→ 普通按导入时间倒序。
          [newFav, oldFav, newPlain, oldPlain],
          reason: 'sort=$sort 不应影响面板展示排序',
        );
      }
    });

    test('收藏优先保持稳定平局（id DESC）', () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final a = await insertMeme(
        database,
        fileName: 'a.png',
        contentHash: 'h1',
        importedAt: 100,
        favoritedAt: 100,
      );
      final b = await insertMeme(
        database,
        fileName: 'b.png',
        contentHash: 'h2',
        importedAt: 100,
        favoritedAt: 100,
      );
      final page = await database.memeDao
          .watchFavoritesFirstPage(const MemeFilter(), limit: 10)
          .first;
      expect(page.map((meme) => meme.id).toList(), [b, a]);
    });
  });

  group('面板与库页共享筛选语义', () {
    test('收藏优先 + 标签交集优先叠加：收藏仍先于标签交集', () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final tagA = await database.tagDao.createTag(name: '甲');
      final tagB = await database.tagDao.createTag(name: '乙');
      // favBoth：收藏 + 双标签（交集）；plainBoth：双标签未收藏；
      // favOne：收藏 + 单标签。
      final favBoth = await insertMeme(
        database,
        fileName: 'fav_both.png',
        contentHash: 'h1',
        importedAt: 100,
        favoritedAt: 100,
      );
      final plainBoth = await insertMeme(
        database,
        fileName: 'plain_both.png',
        contentHash: 'h2',
        importedAt: 200,
      );
      final favOne = await insertMeme(
        database,
        fileName: 'fav_one.png',
        contentHash: 'h3',
        importedAt: 300,
        favoritedAt: 300,
      );
      await database.tagDao.attachToMemes(
        memeIds: [favBoth, plainBoth],
        tagId: tagA,
      );
      await database.tagDao.attachToMemes(
        memeIds: [favBoth, plainBoth],
        tagId: tagB,
      );
      await database.tagDao.attachToMemes(memeIds: [favOne], tagId: tagA);

      final filter = MemeFilter(tagIds: {tagA, tagB});
      final page = await database.memeDao
          .watchFavoritesFirstPage(filter, limit: 10)
          .first;
      expect(
        page.map((meme) => meme.id).toList(),
        // 排序项依次：收藏置首 → 标签交集优先 → 导入时间倒序（计划口径）。
        [favBoth, favOne, plainBoth],
        reason: '收藏置首；组内标签交集（双标签）先于单标签，再按导入时间倒序',
      );
    });

    test('搜索词与收藏优先取交集（面板搜索过滤）', () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final tag = await database.tagDao.createTag(name: '熊猫头');
      final hit = await insertMeme(
        database,
        fileName: 'hit.png',
        contentHash: 'h1',
        importedAt: 100,
        favoritedAt: 100,
      );
      final miss = await insertMeme(
        database,
        fileName: 'miss.png',
        contentHash: 'h2',
        importedAt: 200,
      );
      await database.tagDao.attachToMemes(memeIds: [hit], tagId: tag);
      final otherTag = await database.tagDao.createTag(name: '其他');
      await database.tagDao.attachToMemes(memeIds: [miss], tagId: otherTag);

      final page = await database.memeDao
          .watchFavoritesFirstPage(
            const MemeFilter(query: '熊猫'),
            limit: 10,
          )
          .first;
      expect(page.map((meme) => meme.id).toList(), [hit]);
    });
  });

  group('面板分页（limit 递增重查）', () {
    test('limit 递增无重复无遗漏，收藏优先稳定翻页', () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      // 10 条：奇数收藏，偶数普通，导入时间递增。
      for (var i = 0; i < 10; i++) {
        await insertMeme(
          database,
          fileName: 'm$i.png',
          contentHash: 'h$i',
          importedAt: i * 10,
          favoritedAt: i.isOdd ? i * 10 + 5 : null,
        );
      }
      final filter = const MemeFilter();
      final full = await database.memeDao
          .watchFavoritesFirstPage(filter, limit: 10)
          .first;
      expect(full.length, 10);

      final seen = <int>[];
      for (final limit in [3, 6, 10]) {
        final page = await database.memeDao
            .watchFavoritesFirstPage(filter, limit: limit)
            .first;
        expect(page.length, limit);
        expect(page.map((meme) => meme.id), full.take(limit).map((m) => m.id));
        seen.addAll(page.map((meme) => meme.id));
      }
      // 递增重查模式下最终页覆盖全集且无重复。
      expect(seen.toSet().length, 10);
    });

    test('count 与收藏优先分页口径一致（同 WHERE 条件）', () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      for (var i = 0; i < 5; i++) {
        await insertMeme(
          database,
          fileName: 'm$i.png',
          contentHash: 'h$i',
          importedAt: i,
          favoritedAt: i.isEven ? i : null,
        );
      }
      const filter = MemeFilter(onlyFavorites: true);
      final count = await database.memeDao.watchFilteredCount(filter).first;
      final page = await database.memeDao
          .watchFavoritesFirstPage(filter, limit: 120)
          .first;
      expect(count, 3);
      expect(page.length, count);
    });
  });
}
