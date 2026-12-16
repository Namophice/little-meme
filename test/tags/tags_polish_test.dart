import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/app/shell/grouped_sidebar.dart';
import 'package:little_meme/app/theme/app_theme.dart';
import 'package:little_meme/app/theme/app_tokens.dart';
import 'package:little_meme/app/theme/theme_preset.dart';
import 'package:little_meme/core/db/app_database.dart';
import 'package:little_meme/core/db/daos/tag_dao.dart';
import 'package:little_meme/core/db/database_providers.dart';
import 'package:little_meme/features/tags/domain/tag_colors.dart';
import 'package:little_meme/features/tags/presentation/tag_chip.dart';
import 'package:little_meme/features/tags/presentation/tag_dialogs.dart';
import 'package:little_meme/features/tags/presentation/tags_page.dart';
import 'package:prism_ui/prism_ui.dart';

import '../support/pump_prism_app.dart';

/// 标签管理页视觉优化验收（tags-polish.md T-TP04 / AC-TP01–AC-TP04）：
/// 去标题不重叠、chip 流式排布、单击操作菜单、移动端图标按钮与对比度口径。
Finder get _page => find.byType(TagsPage);

Finder _onPage(Finder matcher) =>
    find.descendant(of: _page, matching: matcher);

Finder _chip(int id) => find.byKey(ValueKey('tag_chip_$id'));

TagWithCount _summary(int id, String name, int? color, int count) =>
    TagWithCount(
        tag: Tag(id: id, name: name, color: color, createdAt: 0),
        count: count,
    );

/// 桌面进入标签管理页（分组侧栏入口）。
Future<void> _openDesktop(
    WidgetTester tester,
    List<TagWithCount> summaries,
) async {
    await pumpPrismApp(
        tester,
        viewSize: const Size(1400, 900),
        tagSummaries: summaries,
    );
    await tester.tap(
        find.descendant(
            of: find.byType(GroupedSidebar),
            matching: find.text('标签管理'),
        ),
    );
    await tester.pumpAndSettle();
    expect(_page, findsOneWidget);
}

/// 移动端进入标签管理页（底部 dock 入口）。
Future<void> _openMobile(
    WidgetTester tester,
    List<TagWithCount> summaries,
) async {
    await pumpPrismApp(
        tester,
        viewSize: const Size(400, 800),
        tagSummaries: summaries,
    );
    await tester.tap(find.text('标签管理'));
    await tester.pumpAndSettle();
    expect(_page, findsOneWidget);
}

void main() {
    testWidgets('无可见页面标题且保留不可见语义标题（桌面 / 移动，AC-TP01）', (
        tester,
    ) async {
        final summaries = [_summary(1, '猫', 0xFFFF7A45, 2)];
        final semantics = tester.ensureSemantics();

        await _openDesktop(tester, summaries);
        expect(_onPage(find.text('标签管理')), findsNothing);
        expect(
            tester.getSemantics(find.byKey(const ValueKey('tags_page_heading'))),
            matchesSemantics(
                label: '标签管理',
                isHeader: true,
                namesRoute: true,
            ),
        );

        await _openMobile(tester, summaries);
        expect(_onPage(find.text('标签管理')), findsNothing);
        expect(
            tester.getSemantics(find.byKey(const ValueKey('tags_page_heading'))),
            matchesSemantics(
                label: '标签管理',
                isHeader: true,
                namesRoute: true,
            ),
        );
        semantics.dispose();
    });

    testWidgets('工具条固定，chip 流滚动不重叠（AC-TP01）', (tester) async {
        final summaries = [
            for (var i = 0; i < 60; i++)
                _summary(
                    i + 1,
                    '标签名称很长用于换行测试 $i',
                    i.isEven ? 0xFF4C9EEB : null,
                    60 - i,
                ),
        ];
        await pumpPrismApp(
            tester,
            viewSize: const Size(1400, 500),
            tagSummaries: summaries,
        );
        await tester.tap(
            find.descendant(
                of: find.byType(GroupedSidebar),
                matching: find.text('标签管理'),
            ),
        );
        await tester.pumpAndSettle();

        final toolbar = find.byKey(const ValueKey('tags_toolbar'));
        final scroll = _onPage(find.byType(SingleChildScrollView)).first;
        final toolbarRect = tester.getRect(toolbar);
        final viewportRect = tester.getRect(scroll);
        // 结构性保证（D-TP01）：内容视口顶边恒在工具条底边之下。
        expect(viewportRect.top, greaterThanOrEqualTo(toolbarRect.bottom));
        for (var id = 1; id <= 10; id++) {
            expect(
                tester.getRect(_chip(id)).top,
                greaterThanOrEqualTo(toolbarRect.bottom),
                reason: 'chip 流应从工具条下方起排：tag_chip_$id',
            );
        }

        await tester.drag(scroll, const Offset(0, -300));
        await tester.pumpAndSettle();
        // 滚动后工具条与视口位置不变，重叠无从发生。
        expect(tester.getRect(toolbar), toolbarRect);
        expect(tester.getRect(scroll), viewportRect);
    });

    testWidgets('chip 流式排布：徽标、0 关联、长名省略与语义（AC-TP02）', (
        tester,
    ) async {
        final summaries = [
            _summary(1, '猫', 0xFFFF7A45, 128),
            _summary(2, '狗', null, 1),
            _summary(3, '空标签', null, 0),
            _summary(4, '这是一个非常长的标签名称用于验证单行省略', 0xFF22C55E, 5),
        ];
        await _openDesktop(tester, summaries);

        expect(_onPage(find.byType(TagChip)), findsNWidgets(4));
        expect(_onPage(find.byType(Wrap)), findsOneWidget);
        expect(_onPage(find.text('128 张')), findsOneWidget);
        expect(_onPage(find.text('1 张')), findsOneWidget);
        // count = 0 的空标签照常展示（§2.2）。
        expect(_onPage(find.text('0 张')), findsOneWidget);

        final longNameFinder = _onPage(
            find.text('这是一个非常长的标签名称用于验证单行省略'),
        );
        final longName = tester.widget<Text>(longNameFinder);
        expect(longName.maxLines, 1);
        expect(longName.overflow, TextOverflow.ellipsis);
        expect(
            tester.getRect(longNameFinder).width,
            lessThanOrEqualTo(220),
            reason: '超长名称应被 220 px 上限截断，不独占整行',
        );

        // 可视高度桌面 32 px（§2.2）。
        for (final id in [1, 2, 3, 4]) {
            expect(tester.getRect(_chip(id)).height, 32);
        }

        // chip 按钮语义：「标签 猫，128 张」（§2.3）。用 bySemanticsLabel 定位
        // 真正的语义节点（chip 根部另有 tooltip / 手势注解节点）。
        final semantics = tester.ensureSemantics();
        final chipNode = find.bySemanticsLabel('标签 猫');
        expect(chipNode, findsOneWidget);
        expect(
            tester.getSemantics(chipNode),
            isSemantics(
                label: '标签 猫',
                value: '128 张',
                isButton: true,
                hasTapAction: true,
            ),
        );
        semantics.dispose();
    });

    testWidgets('单击 chip 弹出三项操作菜单，改颜色即存（AC-TP03）', (tester) async {
        final database = AppDatabase(NativeDatabase.memory());
        addTearDown(database.close);
        final tagId = await database.tagDao.createTag(name: '猫');
        final summaries = [
            TagWithCount(
                tag: Tag(id: tagId, name: '猫', color: 0xFFFF7A45, createdAt: 0),
                count: 0,
            ),
        ];
        await pumpPrismApp(
            tester,
            viewSize: const Size(1400, 900),
            tagSummaries: summaries,
            extraOverrides: [appDatabaseProvider.overrideWithValue(database)],
        );
        await tester.tap(
            find.descendant(
                of: find.byType(GroupedSidebar),
                matching: find.text('标签管理'),
            ),
        );
        await tester.pumpAndSettle();

        await tester.tap(_chip(tagId));
        await tester.pumpAndSettle();
        // 操作菜单三项：改颜色 / 重命名 / 删除（§2.3 / D-TP03）。
        expect(find.text('改颜色'), findsOneWidget);
        expect(find.text('重命名'), findsOneWidget);
        expect(find.text('删除'), findsOneWidget);

        await tester.tap(find.text('改颜色'));
        await tester.pumpAndSettle();
        // 改色对话框（§2.8）：点选色板即保存，无二次确认。
        expect(find.byType(TagColorPalette), findsOneWidget);
        final paletteOptions = find.descendant(
            of: find.byType(TagColorPalette),
            matching: find.byType(GestureDetector),
        );
        await tester.tap(paletteOptions.at(2)); // 樱粉。
        await tester.pumpAndSettle();

        final saved = await database.tagDao.findByName('猫');
        expect(saved?.color, TagColorOption.pink.argb);
    });

    testWidgets('移动端图标按钮 + tooltip + ≥ 44 触控热区（AC-TP04）', (
        tester,
    ) async {
        final summaries = [
            _summary(1, '猫', 0xFFFF7A45, 128),
            _summary(2, '狗', null, 0),
        ];
        await _openMobile(tester, summaries);

        expect(_onPage(find.text('标签管理')), findsNothing);
        expect(find.byKey(const ValueKey('tags_create_button')), findsOneWidget);
        expect(find.byKey(const ValueKey('tags_merge_button')), findsOneWidget);
        // 图标按钮带 tooltip 语义标签（A-TP05）。
        expect(
            find.byWidgetPredicate(
                (widget) => widget is Tooltip && widget.message == '新建标签',
            ),
            findsOneWidget,
        );
        expect(
            find.byWidgetPredicate(
                (widget) => widget is Tooltip && widget.message == '合并标签',
            ),
            findsOneWidget,
        );
        // 移动端 chip 触控热区 ≥ 44 px（36 可视 + 上下各 4 px，§2.2）。
        expect(tester.getRect(_chip(1)).height, greaterThanOrEqualTo(44));
        // 无溢出 / 无异常。
        expect(tester.takeException(), isNull);
    });

    test('chip 对比度口径：8 预设 × 明暗（tags-polish §2.5）', () {
        for (final preset in ThemePreset.values) {
            for (final dark in [false, true]) {
                final scheme = (dark
                        ? AppTheme.dark(preset: preset)
                        : AppTheme.light(preset: preset))
                    .colorScheme;
                final canvas = scheme.surfaceContainerLowest;
                final badgeFill = SurfaceLevel.inset.colorOf(scheme);
                final context = '${preset.id}/${dark ? 'dark' : 'light'}';

                for (final option in TagColorOption.values) {
                    final argb = option.argb;
                    for (final hovered in [false, true]) {
                        // 文字恒用主题前景，对 chip 填充底 ≥ 4.5:1（§2.5）。
                        final fill = TagChip.fillFor(
                            scheme,
                            argb,
                            hovered: hovered,
                        );
                        expect(
                            AppTokens.contrastRatio(scheme.onSurface, fill),
                            greaterThanOrEqualTo(AppTokens.countMinContrast),
                            reason:
                                'chip 文字对比度不足：$context/${option.name}/hover=$hovered',
                        );

                        // 描边对画布：常态装饰边界 ≥ 1.5:1，悬停 primary ≥ 3:1。
                        final outline = TagChip.outlineFor(
                            scheme,
                            argb,
                            hovered: hovered,
                        );
                        final visible = Color.alphaBlend(outline, canvas);
                        final minContrast = hovered
                            ? AppTokens.toolbarMinContrast
                            : AppTokens.tileMinContrast;
                        expect(
                            AppTokens.contrastRatio(visible, canvas),
                            greaterThanOrEqualTo(minContrast),
                            reason:
                                'chip 描边对比度不足：$context/${option.name}/hover=$hovered',
                        );
                    }
                }

                // 计数徽标：onSurfaceVariant 对徽标底 ≥ 4.5:1（§2.2）。
                expect(
                    AppTokens.contrastRatio(scheme.onSurfaceVariant, badgeFill),
                    greaterThanOrEqualTo(AppTokens.countMinContrast),
                    reason: '计数徽标文字对比度不足：$context',
                );
            }
        }
    });
}
