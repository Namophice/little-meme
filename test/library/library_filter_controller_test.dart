import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/core/db/sort.dart';
import 'package:little_meme/features/library/application/library_filter_controller.dart';
import 'package:little_meme/features/settings/application/settings_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<ProviderContainer> _makeContainer() async {
    SharedPreferences.setMockInitialValues({'settings.locale': 'zh'});
    final preferences = await SharedPreferences.getInstance();
    final container = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(preferences)],
    );
    addTearDown(container.dispose);
    return container;
}

void main() {
    TestWidgetsFlutterBinding.ensureInitialized();

    test('筛选 / 搜索 / 排序变化重抽随机种子，重复设置排序也重抽（A-M3-10）', () async {
        final container = await _makeContainer();
        final controller =
            container.read(libraryFilterControllerProvider.notifier);
        final initial = container.read(libraryFilterControllerProvider);

        controller.setSort(MemeSort.random);
        final afterSort = container.read(libraryFilterControllerProvider);
        expect(afterSort.sort, MemeSort.random);
        expect(afterSort.randomSeed, isNot(initial.randomSeed));

        // 重新选择随机排序时重抽种子（D-M3-08）。
        controller.setSort(MemeSort.random);
        final afterReselect = container.read(libraryFilterControllerProvider);
        expect(
            afterReselect.randomSeed,
            isNot(afterSort.randomSeed),
        );

        controller.setQuery('猫');
        final afterQuery = container.read(libraryFilterControllerProvider);
        expect(afterQuery.randomSeed, isNot(afterReselect.randomSeed));
        expect(afterQuery.toMemeFilter().trimmedQuery, '猫');
    });

    test('removeTag / replaceTag / retainTags 联动筛选选中集（A-M3-07）', () async {
        final container = await _makeContainer();
        final controller =
            container.read(libraryFilterControllerProvider.notifier);
        controller
            ..toggleTag(1)
            ..toggleTag(2);

        // removeTag：已选移除、未选无操作。
        controller.removeTag(1);
        expect(
            container.read(libraryFilterControllerProvider).selectedTagIds,
            {2},
        );
        final beforeNoop = container.read(libraryFilterControllerProvider);
        controller.removeTag(9);
        expect(
            identical(container.read(libraryFilterControllerProvider), beforeNoop),
            isTrue,
            reason: '未选中的标签不应改状态（避免重置分页）',
        );

        // replaceTag：源在选中集时替换为目标并去重。
        controller
            ..toggleTag(1)
            ..replaceTag(1, 2);
        expect(
            container.read(libraryFilterControllerProvider).selectedTagIds,
            {2},
        );

        // retainTags：丢弃悬空 id；无悬空时不改状态。
        controller.toggleTag(5);
        controller.retainTags({2, 3});
        expect(
            container.read(libraryFilterControllerProvider).selectedTagIds,
            {2},
        );
        final beforeRetain = container.read(libraryFilterControllerProvider);
        controller.retainTags({2, 3});
        expect(
            identical(
                container.read(libraryFilterControllerProvider),
                beforeRetain,
            ),
            isTrue,
        );
    });

    test('快捷入口互斥，值相等按无序集合比较', () async {
        final container = await _makeContainer();
        final controller =
            container.read(libraryFilterControllerProvider.notifier);
        controller
            ..toggleTag(3)
            ..selectFavorites();
        final favorites = container.read(libraryFilterControllerProvider);
        expect(favorites.onlyFavorites, isTrue);
        expect(favorites.selectedTagIds, isEmpty);

        controller.selectUntagged();
        final untagged = container.read(libraryFilterControllerProvider);
        expect(untagged.onlyUntagged, isTrue);
        expect(untagged.onlyFavorites, isFalse);

        controller.selectAll();
        expect(
            container.read(libraryFilterControllerProvider).isAllSelected,
            isTrue,
        );

        // 集合比较与顺序无关。
        final a = const LibraryFilterState().copyWith(
            selectedTagIds: {1, 2},
        );
        final b = const LibraryFilterState().copyWith(
            selectedTagIds: {2, 1},
        );
        expect(a, b);
        expect(a.hashCode, b.hashCode);
    });
}
