import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/core/db/app_database.dart';
import 'package:little_meme/core/db/meme_filter.dart';
import 'package:little_meme/core/db/sort.dart';

/// M3 筛选查询契约（`docs/design/library-organize.md` §2.15）的数据层测试。
void main() {
    Future<int> insertMeme(
        AppDatabase database, {
        required String fileName,
        required String contentHash,
        int importedAt = 0,
        bool isAnimated = false,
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
                isAnimated: Value(isAnimated),
                favoritedAt: Value(favoritedAt),
            ),
        );
    }

    group('标签并集与交集优先', () {
        test('并集展示、交集优先、平局按排序并以 id 平局', () async {
            final database = AppDatabase(NativeDatabase.memory());
            addTearDown(database.close);
            final tagA = await database.tagDao.createTag(name: '甲');
            final tagB = await database.tagDao.createTag(name: '乙');
            // m1 命中 2 个标签（交集优先）；m2 / m3 各命中 1 个且 imported_at 相同
            //（平局按 id）；m4 未打标签不应出现。
            final m1 = await insertMeme(
                database,
                fileName: 'a/1.png',
                contentHash: 'h1',
                importedAt: 300,
            );
            final m2 = await insertMeme(
                database,
                fileName: 'a/2.png',
                contentHash: 'h2',
                importedAt: 200,
            );
            final m3 = await insertMeme(
                database,
                fileName: 'a/3.png',
                contentHash: 'h3',
                importedAt: 200,
            );
            await insertMeme(
                database,
                fileName: 'a/4.png',
                contentHash: 'h4',
                importedAt: 400,
            );
            await database.tagDao.attachToMemes(
                memeIds: [m1, m2],
                tagId: tagA,
            );
            await database.tagDao.attachToMemes(
                memeIds: [m1, m3],
                tagId: tagB,
            );

            final both = MemeFilter(tagIds: {tagA, tagB});
            final newest = await database.memeDao
                .watchFilteredPage(both)
                .first;
            // m1 交集优先；m2 / m3 平局按 imported_at 相同 → id DESC。
            expect(newest.map((meme) => meme.id), [m1, m3, m2]);

            final oldest = await database.memeDao
                .watchFilteredPage(
                    MemeFilter(tagIds: {tagA, tagB}, sort: MemeSort.oldest),
                )
                .first;
            // 平局随排序方向翻转：id ASC。
            expect(oldest.map((meme) => meme.id), [m1, m2, m3]);

            final onlyA = await database.memeDao
                .watchFilteredPage(MemeFilter(tagIds: {tagA}))
                .first;
            expect(onlyA.map((meme) => meme.id), [m1, m2]);

            expect(
                await database.memeDao.watchFilteredCount(both).first,
                3,
            );
        });

        test('计数与分页一致，无重复无遗漏', () async {
            final database = AppDatabase(NativeDatabase.memory());
            addTearDown(database.close);
            final tag = await database.tagDao.createTag(name: '批量');
            final ids = <int>[];
            for (var i = 0; i < 10; i++) {
                ids.add(
                    await insertMeme(
                        database,
                        fileName: 'b/$i.png',
                        contentHash: 'bh$i',
                        importedAt: i,
                    ),
                );
            }
            await database.tagDao.attachToMemes(memeIds: ids, tagId: tag);

            final filter = MemeFilter(tagIds: {tag});
            expect(await database.memeDao.watchFilteredCount(filter).first, 10);

            final loaded = <int>[];
            for (final offset in [0, 4, 8]) {
                final page = await database.memeDao
                    .watchFilteredPage(filter, limit: 4, offset: offset)
                    .first;
                loaded.addAll(page.map((meme) => meme.id));
            }
            expect(loaded, hasLength(10));
            expect(loaded.toSet(), ids.toSet());
            // newest（imported_at DESC, id DESC）稳定顺序。
            expect(loaded, ids.reversed.toList());
        });

        test('随机排序种子稳定，同种子翻页不重复不遗漏', () async {
            final database = AppDatabase(NativeDatabase.memory());
            addTearDown(database.close);
            final ids = <int>[];
            for (var i = 0; i < 10; i++) {
                ids.add(
                    await insertMeme(
                        database,
                        fileName: 'c/$i.png',
                        contentHash: 'ch$i',
                        importedAt: i,
                    ),
                );
            }

            Future<List<int>> pagedIds(int seed) async {
                final collected = <int>[];
                for (final offset in [0, 4, 8]) {
                    final page = await database.memeDao
                        .watchFilteredPage(
                            MemeFilter(
                                sort: MemeSort.random,
                                randomSeed: seed,
                            ),
                            limit: 4,
                            offset: offset,
                        )
                        .first;
                    collected.addAll(page.map((meme) => meme.id));
                }
                return collected;
            }

            final first = await pagedIds(42);
            expect(first.toSet(), ids.toSet());
            expect(first, hasLength(10));
            expect(await pagedIds(42), first);
            expect((await pagedIds(43)).toSet(), ids.toSet());
        });
    });

    group('搜索与基准筛选交集', () {
        test('按标签名子串搜索并与标签筛选取交集', () async {
            final database = AppDatabase(NativeDatabase.memory());
            addTearDown(database.close);
            final cat = await database.tagDao.createTag(name: '猫');
            final xylo = await database.tagDao.createTag(name: 'xylo');
            final s1 = await insertMeme(
                database,
                fileName: 's/1.png',
                contentHash: 's1',
            );
            final s2 = await insertMeme(
                database,
                fileName: 's/2.png',
                contentHash: 's2',
            );
            await database.tagDao.attachToMemes(memeIds: [s1], tagId: cat);
            await database.tagDao.attachToMemes(
                memeIds: [s1, s2],
                tagId: xylo,
            );

            final byName = await database.memeDao
                .watchFilteredPage(const MemeFilter(query: ' 猫 '))
                .first;
            expect(byName.map((meme) => meme.id), [s1]);

            // 搜索与已选标签取交集：xylo 命中 s1 / s2，但「猫」限定只剩 s1。
            final intersect = await database.memeDao
                .watchFilteredPage(
                    MemeFilter(tagIds: {xylo}, query: '猫'),
                )
                .first;
            expect(intersect.map((meme) => meme.id), [s1]);

            expect(
                await database.memeDao
                    .watchFilteredCount(const MemeFilter(query: 'zzz'))
                    .first,
                0,
            );
        });

        test('LIKE 通配符按字面转义', () async {
            final database = AppDatabase(NativeDatabase.memory());
            addTearDown(database.close);
            final percent = await database.tagDao.createTag(name: '100%纯');
            final slash = await database.tagDao.createTag(name: r'a\b');
            final p1 = await insertMeme(
                database,
                fileName: 'p/1.png',
                contentHash: 'p1',
            );
            final p2 = await insertMeme(
                database,
                fileName: 'p/2.png',
                contentHash: 'p2',
            );
            await database.tagDao.attachToMemes(memeIds: [p1], tagId: percent);
            await database.tagDao.attachToMemes(memeIds: [p2], tagId: slash);

            Future<List<int>> search(String query) async {
                final rows = await database.memeDao
                    .watchFilteredPage(MemeFilter(query: query))
                    .first;
                return rows.map((meme) => meme.id).toList(growable: false);
            }

            expect(await search('0%纯'), [p1]);
            expect(await search('100%'), [p1]);
            // `_` 被转义：不会把「%」当作单字符通配。
            expect(await search('0_纯'), isEmpty);
            // `%` 被转义：只匹配含字面 % 的标签名。
            expect(await search('%'), [p1]);
            expect(await search(r'a\b'), [p2]);
            // 未转义时 '%' 会通配匹配所有标签；转义后只命中字面标签。
            expect(await search(r'a\\'), isEmpty);
        });

        test('未打标签与搜索叠加时交集为空', () async {
            final database = AppDatabase(NativeDatabase.memory());
            addTearDown(database.close);
            final tag = await database.tagDao.createTag(name: '有标签');
            final tagged = await insertMeme(
                database,
                fileName: 'u/1.png',
                contentHash: 'u1',
            );
            await insertMeme(
                database,
                fileName: 'u/2.png',
                contentHash: 'u2',
            );
            await database.tagDao.attachToMemes(memeIds: [tagged], tagId: tag);

            final untagged = await database.memeDao
                .watchFilteredPage(const MemeFilter(onlyUntagged: true))
                .first;
            expect(untagged.map((meme) => meme.id), hasLength(1));
            expect(untagged.single.id, isNot(tagged));

            final combined = await database.memeDao
                .watchFilteredPage(
                    const MemeFilter(onlyUntagged: true, query: '有标签'),
                )
                .first;
            expect(combined, isEmpty);
        });
    });

    group('收藏与按 id 查询', () {
        test('仅收藏筛选、保留首次收藏时间、取消置空', () async {
            final database = AppDatabase(NativeDatabase.memory());
            addTearDown(database.close);
            final f1 = await insertMeme(
                database,
                fileName: 'f/1.png',
                contentHash: 'f1',
            );
            final f2 = await insertMeme(
                database,
                fileName: 'f/2.png',
                contentHash: 'f2',
            );

            await database.memeDao.favoriteByIds([f1, f2], 1000);
            await database.memeDao.favoriteByIds([f1, f2], 2000);
            final rows = await database.memeDao.findByIds([f1, f2]);
            expect(rows.map((meme) => meme.favoritedAt), everyElement(1000));

            final favorites = await database.memeDao
                .watchFilteredPage(
                    const MemeFilter(onlyFavorites: true),
                )
                .first;
            expect(favorites.map((meme) => meme.id).toSet(), {f1, f2});

            await database.memeDao.unfavoriteByIds([f1]);
            expect(
                (await database.memeDao.findByIds([f1])).single.favoritedAt,
                isNull,
            );
            // 取消后再收藏写入新时间（A-M3-08）。
            await database.memeDao.favoriteByIds([f1], 3000);
            expect(
                (await database.memeDao.findByIds([f1])).single.favoritedAt,
                3000,
            );
            expect(
                (await database.memeDao.findByIds([f2])).single.favoritedAt,
                1000,
            );
        });

        test('findByIds 与 pickRandom', () async {
            final database = AppDatabase(NativeDatabase.memory());
            addTearDown(database.close);
            final tag = await database.tagDao.createTag(name: '池');
            final inPool = <int>[];
            for (var i = 0; i < 6; i++) {
                inPool.add(
                    await insertMeme(
                        database,
                        fileName: 'r/$i.png',
                        contentHash: 'rh$i',
                    ),
                );
            }
            final outside = await insertMeme(
                database,
                fileName: 'r/out.png',
                contentHash: 'rout',
            );
            await database.tagDao.attachToMemes(memeIds: inPool, tagId: tag);

            expect(await database.memeDao.findByIds(const []), isEmpty);
            final found = await database.memeDao.findByIds([
                inPool.first,
                outside,
            ]);
            expect(found.map((meme) => meme.id).toSet(), {
                inPool.first,
                outside,
            });

            final filter = MemeFilter(tagIds: {tag});
            for (var i = 0; i < 5; i++) {
                final picked = await database.memeDao.pickRandom(filter);
                expect(picked, isNotNull);
                expect(inPool, contains(picked!.id));
            }
            expect(
                await database.memeDao.pickRandom(
                    const MemeFilter(query: '不存在'),
                ),
                isNull,
            );
        });
    });

    group('标签管理查询', () {
        test('重命名、改色、按名查找', () async {
            final database = AppDatabase(NativeDatabase.memory());
            addTearDown(database.close);
            final id = await database.tagDao.createTag(name: '旧名');

            expect(await database.tagDao.findByName('旧名'), isNotNull);
            expect(await database.tagDao.findByName('新名'), isNull);

            await database.tagDao.renameTag(id, '新名');
            expect((await database.tagDao.findByName('新名'))?.id, id);
            expect(await database.tagDao.findByName('旧名'), isNull);

            await database.tagDao.setTagColor(id, 0xFFFF7A45);
            expect((await database.tagDao.findByName('新名'))?.color, 0xFFFF7A45);
            await database.tagDao.setTagColor(id, null);
            expect((await database.tagDao.findByName('新名'))?.color, isNull);
        });

        test('合并标签单事务搬运关联并删除源标签', () async {
            final database = AppDatabase(NativeDatabase.memory());
            addTearDown(database.close);
            final source = await database.tagDao.createTag(name: '源');
            final target = await database.tagDao.createTag(name: '目标');
            final m1 = await insertMeme(
                database,
                fileName: 'm/1.png',
                contentHash: 'm1',
            );
            final m2 = await insertMeme(
                database,
                fileName: 'm/2.png',
                contentHash: 'm2',
            );
            final m3 = await insertMeme(
                database,
                fileName: 'm/3.png',
                contentHash: 'm3',
            );
            await database.tagDao.attachToMemes(
                memeIds: [m1, m2],
                tagId: source,
            );
            await database.tagDao.attachToMemes(
                memeIds: [m2, m3],
                tagId: target,
            );

            final moved = await database.tagDao.mergeTags(source, target);
            expect(moved, 2);
            expect(await database.tagDao.findByName('源'), isNull);
            final counts = await database.tagDao.tagCountsForMemes([m1, m2, m3]);
            expect(counts, {target: 3});
        });

        test('空标签清理与全量 id', () async {
            final database = AppDatabase(NativeDatabase.memory());
            addTearDown(database.close);
            final kept = await database.tagDao.createTag(name: '保留');
            final empty = await database.tagDao.createTag(name: '空');
            final meme = await insertMeme(
                database,
                fileName: 'e/1.png',
                contentHash: 'e1',
            );
            await database.tagDao.attachToMemes(memeIds: [meme], tagId: kept);

            expect((await database.tagDao.allTagIds()).toSet(), {kept, empty});
            await database.tagDao.purgeEmptyTags();
            expect((await database.tagDao.allTagIds()).toSet(), {kept});

            await database.tagDao.detachFromMemes(
                memeIds: [meme],
                tagId: kept,
            );
            await database.tagDao.purgeEmptyTags();
            expect(await database.tagDao.allTagIds(), isEmpty);
        });
    });
}
