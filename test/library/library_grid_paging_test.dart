import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/core/db/app_database.dart';
import 'package:little_meme/core/db/database_providers.dart';
import 'package:little_meme/features/library/application/library_filter_controller.dart';
import 'package:little_meme/features/library/application/library_grid.dart';
import 'package:little_meme/features/library/presentation/library_page.dart';
import 'package:little_meme/features/library/presentation/meme_grid.dart';

import '../support/pump_prism_app.dart';

/// 网格分页测试（D-M3-08 / §2.2）：滚动近底追加下一页、筛选变化回第一页并
/// 回顶部、分页加载失败走重试 footer 并可恢复。
Future<AppDatabase> _seedMemes(int count) async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    for (var i = 0; i < count; i++) {
        await database.memeDao.insertMeme(
            MemesCompanion.insert(
                fileName: 'grid/$i.png',
                contentHash: 'grid-$i',
                format: 'png',
                width: 8,
                height: 8,
                byteSize: 1,
                importedAt: i,
            ),
        );
    }
    return database;
}

double _scrollPixels(WidgetTester tester) {
    final scrollable = tester.state<ScrollableState>(
        find.descendant(
            of: find.byType(MemeGrid),
            matching: find.byType(Scrollable),
        ),
    );
    return scrollable.position.pixels;
}

void main() {
    testWidgets('滚动近底追加下一页，排序变化回第一页（D-M3-08）', (tester) async {
        final database = await _seedMemes(130);
        await pumpPrismApp(
            tester,
            viewSize: const Size(1400, 900),
            memeCount: 130,
            useRealGrid: true,
            extraOverrides: [appDatabaseProvider.overrideWithValue(database)],
        );
        final container = ProviderScope.containerOf(
            tester.element(find.byType(LibraryPage)),
        );
        await tester.pumpAndSettle();

        expect(
            container.read(libraryGridLimitProvider),
            LibraryGridLimitController.pageSize,
        );
        var data = container.read(libraryGridProvider).value;
        expect(data, isNotNull);
        expect(data!.memes, hasLength(120));
        expect(data.hasMore, isTrue);

        // 滚动近底（距底 ≤ 320 px）触发 loadMore，limit 递增后重查全量。
        await tester.drag(find.byType(MemeGrid), const Offset(0, -5000));
        await tester.pumpAndSettle();
        expect(
            container.read(libraryGridLimitProvider),
            2 * LibraryGridLimitController.pageSize,
        );
        data = container.read(libraryGridProvider).value;
        expect(data!.memes, hasLength(130));
        expect(data.hasMore, isFalse);
        expect(_scrollPixels(tester), greaterThan(0));

        // 排序变化：回第一页并回到网格顶部。
        await tester.tap(find.byKey(const ValueKey('library_sort_button')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('最早导入'));
        await tester.pumpAndSettle();

        expect(
            container.read(libraryGridLimitProvider),
            LibraryGridLimitController.pageSize,
        );
        expect(_scrollPixels(tester), 0);

        // 卸载应用树取消 drift watch 订阅，再泵一次冲掉 markAsClosed 的零时长
        // Timer，否则收尾挂起（flutter_test “Timer is still pending”）。
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(milliseconds: 1));
    });

    testWidgets('分页加载失败显示重试并可恢复（§2.2）', (tester) async {
        final database = await _seedMemes(5);
        var calls = 0;
        await pumpPrismApp(
            tester,
            viewSize: const Size(1400, 900),
            memeCount: 5,
            useRealGrid: true,
            extraOverrides: [
                appDatabaseProvider.overrideWithValue(database),
                // 首次订阅先给数据再报错（保留列表 + 重试 footer），重试后成功。
                libraryGridProvider.overrideWith((ref) {
                    calls += 1;
                    final filter = ref.watch(
                        libraryFilterControllerProvider.select(
                            (state) => state.toMemeFilter(),
                        ),
                    );
                    final data = LibraryGridData(
                        memes: const [],
                        hasMore: false,
                        filter: filter,
                    );
                    if (calls == 1) {
                        return Stream<LibraryGridData>.fromFutures([
                            Future<LibraryGridData>.value(data),
                            Future<LibraryGridData>.error(StateError('x')),
                        ]);
                    }
                    return Stream<LibraryGridData>.value(data);
                }),
            ],
        );
        await tester.pumpAndSettle();

        // 数据保留（非全屏错误），失败走底部重试行。
        expect(find.byType(MemeGrid), findsOneWidget);
        expect(find.text('重试'), findsOneWidget);

        await tester.tap(find.text('重试'));
        await tester.pumpAndSettle();

        expect(calls, 2);
        expect(find.text('重试'), findsNothing);

        // 同上：卸载树 + 泵一次，避免 drift watch 收尾挂起。
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(milliseconds: 1));
    });
}
