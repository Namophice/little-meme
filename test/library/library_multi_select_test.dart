import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/core/db/app_database.dart';
import 'package:little_meme/core/db/database_providers.dart';
import 'package:little_meme/features/library/presentation/library_page.dart';
import 'package:little_meme/features/library/presentation/multi_select_bar.dart';
import 'package:little_meme/platform/platform_services.dart';
import 'package:prism_ui/prism_ui.dart';

import '../support/pump_prism_app.dart';

class _RecordingPlatformServices implements PlatformServices {
  _RecordingPlatformServices({this.supportsSystemShare = false});

  final List<String> copied = <String>[];

    @override
  final bool supportsSystemShare;

    @override
    Future<void> copyImage(String absolutePath) async {
        copied.add(absolutePath);
    }

    @override
    Future<void> shareImage(String absolutePath) async {}
}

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

Finder _tile(int id) => find.byKey(ValueKey('meme_tile_$id'));

/// 库页筛选行的胶囊按钮（避免与操作条按钮文案歧义）。
Finder _filterChip(String label) => find.descendant(
    of: find.byKey(const ValueKey('library_filter_row')),
    matching: find.text(label),
);

Future<void> _pump(
    WidgetTester tester, {
    int memeCount = 3,
    List<Override> extraOverrides = const [],
  Size viewSize = const Size(1400, 900),
}) {
    return pumpPrismApp(
        tester,
    viewSize: viewSize,
        memeCount: memeCount,
        gridMemes: List.generate(memeCount, (index) => _meme(index + 1)),
        extraOverrides: extraOverrides,
    );
}

void main() {
    testWidgets('长按进入多选，多选内单击切换选中且不复制（D-M3-01）', (tester) async {
        final fake = _RecordingPlatformServices();
        await _pump(
            tester,
      extraOverrides: [platformServicesProvider.overrideWithValue(fake)],
        );

        await tester.longPress(_tile(1));
        await tester.pumpAndSettle();
        expect(find.text('已选 1 张'), findsOneWidget);
        expect(fake.copied, isEmpty);

        await tester.tap(_tile(2));
        await tester.pumpAndSettle();
        expect(find.text('已选 2 张'), findsOneWidget);
        expect(fake.copied, isEmpty, reason: '多选内单击不触发复制');

        await tester.tap(_tile(2));
        await tester.pumpAndSettle();
        expect(find.text('已选 1 张'), findsOneWidget);

        // 选空自动退出多选。
        await tester.tap(_tile(1));
        await tester.pumpAndSettle();
        expect(find.byType(MultiSelectBar), findsOneWidget);
        expect(find.textContaining('已选'), findsNothing);
    });

    testWidgets('Ctrl 单击切换、Shift 范围选（§2.3）', (tester) async {
        final fake = _RecordingPlatformServices();
        await _pump(
            tester,
      extraOverrides: [platformServicesProvider.overrideWithValue(fake)],
        );

        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.tap(_tile(2));
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pumpAndSettle();
        expect(find.text('已选 1 张'), findsOneWidget);

        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.tap(_tile(3));
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await tester.pumpAndSettle();
        expect(find.text('已选 2 张'), findsOneWidget);
        expect(fake.copied, isEmpty);
    });

    testWidgets('操作条文案与复制仅限 1 张（A-M3-02）', (tester) async {
        await _pump(tester);
        await tester.longPress(_tile(1));
        await tester.pumpAndSettle();

        expect(find.text('已选 1 张'), findsOneWidget);
        for (final label in ['收藏', '取消收藏', '复制', '删除', '取消']) {
            expect(find.widgetWithText(TextButton, label), findsOneWidget);
        }
        expect(find.widgetWithText(TextButton, '标签'), findsNothing);
        final singleCopy = tester.widget<TextButton>(
            find.widgetWithText(TextButton, '复制'),
        );
        expect(singleCopy.onPressed, isNotNull);

        await tester.tap(_tile(2));
        await tester.pumpAndSettle();
        final multiCopy = tester.widget<TextButton>(
            find.widgetWithText(TextButton, '复制'),
        );
        expect(multiCopy.onPressed, isNull, reason: '多于 1 张时复制禁用');
    });

  testWidgets('操作条悬浮居中胶囊且含全选（AC-UX38/39）', (tester) async {
    await _pump(tester);
    await tester.longPress(_tile(1));
    await tester.pumpAndSettle();

    final surfaceRect = tester.getRect(
      find.byKey(const ValueKey('multi_select_bar_surface')),
    );
    final pageRect = tester.getRect(find.byType(LibraryPage));
    // 悬浮居中胶囊：不铺满内容区（左右留间距）。
    expect(surfaceRect.left, greaterThan(pageRect.left));
    expect(surfaceRect.right, lessThan(pageRect.right));
    // 不再横向滚动。
    expect(
      find.byKey(const ValueKey('multi_select_actions_scroll')),
      findsNothing,
    );

    // 动作按钮齐全（含全选，无「标签」），保留「已选 N 张」计数。
    const labels = ['收藏', '取消收藏', '复制', '删除', '全选', '取消'];
    for (final label in labels) {
      expect(find.byKey(ValueKey('multi_select_action_$label')), findsOneWidget);
    }
    expect(find.byKey(const ValueKey('multi_select_action_标签')), findsNothing);
    expect(find.text('已选 1 张'), findsOneWidget);
  });

  testWidgets('360 dp 动作按钮自动换行且删除可达（AC-UX39）', (tester) async {
    final fake = _RecordingPlatformServices(supportsSystemShare: true);
    await _pump(
      tester,
      viewSize: const Size(360, 800),
      extraOverrides: [platformServicesProvider.overrideWithValue(fake)],
    );
    await tester.longPress(_tile(1));
    await tester.pumpAndSettle();

    // 不再横向滚动，改为 Wrap 自动换行。
    expect(
      find.byKey(const ValueKey('multi_select_actions_scroll')),
      findsNothing,
    );
    const labels = ['收藏', '取消收藏', '分享', '复制', '删除', '全选', '取消'];
    for (final label in labels) {
      final action = find.byKey(ValueKey('multi_select_action_$label'));
      expect(action, findsOneWidget);
      expect(tester.getSize(action).width, greaterThanOrEqualTo(44));
    }
    expect(find.byKey(const ValueKey('multi_select_action_标签')), findsNothing);

    final delete = find.byKey(const ValueKey('multi_select_action_删除'));
    await tester.tap(delete);
    await tester.pumpAndSettle();
    expect(find.text('删除 1 张表情？'), findsOneWidget);
  });

  testWidgets('全选当前已加载项，全部已选时禁用（AC-UX38）', (tester) async {
    await _pump(tester);
    await tester.longPress(_tile(1));
    await tester.pumpAndSettle();
    expect(find.text('已选 1 张'), findsOneWidget);

    final selectAll = find.byKey(const ValueKey('multi_select_action_全选'));
    expect(selectAll, findsOneWidget);

    await tester.tap(selectAll);
    await tester.pumpAndSettle();
    expect(find.text('已选 3 张'), findsOneWidget);

    // 全部已选 → 全选禁用（再次点击无效，不重复触发）。
    await tester.tap(selectAll);
    await tester.pumpAndSettle();
    expect(find.text('已选 3 张'), findsOneWidget);
  });

    testWidgets('取消退出多选、筛选变化清空选中（A-M3-03）', (tester) async {
        await _pump(tester);
        await tester.longPress(_tile(1));
        await tester.pumpAndSettle();

        await tester.tap(find.widgetWithText(TextButton, '取消'));
        await tester.pumpAndSettle();
        expect(find.textContaining('已选'), findsNothing);

        await tester.longPress(_tile(1));
        await tester.pumpAndSettle();
        expect(find.text('已选 1 张'), findsOneWidget);

        // 库页筛选行的「仅收藏」：切换筛选清空选中并退出多选。
        await tester.tap(_filterChip('仅收藏'));
        await tester.pumpAndSettle();
        expect(find.textContaining('已选'), findsNothing);
    });

    testWidgets('多选激活时隐藏右下角计数（F-2）', (tester) async {
        await _pump(tester, memeCount: 1);
    expect(find.byKey(const ValueKey('library_count_label')), findsOneWidget);

        await tester.longPress(_tile(1));
        await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('library_count_label')), findsNothing);

        await tester.tap(find.widgetWithText(TextButton, '取消'));
        await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('library_count_label')), findsOneWidget);
    });

    testWidgets('仅收藏视图取消收藏后移出选中并退出多选（§2.6）', (tester) async {
        final database = AppDatabase(NativeDatabase.memory());
        addTearDown(database.close);
        await _pump(
            tester,
            memeCount: 1,
      extraOverrides: [appDatabaseProvider.overrideWithValue(database)],
        );

        await tester.tap(_filterChip('仅收藏'));
        await tester.pumpAndSettle();
        await tester.longPress(_tile(1));
        await tester.pumpAndSettle();
        expect(find.text('已选 1 张'), findsOneWidget);

        await tester.tap(find.widgetWithText(TextButton, '取消收藏'));
        await tester.pumpAndSettle();
        expect(find.textContaining('已选'), findsNothing);
    });
}
