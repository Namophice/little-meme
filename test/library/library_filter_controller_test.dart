import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/core/db/sort.dart';
import 'package:little_meme/features/library/application/library_filter_controller.dart';
import 'package:little_meme/features/settings/application/settings_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<(ProviderContainer, SharedPreferences)> _makeContainer({
    Map<String, Object> initialValues = const {'settings.locale': 'zh'},
}) async {
    SharedPreferences.setMockInitialValues(initialValues);
    final preferences = await SharedPreferences.getInstance();
    final container = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(preferences)],
    );
    addTearDown(container.dispose);
    return (container, preferences);
}

void main() {
    TestWidgetsFlutterBinding.ensureInitialized();

    test('筛选 / 排序变化重抽随机种子，重复设置排序也重抽（A-M3-10）', () async {
        final (container, _) = await _makeContainer();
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

        controller.selectFavorites();
        final afterFilter = container.read(libraryFilterControllerProvider);
        expect(afterFilter.randomSeed, isNot(afterReselect.randomSeed));
        expect(afterFilter.toMemeFilter().onlyFavorites, isTrue);
        expect(afterFilter.toMemeFilter().tagIds, isEmpty);
        expect(afterFilter.toMemeFilter().onlyUntagged, isFalse);
        expect(afterFilter.toMemeFilter().query, isEmpty);
    });

    test('全部 / 仅收藏互斥切换，支持清除筛选与值相等比较（D-TS-04）', () async {
        final (container, preferences) = await _makeContainer();
        final controller =
            container.read(libraryFilterControllerProvider.notifier);

        expect(
            container.read(libraryFilterControllerProvider).isAllSelected,
            isTrue,
        );
        expect(
            container.read(libraryFilterControllerProvider).hasActiveFilters,
            isFalse,
        );

        controller.selectFavorites();
        final favorites = container.read(libraryFilterControllerProvider);
        expect(favorites.onlyFavorites, isTrue);
        expect(favorites.isAllSelected, isFalse);
        expect(favorites.hasActiveFilters, isTrue);
        expect(favorites.toMemeFilter().onlyFavorites, isTrue);
        expect(preferences.getString('settings.library_filter'), 'favorites');

        controller.clearFilters();
        final cleared = container.read(libraryFilterControllerProvider);
        expect(cleared.onlyFavorites, isFalse);
        expect(cleared.isAllSelected, isTrue);
        expect(cleared.hasActiveFilters, isFalse);
        expect(preferences.getString('settings.library_filter'), 'all');

        final a = const LibraryFilterState(onlyFavorites: true, sort: MemeSort.oldest, randomSeed: 5);
        final b = const LibraryFilterState(onlyFavorites: true, sort: MemeSort.oldest, randomSeed: 5);
        expect(a, b);
        expect(a.hashCode, b.hashCode);
    });

    test('启动恢复上次筛选偏好，缺键或非法值回退「全部」（AC-TS-05）', () async {
        final (favContainer, _) = await _makeContainer(
            initialValues: {
                'settings.locale': 'zh',
                'settings.library_filter': 'favorites',
            },
        );
        final restored = favContainer.read(libraryFilterControllerProvider);
        expect(restored.onlyFavorites, isTrue);
        expect(restored.isAllSelected, isFalse);
        expect(restored.hasActiveFilters, isTrue);

        // 非法值回退「全部」。
        final (invalidContainer, _) = await _makeContainer(
            initialValues: {
                'settings.locale': 'zh',
                'settings.library_filter': 'unknown',
            },
        );
        expect(
            invalidContainer.read(libraryFilterControllerProvider).onlyFavorites,
            isFalse,
        );
    });

    test('默认排序变更联动生效且保持当前筛选选中态（D-TS-04）', () async {
        final (container, _) = await _makeContainer();
        final controller =
            container.read(libraryFilterControllerProvider.notifier);

        controller.selectFavorites();
        expect(container.read(libraryFilterControllerProvider).onlyFavorites, isTrue);

        container
            .read(settingsControllerProvider.notifier)
            .setDefaultSort(MemeSort.oldest);

        final updated = container.read(libraryFilterControllerProvider);
        expect(updated.onlyFavorites, isTrue, reason: '默认排序变化后仍保留「仅收藏」');
        expect(updated.sort, MemeSort.oldest);

        controller.selectAll();
        expect(container.read(libraryFilterControllerProvider).onlyFavorites, isFalse);
    });
}
