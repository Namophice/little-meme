import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/app/shell/app_dock.dart';
import 'package:little_meme/app/theme/app_tokens.dart';
import 'package:little_meme/core/db/app_database.dart' show Meme;
import 'package:little_meme/features/common/widgets/outlined_shape.dart';
import 'package:little_meme/features/library/presentation/library_page.dart';
import 'package:little_meme/features/library/presentation/meme_grid.dart';
import 'package:prism_ui/prism_ui.dart';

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

List<Meme> _memes(int count) =>
    List.generate(count, (index) => _meme(index + 1));

ColorScheme _schemeOf(WidgetTester tester) =>
    Theme.of(tester.element(find.byType(LibraryPage))).colorScheme;

void main() {
  group('桌面（≥1080）', () {
    testWidgets('标题移除但保留不可见语义标题（AC-L02）', (tester) async {
      await pumpPrismApp(
        tester,
        viewSize: const Size(1400, 900),
        memeCount: 2,
        gridMemes: _memes(2),
      );

      expect(
        find.descendant(
          of: find.byType(LibraryPage),
          matching: find.text('表情库'),
        ),
        findsNothing,
      );

      final handle = tester.ensureSemantics();
      expect(
        tester.getSemantics(find.byKey(const ValueKey('library_page_heading'))),
        matchesSemantics(label: '表情库', isHeader: true, namesRoute: true),
      );
      handle.dispose();
    });

    testWidgets('结果计数唯一、固定内容区右下且样式强化（AC-L01）', (tester) async {
      await pumpPrismApp(
        tester,
        viewSize: const Size(1400, 900),
        memeCount: 2,
        gridMemes: _memes(2),
      );

      expect(find.text('共 2 张'), findsOneWidget);
      final countFinder = find.byKey(const ValueKey('library_count_label'));
      expect(countFinder, findsOneWidget);

      final pageRect = tester.getRect(find.byType(LibraryPage));
      final countRect = tester.getRect(countFinder);
      // 贴内容区右下：右边距 16、下边距 16（D-L01）。
      expect(
        countRect.right,
        moreOrLessEquals(pageRect.right - 16, epsilon: 0.01),
      );
      expect(
        countRect.bottom,
        moreOrLessEquals(pageRect.bottom - 16, epsilon: 0.01),
      );

      final scheme = _schemeOf(tester);
      final text = tester.widget<Text>(countFinder);
      expect(text.style?.fontSize, 15);
      expect(text.style?.fontWeight, FontWeight.w500);
      expect(text.style?.color, AppTokens.countForeground(scheme));
    });

    testWidgets('网格滚动后计数位置不变且仍可见（AC-L01）', (tester) async {
      await pumpPrismApp(
        tester,
        viewSize: const Size(1400, 900),
        memeCount: 40,
        gridMemes: _memes(40),
      );

      final countFinder = find.byKey(const ValueKey('library_count_label'));
      final beforeRect = tester.getRect(countFinder);

      await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
      await tester.pumpAndSettle();

      expect(find.text('共 40 张'), findsOneWidget);
      expect(tester.getRect(countFinder), beforeRect);
    });

    testWidgets('网格底部内边距为计数预留空间（AC-L01）', (tester) async {
      await pumpPrismApp(
        tester,
        viewSize: const Size(1400, 900),
        memeCount: 2,
        gridMemes: _memes(2),
      );

      final sliverPadding = tester.widget<SliverPadding>(
        find.descendant(
          of: find.byType(MemeGrid),
          matching: find.byType(SliverPadding),
        ),
      );
      expect(sliverPadding.padding, MemeGrid.padding);
    });

    testWidgets('工具条整组控件与瓦片均有描边（AC-L03 / AC-L04）', (tester) async {
      await pumpPrismApp(
        tester,
        viewSize: const Size(1400, 900),
        memeCount: 2,
        gridMemes: _memes(2),
      );

      final scheme = _schemeOf(tester);
      final toolbarOutline = AppTokens.toolbarOutline(scheme);
      final tileOutline = AppTokens.tileOutline(scheme);

      final outlined = tester
          .widgetList<OutlinedShape>(find.byType(OutlinedShape))
          .toList();
      // 搜索框 + 2 个瓦片（仅收藏已移出桌面工具条，D-UX38）。
      expect(outlined, hasLength(3));

      final tiles = outlined
          .where((widget) => widget.shape is RoundedRectangleBorder)
          .toList();
      expect(tiles, hasLength(2), reason: '每个瓦片一个描边');
      for (final tile in tiles) {
        expect(
          (tile.shape as RoundedRectangleBorder).borderRadius,
          BorderRadius.circular(MemeGrid.tileRadius),
        );
        expect(tile.color, tileOutline);
        expect(tile.width, 1);
      }

      final toolbar = outlined
          .where((widget) => widget.shape is! RoundedRectangleBorder)
          .toList();
      expect(toolbar, hasLength(1), reason: '仅搜索框');
      for (final item in toolbar) {
        expect(item.color, toolbarOutline);
        expect(item.width, 1);
      }
      // 输入框控件圆角 12（superellipse）。
      expect(
        (toolbar.first.shape as RoundedSuperellipseBorder).borderRadius,
        AppShape.all(12).borderRadius,
      );
    });

    testWidgets('搜索独占首行，排序、随机一张依次位于第二行（AC-UX26）', (tester) async {
      await pumpPrismApp(
        tester,
        viewSize: const Size(1400, 900),
        memeCount: 2,
        gridMemes: _memes(2),
      );

      final searchRect = tester.getRect(
        find.byKey(const ValueKey('library_search_field')),
      );
      final sortRect = tester.getRect(
        find.byKey(const ValueKey('library_sort_button')),
      );
      final randomRect = tester.getRect(
        find.byKey(const ValueKey('library_random_button')),
      );
      final actionsScroll = find.byKey(
        const ValueKey('library_toolbar_actions_scroll'),
      );

      expect(searchRect.bottom, lessThanOrEqualTo(sortRect.top));
      expect(searchRect.left, sortRect.left);
      expect(searchRect.width, tester.getSize(actionsScroll).width);
      expect(sortRect.right, lessThanOrEqualTo(randomRect.left));
      expect(sortRect.center.dy, randomRect.center.dy);
      expect(
        tester.widget<SingleChildScrollView>(actionsScroll).scrollDirection,
        Axis.horizontal,
      );
      // 桌面工具条不再有「仅收藏」（D-UX38）。
      expect(find.text('仅收藏'), findsNothing);
    });

    testWidgets('排序按钮走描边令牌与控件圆角（AC-L03）', (tester) async {
      await pumpPrismApp(
        tester,
        viewSize: const Size(1400, 900),
        memeCount: 2,
        gridMemes: _memes(2),
      );

      final scheme = _schemeOf(tester);
      final button = tester.widget<OutlinedButton>(
        find.byKey(const ValueKey('library_sort_button')),
      );

      expect(
        button.style?.side?.resolve(const <WidgetState>{}),
        BorderSide(color: AppTokens.toolbarOutline(scheme), width: 1),
      );
      expect(
        (button.style?.shape as RoundedSuperellipseBorder).borderRadius,
        AppShape.all(12).borderRadius,
      );
    });

    testWidgets('瓦片点击热区与裁剪结构不因描边改变（AC-L04）', (tester) async {
      await pumpPrismApp(
        tester,
        viewSize: const Size(1400, 900),
        memeCount: 3,
        gridMemes: _memes(3),
      );

      // ClipRRect 数量仍等于瓦片数（meme_grid_test 的结构约定不被描边破坏）。
      expect(
        find.descendant(
          of: find.byType(MemeGrid),
          matching: find.byType(ClipRRect),
        ),
        findsNWidgets(3),
      );
      // 每瓦片两个手势探测器：瓦片点击 + 右下角收藏按钮（D-UX16 独立热区）。
      expect(
        find.descendant(
          of: find.byType(MemeGrid),
          matching: find.byType(GestureDetector),
        ),
        findsNWidgets(6),
      );
    });
  });

  group('移动（<840）', () {
    testWidgets('无标题、计数位于 dock 上方且工具条带描边（AC-L02 / AC-L05）', (tester) async {
      await pumpPrismApp(
        tester,
        viewSize: const Size(400, 800),
        memeCount: 2,
        gridMemes: _memes(2),
      );

      expect(
        find.descendant(
          of: find.byType(LibraryPage),
          matching: find.text('表情库'),
        ),
        findsNothing,
      );

      final countFinder = find.byKey(const ValueKey('library_count_label'));
      expect(countFinder, findsOneWidget);
      final countRect = tester.getRect(countFinder);
      final pageRect = tester.getRect(find.byType(LibraryPage));
      expect(
        countRect.right,
        moreOrLessEquals(pageRect.right - 16, epsilon: 0.01),
      );
      // 计数在 dock 上方：底部留 12（AppShell 已在页面外预留 dock 与安全区）。
      expect(
        countRect.bottom,
        moreOrLessEquals(pageRect.bottom - 12, epsilon: 0.01),
      );
      expect(
        countRect.bottom,
        lessThan(tester.getRect(find.byType(AppDock)).top),
      );

      // 搜索框 + 仅收藏 + 全部 / 未打标签 chips + 2 个瓦片。
      expect(find.byType(OutlinedShape), findsNWidgets(6));
    });

    testWidgets('移动筛选胶囊顺序为 全部 → 仅收藏 → 未打标签（AC-UX37）', (tester) async {
      await pumpPrismApp(
        tester,
        viewSize: const Size(400, 800),
        memeCount: 2,
        gridMemes: _memes(2),
      );

      final filterBar = find.byKey(const ValueKey('library_mobile_filter_bar'));
      expect(
        find.descendant(of: filterBar, matching: find.text('全部')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: filterBar, matching: find.text('仅收藏')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: filterBar, matching: find.text('未打标签')),
        findsOneWidget,
      );

      // 顺序：全部 → 仅收藏 → 未打标签（D-UX38）。
      final allRect = tester.getRect(
        find.descendant(of: filterBar, matching: find.text('全部')),
      );
      final favRect = tester.getRect(
        find.descendant(of: filterBar, matching: find.text('仅收藏')),
      );
      final untaggedRect = tester.getRect(
        find.descendant(of: filterBar, matching: find.text('未打标签')),
      );
      expect(allRect.right, lessThanOrEqualTo(favRect.left));
      expect(favRect.right, lessThanOrEqualTo(untaggedRect.left));

      // 仅收藏胶囊与 onlyFavorites 同源：点击选中 / 再点取消。
      final favoritesChip = find.ancestor(
        of: find.text('仅收藏'),
        matching: find.byType(Chip),
      );
      expect(tester.widget<Chip>(favoritesChip).selected, isFalse);
      await tester.tap(favoritesChip);
      await tester.pumpAndSettle();
      expect(tester.widget<Chip>(favoritesChip).selected, isTrue);

      await tester.tap(favoritesChip);
      await tester.pumpAndSettle();
      expect(tester.widget<Chip>(favoritesChip).selected, isFalse);
    });

    testWidgets('状态栏高度不压工具条（AC-L02）', (tester) async {
      tester.view.padding = const FakeViewPadding(top: 24);
      addTearDown(tester.view.reset);
      await pumpPrismApp(
        tester,
        viewSize: const Size(400, 800),
        memeCount: 2,
        gridMemes: _memes(2),
      );

      final searchRect = tester.getRect(find.byType(SearchField));
      expect(searchRect.top, greaterThanOrEqualTo(24));
    });

    testWidgets('手机端工具条第二行排序与随机一张等分铺满（AC-UX46）', (tester) async {
      await pumpPrismApp(
        tester,
        viewSize: const Size(360, 800),
        memeCount: 2,
        gridMemes: _memes(2),
      );

      final searchRect = tester.getRect(
        find.byKey(const ValueKey('library_search_field')),
      );
      final sortRect = tester.getRect(
        find.byKey(const ValueKey('library_sort_button')),
      );
      final randomRect = tester.getRect(
        find.byKey(const ValueKey('library_random_button')),
      );

      // 同行同高。
      expect(sortRect.center.dy, randomRect.center.dy);
      // 左右等分：等宽。
      expect(sortRect.width, moreOrLessEquals(randomRect.width, epsilon: 0.01));
      // 整行铺满：左贴内容区左、右贴内容区右。
      expect(sortRect.left, moreOrLessEquals(searchRect.left, epsilon: 0.01));
      expect(
        randomRect.right,
        moreOrLessEquals(searchRect.right, epsilon: 0.01),
      );
      // 不再横向滚动。
      expect(
        find.byKey(const ValueKey('library_toolbar_actions_scroll')),
        findsNothing,
      );
    });

    testWidgets('Pad/宽屏工具条第二行保持自然宽度与横向滚动（AC-UX46）', (tester) async {
      await pumpPrismApp(
        tester,
        viewSize: const Size(768, 1024),
        memeCount: 2,
        gridMemes: _memes(2),
      );

      final scroll = find.byKey(
        const ValueKey('library_toolbar_actions_scroll'),
      );
      expect(scroll, findsOneWidget);
      expect(
        tester.widget<SingleChildScrollView>(scroll).scrollDirection,
        Axis.horizontal,
      );
    });
  });
}
