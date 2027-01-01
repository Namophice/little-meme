import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/app/shell/app_dock.dart';
import 'package:little_meme/app/theme/app_tokens.dart';
import 'package:little_meme/core/db/app_database.dart';
import 'package:little_meme/core/db/database_providers.dart';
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

      // F4 / FR-I49-06：定位与尺寸以胶囊容器为准，文字在其内。
      final capsuleFinder = find.byKey(const ValueKey('library_count_capsule'));
      expect(capsuleFinder, findsOneWidget);
      final pageRect = tester.getRect(find.byType(LibraryPage));
      final capsuleRect = tester.getRect(capsuleFinder);
      // 贴内容区右下：右边距 16、下边距 16（D-L01）。
      expect(
        capsuleRect.right,
        moreOrLessEquals(pageRect.right - 16, epsilon: 0.01),
      );
      expect(
        capsuleRect.bottom,
        moreOrLessEquals(pageRect.bottom - 16, epsilon: 0.01),
      );

      final scheme = _schemeOf(tester);
      final text = tester.widget<Text>(countFinder);
      expect(text.style?.fontSize, 15);
      expect(text.style?.fontWeight, FontWeight.w500);
      // 前景改为对胶囊底色达标（F4 / D-I49-07）。
      expect(text.style?.color, AppTokens.countPillForeground(scheme));

      // 胶囊形态 + 不透明底色（F4 / FR-I49-06 / D-I49-07）。
      final capsule = tester.widget<Container>(capsuleFinder);
      final decoration = capsule.decoration! as BoxDecoration;
      expect(decoration.color, AppTokens.countPillSurface(scheme));
      expect(decoration.color!.a, 1.0, reason: '底色必须不透明');
      expect(decoration.borderRadius, BorderRadius.circular(999));
      // 文字前景与胶囊底色对比达标（WCAG AA 正文）。
      expect(
        AppTokens.contrastRatio(
          text.style!.color!,
          decoration.color!,
        ),
        greaterThanOrEqualTo(AppTokens.countMinContrast),
      );
    });

    testWidgets('网格滚动后计数位置不变且仍可见（AC-L01）', (tester) async {
      await pumpPrismApp(
        tester,
        viewSize: const Size(1400, 900),
        memeCount: 40,
        gridMemes: _memes(40),
      );

      final capsuleFinder = find.byKey(const ValueKey('library_count_capsule'));
      final beforeRect = tester.getRect(capsuleFinder);

      await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
      await tester.pumpAndSettle();

      expect(find.text('共 40 张'), findsOneWidget);
      expect(tester.getRect(capsuleFinder), beforeRect);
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

      // F4 / FR-I49-06：改为胶囊后高度增加，底部预留必须容纳「胶囊高度 + 右下偏移」，
      // 否则胶囊会压住最后一行瓦片。
      final capsuleRect = tester.getRect(
        find.byKey(const ValueKey('library_count_capsule')),
      );
      final pageRect = tester.getRect(find.byType(LibraryPage));
      final bottomInset = pageRect.bottom - capsuleRect.bottom;
      expect(
        MemeGrid.padding.bottom,
        greaterThanOrEqualTo(capsuleRect.height + bottomInset),
        reason: '网格底部留白需容纳胶囊高度与右下偏移',
      );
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
      // 搜索框 + 2 个筛选胶囊（全部 / 仅收藏）+ 2 个瓦片（D-TS-03）。
      expect(outlined, hasLength(5));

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
      expect(toolbar, hasLength(3), reason: '搜索框 + 全部 / 仅收藏两个筛选胶囊');
      // 搜索框与未选中胶囊走描边令牌，选中态胶囊描边与主色填充同色（D-L04 / D-TS-03）。
      expect(toolbar[0].color, toolbarOutline, reason: '搜索框描边');
      expect(toolbar[1].color, scheme.primary, reason: '选中态「全部」胶囊描边');
      expect(toolbar[2].color, toolbarOutline, reason: '未选中「仅收藏」胶囊描边');
      for (final item in toolbar) {
        expect(item.width, 1);
      }
      // 输入框控件圆角 12（superellipse）。
      expect(
        (toolbar[0].shape as RoundedSuperellipseBorder).borderRadius,
        AppShape.all(12).borderRadius,
      );
    });

    testWidgets('搜索独占首行，排序、随机一张位于第二行，下方独立筛选行含全部 / 仅收藏（AC-TS-04 / AC-TS-08）', (tester) async {
      await pumpPrismApp(
        tester,
        viewSize: const Size(1400, 900),
        memeCount: 2,
        gridMemes: _memes(2),
      );

      final searchField = tester.widget<SearchField>(
        find.byKey(const ValueKey('library_search_field')),
      );
      expect(searchField.hintText, '在线搜索');
      expect(searchField.onChanged, isNotNull);
      expect(searchField.onSubmitted, isNotNull);

      final searchRect = tester.getRect(
        find.byKey(const ValueKey('library_search_field')),
      );
      final sortRect = tester.getRect(
        find.byKey(const ValueKey('library_sort_button')),
      );
      final randomRect = tester.getRect(
        find.byKey(const ValueKey('library_random_button')),
      );
      final filterRow = find.byKey(const ValueKey('library_filter_row'));
      expect(filterRow, findsOneWidget);
      final filterRowRect = tester.getRect(filterRow);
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

      // 独立筛选行位于工具条下方，仅含「全部」「仅收藏」，工具条内无「仅收藏」（D-TS-03 / AC-TS-04）。
      expect(filterRowRect.top, greaterThanOrEqualTo(randomRect.bottom));
      expect(
        find.descendant(of: filterRow, matching: find.text('全部')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: filterRow, matching: find.text('仅收藏')),
        findsOneWidget,
      );
      expect(find.text('未打标签'), findsNothing);
      expect(find.text('仅收藏'), findsOneWidget, reason: '全页仅筛选行一处「仅收藏」');

      // 点击「仅收藏」选中，再点回到「全部」。
      final favChip = find.ancestor(
        of: find.descendant(of: filterRow, matching: find.text('仅收藏')),
        matching: find.byType(Chip),
      );
      final allChip = find.ancestor(
        of: find.descendant(of: filterRow, matching: find.text('全部')),
        matching: find.byType(Chip),
      );
      expect(tester.widget<Chip>(allChip).selected, isTrue);
      expect(tester.widget<Chip>(favChip).selected, isFalse);

      await tester.tap(favChip);
      await tester.pumpAndSettle();
      expect(tester.widget<Chip>(favChip).selected, isTrue);
      expect(tester.widget<Chip>(allChip).selected, isFalse);
      expect(find.text('筛选出 2 张'), findsOneWidget);

      await tester.tap(allChip);
      await tester.pumpAndSettle();
      expect(tester.widget<Chip>(allChip).selected, isTrue);
      expect(tester.widget<Chip>(favChip).selected, isFalse);
      expect(find.text('共 2 张'), findsOneWidget);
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
      // F4 / FR-I49-06：定位以胶囊容器为准（文字在其内，含内边距）。
      final countRect = tester.getRect(
        find.byKey(const ValueKey('library_count_capsule')),
      );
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

      // 搜索框 + 全部 / 仅收藏 chips + 2 个瓦片（AC-TS-02）。
      expect(find.byType(OutlinedShape), findsNWidgets(5));
    });

    testWidgets('移动筛选胶囊仅含 全部 → 仅收藏，无未打标签且互斥切换（AC-TS-02 / AC-TS-08）', (
      tester,
    ) async {
      await pumpPrismApp(
        tester,
        viewSize: const Size(400, 800),
        memeCount: 2,
        gridMemes: _memes(2),
      );

      final searchField = tester.widget<SearchField>(
        find.byKey(const ValueKey('library_search_field')),
      );
      expect(searchField.hintText, '在线搜索');

      final filterBar = find.byKey(const ValueKey('library_filter_row'));
      expect(
        find.descendant(of: filterBar, matching: find.text('全部')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: filterBar, matching: find.text('仅收藏')),
        findsOneWidget,
      );
      expect(find.text('未打标签'), findsNothing);

      // 顺序：全部 → 仅收藏（D-TS-03）。
      final allRect = tester.getRect(
        find.descendant(of: filterBar, matching: find.text('全部')),
      );
      final favRect = tester.getRect(
        find.descendant(of: filterBar, matching: find.text('仅收藏')),
      );
      expect(allRect.right, lessThanOrEqualTo(favRect.left));

      // 仅收藏胶囊与 onlyFavorites 同源：点击选中 / 再点取消，与「全部」互斥。
      final allChip = find.ancestor(
        of: find.descendant(of: filterBar, matching: find.text('全部')),
        matching: find.byType(Chip),
      );
      final favoritesChip = find.ancestor(
        of: find.descendant(of: filterBar, matching: find.text('仅收藏')),
        matching: find.byType(Chip),
      );
      expect(tester.widget<Chip>(allChip).selected, isTrue);
      expect(tester.widget<Chip>(favoritesChip).selected, isFalse);

      await tester.tap(favoritesChip);
      await tester.pumpAndSettle();
      expect(tester.widget<Chip>(favoritesChip).selected, isTrue);
      expect(tester.widget<Chip>(allChip).selected, isFalse);

      await tester.tap(favoritesChip);
      await tester.pumpAndSettle();
      expect(tester.widget<Chip>(favoritesChip).selected, isFalse);
      expect(tester.widget<Chip>(allChip).selected, isTrue);
    });

    testWidgets('桌面重启恢复「仅收藏」筛选态，列表与计数按仅收藏结果展示（AC-TS-05）', (
      tester,
    ) async {
      final dbWithFav = AppDatabase(NativeDatabase.memory());
      addTearDown(dbWithFav.close);
      final favId = await dbWithFav.memeDao.insertMeme(
        MemesCompanion.insert(
          fileName: 'ab/cd/fav1.png',
          contentHash: 'hash-fav1',
          format: 'png',
          width: 16,
          height: 16,
          byteSize: 10,
          importedAt: 1,
          favoritedAt: const Value(1000),
        ),
      );
      expect(favId, 1);
      await dbWithFav.memeDao.insertMeme(
        MemesCompanion.insert(
          fileName: 'ab/cd/plain2.png',
          contentHash: 'hash-plain2',
          format: 'png',
          width: 16,
          height: 16,
          byteSize: 10,
          importedAt: 2,
        ),
      );

      final prefs = await pumpPrismApp(
        tester,
        viewSize: const Size(1400, 900),
        initialValues: {
          'settings.locale': 'zh',
          'onboarding.completed': true,
          'settings.library_filter': 'favorites',
        },
        useRealGrid: true,
        extraOverrides: [appDatabaseProvider.overrideWithValue(dbWithFav)],
      );
      expect(prefs.getString('settings.library_filter'), 'favorites');
      final favChip = find.ancestor(
        of: find.text('仅收藏'),
        matching: find.byType(Chip),
      );
      expect(tester.widget<Chip>(favChip).selected, isTrue);
      expect(find.text('筛选出 1 张'), findsOneWidget);
      expect(find.byType(ClipRRect), findsOneWidget);

      // 卸载树取消 drift 订阅。
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 1));
    });

    testWidgets('移动重启恢复「仅收藏」且无收藏时展示空态与「清除筛选」，点击后回退「全部」（AC-TS-06）', (
      tester,
    ) async {
      final emptyDb = AppDatabase(NativeDatabase.memory());
      addTearDown(emptyDb.close);
      final mobilePrefs = await pumpPrismApp(
        tester,
        viewSize: const Size(400, 800),
        initialValues: {
          'settings.locale': 'zh',
          'onboarding.completed': true,
          'settings.library_filter': 'favorites',
        },
        useRealGrid: true,
        extraOverrides: [appDatabaseProvider.overrideWithValue(emptyDb)],
      );
      final mobileFavChip = find.ancestor(
        of: find.text('仅收藏'),
        matching: find.byType(Chip),
      );
      expect(tester.widget<Chip>(mobileFavChip).selected, isTrue);
      expect(find.text('没有符合条件的结果'), findsOneWidget);
      expect(find.text('清除筛选'), findsOneWidget);

      // 点击「清除筛选」回退「全部」并写回偏好。
      await tester.tap(find.text('清除筛选'));
      await tester.pumpAndSettle();
      expect(find.text('还没有表情'), findsOneWidget);
      expect(tester.widget<Chip>(mobileFavChip).selected, isFalse);
      expect(mobilePrefs.getString('settings.library_filter'), 'all');

      // 卸载树取消 drift 订阅。
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 1));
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
