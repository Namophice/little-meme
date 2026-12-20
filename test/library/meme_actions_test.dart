import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/core/db/app_database.dart';
import 'package:little_meme/core/db/database_providers.dart';
import 'package:little_meme/core/storage/storage_providers.dart';
import 'package:little_meme/features/library/application/library_filter_controller.dart';
import 'package:little_meme/features/library/application/library_selection_controller.dart';
import 'package:little_meme/features/library/application/meme_actions.dart';
import 'package:little_meme/features/settings/application/settings_controller.dart';
import 'package:little_meme/platform/platform_services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/pump_prism_app.dart';

class _FakePlatformServices implements PlatformServices {
    final List<String> copied = <String>[];

    @override
    bool get supportsQuickPanel => false;

    @override
    bool get supportsSystemShare => false;

    @override
    Future<void> copyImage(String absolutePath) async {
        copied.add(absolutePath);
    }

    @override
    Future<void> shareImage(String absolutePath) async {}
}

/// 内存数据库 + 静态路径 + 假平台服务的容器（MemeActions 真实现）。
Future<(ProviderContainer, AppDatabase, _FakePlatformServices)>
_makeApp() async {
    SharedPreferences.setMockInitialValues({'settings.locale': 'zh'});
    final preferences = await SharedPreferences.getInstance();
    final database = AppDatabase(NativeDatabase.memory());
    final fake = _FakePlatformServices();
    final container = ProviderContainer(
        overrides: [
            sharedPreferencesProvider.overrideWithValue(preferences),
            appPathsProvider.overrideWithValue(testAppPaths()),
            appDatabaseProvider.overrideWithValue(database),
            platformServicesProvider.overrideWithValue(fake),
        ],
    );
    addTearDown(container.dispose);
    addTearDown(database.close);
    return (container, database, fake);
}

Future<int> _insertMeme(
    AppDatabase database,
    String name, {
    bool isAnimated = false,
}) {
    return database.memeDao.insertMeme(
        MemesCompanion.insert(
            fileName: 'unit/$name.png',
            thumbName: Value('unit/$name.png'),
            contentHash: 'hash-$name',
            format: 'png',
            width: 16,
            height: 16,
            byteSize: 1,
            importedAt: 0,
            isAnimated: Value(isAnimated),
        ),
    );
}

Future<File> _writeMemeFile(String name) async {
    final file = testAppPaths().memeFile('unit/$name.png');
    await file.parent.create(recursive: true);
    return file.writeAsBytes(const [1, 2, 3]);
}

void main() {
    TestWidgetsFlutterBinding.ensureInitialized();

    test('收藏写入 / 取消收藏；仅收藏视图取消后移出选中集（§2.6）', () async {
        final (container, database, _) = await _makeApp();
        final memeId = await _insertMeme(database, 'fav');
        final actions = container.read(memeActionsProvider);

        await actions.favorite([memeId]);
        final favorited = (await database.memeDao.findByIds([memeId])).single;
        expect(favorited.favoritedAt, isNotNull);
        final firstAt = favorited.favoritedAt;

        // 再次收藏保留首次时间（D-M3-04）。
        await actions.favorite([memeId]);
        expect(
            (await database.memeDao.findByIds([memeId])).single.favoritedAt,
            firstAt,
        );

        // 「仅收藏」视图取消收藏：移出选中集，选空退出多选。
        container.read(libraryFilterControllerProvider.notifier).selectFavorites();
        container
            .read(librarySelectionControllerProvider.notifier)
            .select(memeId);
        await actions.unfavorite([memeId]);
        expect(
            (await database.memeDao.findByIds([memeId])).single.favoritedAt,
            isNull,
        );
        expect(
            container.read(librarySelectionControllerProvider).isActive,
            isFalse,
        );
    });

    test('删除：事务删记录 + 清理空标签 + 尽力删文件 + 联动筛选（D-M3-12）', () async {
        final (container, database, _) = await _makeApp();
        final keepId = await _insertMeme(database, 'keep');
        final goneId = await _insertMeme(database, 'gone');
        final tagId = await database.tagDao.createTag(name: '将空');
        final keepTagId = await database.tagDao.createTag(name: '保留');
        await database.tagDao.attachToMemes(
            memeIds: [goneId],
            tagId: tagId,
        );
        await database.tagDao.attachToMemes(
            memeIds: [keepId, goneId],
            tagId: keepTagId,
        );

        final goneFile = await _writeMemeFile('gone');
        final goneThumb = testAppPaths().thumbFile('unit/gone.png');
        await goneThumb.parent.create(recursive: true);
        await goneThumb.writeAsBytes(const [9]);
        final keepFile = await _writeMemeFile('keep');
        expect(goneFile.existsSync(), isTrue);

        // 被删标签正被筛选选中：删除后应从筛选中移除（A-M3-07）。
        container.read(libraryFilterControllerProvider.notifier).toggleTag(tagId);
        container
            .read(librarySelectionControllerProvider.notifier)
            ..toggle(goneId)
            ..toggle(keepId);

        await container.read(memeActionsProvider).deleteMemes([goneId]);

        expect((await database.memeDao.findByIds([goneId])), isEmpty);
        expect((await database.memeDao.findByIds([keepId])), hasLength(1));
        expect(goneFile.existsSync(), isFalse, reason: '原图被删除');
        expect(goneThumb.existsSync(), isFalse, reason: '缩略图被删除');
        expect(keepFile.existsSync(), isTrue);
        final tagIds = (await database.tagDao.allTagIds()).toSet();
        expect(tagIds, {keepTagId}, reason: '空标签被清理');
        final filters = container.read(libraryFilterControllerProvider);
        expect(filters.selectedTagIds, isNot(contains(tagId)));
        expect(
            container.read(librarySelectionControllerProvider).selectedIds,
            {keepId},
            reason: '仅移除被删 id',
        );
    });

    test('批量标签：单事务先追加后移除并清理空标签（D-M3-13）', () async {
        final (container, database, _) = await _makeApp();
        final meme1 = await _insertMeme(database, 't1');
        final meme2 = await _insertMeme(database, 't2');
        final addId = await database.tagDao.createTag(name: '追加');
        final removeId = await database.tagDao.createTag(name: '移除');
        await database.tagDao.attachToMemes(
            memeIds: [meme1, meme2],
            tagId: removeId,
        );

        await container.read(memeActionsProvider).applyTagChanges(
            memeIds: [meme1],
            addTagIds: [addId],
            removeTagIds: [removeId],
        );

        final counts = await database.tagDao.tagCountsForMemes([meme1, meme2]);
        expect(counts[addId], 1);
        expect(counts[removeId], 1, reason: '只移除 meme1 的关联');
        expect(
            (await database.tagDao.allTagIds()).toSet(),
            {addId, removeId},
        );

        // 移除最后一笔关联后空标签被清理，并联动筛选悬空 id。
        container.read(libraryFilterControllerProvider.notifier).toggleTag(removeId);
        await container.read(memeActionsProvider).applyTagChanges(
            memeIds: [meme2],
            addTagIds: const [],
            removeTagIds: [removeId],
        );
        expect((await database.tagDao.allTagIds()).toSet(), {addId});
        expect(
            container
                .read(libraryFilterControllerProvider)
                .selectedTagIds
                .contains(removeId),
            isFalse,
        );
    });

    test('随机抽一张：当前筛选全量中取 1 张复制，无结果返回 false（D-M3-03）', () async {
        final (container, database, fake) = await _makeApp();
        final tagId = await database.tagDao.createTag(name: '池');
        final inPool = await _insertMeme(database, 'pool');
        await _insertMeme(database, 'outside');
        await database.tagDao.attachToMemes(memeIds: [inPool], tagId: tagId);
        await _writeMemeFile('pool');
        await _writeMemeFile('outside');

        container.read(libraryFilterControllerProvider.notifier).toggleTag(tagId);
        final actions = container.read(memeActionsProvider);
        for (var i = 0; i < 5; i++) {
            final copied = await actions.copyRandom();
            expect(copied, isTrue);
            expect(fake.copied.last, contains('pool.png'));
            expect(fake.copied.last, isNot(contains('outside.png')));
        }

        // 筛选无结果：不触发复制。
        container
            .read(libraryFilterControllerProvider.notifier)
            .setQuery('不存在');
        expect(await actions.copyRandom(), isFalse);
        expect(fake.copied, hasLength(5));
    });
}
