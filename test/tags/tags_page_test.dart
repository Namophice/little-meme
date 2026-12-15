import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/app/shell/grouped_sidebar.dart';
import 'package:little_meme/core/db/app_database.dart';
import 'package:little_meme/core/db/daos/tag_dao.dart';
import 'package:little_meme/core/db/database_providers.dart';
import 'package:little_meme/features/tags/presentation/tags_page.dart';
import 'package:prism_ui/prism_ui.dart';

import '../support/pump_prism_app.dart';

/// 标签管理页测试（T-M3-10 / §2.8）：新建入库、删除确认文案、重命名同名合并、
/// 显式合并预览与合并。侧栏同名标签 chip 并存，选择器一律作用域到 [TagsPage]。
Finder get _page => find.byType(TagsPage);

Finder _onPage(Finder matcher) =>
    find.descendant(of: _page, matching: matcher);

/// 行点击动作列表（改颜色 / 重命名 / 删除）的对话框。
Finder get _actionDialog => find.ancestor(
    of: find.text('改颜色'),
    matching: find.byType(AlertDialog),
);

/// 内存数据库：猫（关联 2 张）、狗（关联 1 张），供三态与合并面测试。
Future<
    ({
        AppDatabase database,
        List<TagWithCount> summaries,
        int catId,
        int dogId,
    })>
_seed() async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final m1 = await database.memeDao.insertMeme(
        MemesCompanion.insert(
            fileName: 'tags/1.png',
            contentHash: 'tags-1',
            format: 'png',
            width: 8,
            height: 8,
            byteSize: 1,
            importedAt: 0,
        ),
    );
    final m2 = await database.memeDao.insertMeme(
        MemesCompanion.insert(
            fileName: 'tags/2.png',
            contentHash: 'tags-2',
            format: 'png',
            width: 8,
            height: 8,
            byteSize: 1,
            importedAt: 1,
        ),
    );
    final catId = await database.tagDao.createTag(name: '猫');
    final dogId = await database.tagDao.createTag(name: '狗');
    await database.tagDao.attachToMemes(memeIds: [m1, m2], tagId: catId);
    await database.tagDao.attachToMemes(memeIds: [m2], tagId: dogId);
    final summaries = [
        TagWithCount(
            tag: Tag(id: catId, name: '猫', color: 0xFFFF7A45, createdAt: 0),
            count: 2,
        ),
        TagWithCount(
            tag: Tag(id: dogId, name: '狗', color: null, createdAt: 0),
            count: 1,
        ),
    ];
    return (
        database: database,
        summaries: summaries,
        catId: catId,
        dogId: dogId,
    );
}

Future<void> _openTagsPage(
    WidgetTester tester, {
    required AppDatabase database,
    List<TagWithCount> summaries = const [],
}) async {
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
    expect(_page, findsOneWidget);
}

/// 输入对话框（prism InputDialog）内的文本与「提交」按钮。
Finder _inputField() => find.descendant(
    of: find.byType(InputDialog),
    matching: find.byType(EditableText),
);

Finder _inputSubmit() => find.descendant(
    of: find.byType(InputDialog),
    matching: find.widgetWithText(TextButton, '提交'),
);

void main() {
    testWidgets('新建标签对话框写入数据库（A-M3-05）', (tester) async {
        final seed = await _seed();
        await _openTagsPage(
            tester,
            database: seed.database,
            summaries: seed.summaries,
        );

        await tester.tap(_onPage(find.text('新建标签')));
        await tester.pumpAndSettle();
        // 新建对话框是自定义 AlertDialog（名称输入 + 色板），非 InputDialog。
        final createDialog = find.ancestor(
            of: find.byType(EditableText),
            matching: find.byType(AlertDialog),
        );
        await tester.enterText(
            find.descendant(
                of: createDialog,
                matching: find.byType(EditableText),
            ),
            '新标签',
        );
        await tester.tap(
            find.descendant(
                of: createDialog,
                matching: find.widgetWithText(TextButton, '确定'),
            ),
        );
        await tester.pumpAndSettle();

        expect(await seed.database.tagDao.findByName('新标签'), isNotNull);
    });

    testWidgets('行动作删除带确认文案并删除标签（§2.8）', (tester) async {
        final seed = await _seed();
        await _openTagsPage(
            tester,
            database: seed.database,
            summaries: seed.summaries,
        );

        await tester.tap(_onPage(find.text('猫')));
        await tester.pumpAndSettle();
        await tester.tap(
            find.descendant(of: _actionDialog, matching: find.text('删除')),
        );
        await tester.pumpAndSettle();

        expect(find.text('删除标签「猫」？'), findsOneWidget);
        expect(find.text('仅移除标签，表情不会被删除。'), findsOneWidget);

        final confirmDialog = find.ancestor(
            of: find.text('仅移除标签，表情不会被删除。'),
            matching: find.byType(AlertDialog),
        );
        await tester.tap(
            find.descendant(
                of: confirmDialog,
                matching: find.widgetWithText(TextButton, '删除'),
            ),
        );
        await tester.pumpAndSettle();

        expect(await seed.database.tagDao.findByName('猫'), isNull);
    });

    testWidgets('重命名到已有名称走合并确认（D-M3-11）', (tester) async {
        final seed = await _seed();
        await _openTagsPage(
            tester,
            database: seed.database,
            summaries: seed.summaries,
        );

        await tester.tap(_onPage(find.text('猫')));
        await tester.pumpAndSettle();
        await tester.tap(
            find.descendant(of: _actionDialog, matching: find.text('重命名')),
        );
        await tester.pumpAndSettle();
        await tester.enterText(_inputField(), '狗');
        await tester.tap(_inputSubmit());
        await tester.pumpAndSettle();

        expect(find.text('将合并到「狗」，源标签会被删除'), findsOneWidget);

        final mergeDialog = find.ancestor(
            of: find.text('将合并到「狗」，源标签会被删除'),
            matching: find.byType(AlertDialog),
        );
        await tester.tap(
            find.descendant(
                of: mergeDialog,
                matching: find.widgetWithText(TextButton, '确定'),
            ),
        );
        await tester.pumpAndSettle();

        expect(await seed.database.tagDao.findByName('猫'), isNull);
        expect(await seed.database.tagDao.findByName('狗'), isNotNull);
    });

    testWidgets('显式合并预览合并面并确认（§2.8）', (tester) async {
        final seed = await _seed();
        await _openTagsPage(
            tester,
            database: seed.database,
            summaries: seed.summaries,
        );

        await tester.tap(_onPage(find.text('合并标签')));
        await tester.pumpAndSettle();
        // 源标签 → 选择器（页面行与侧栏 chip 同名，限定在对话框内选）。
        await tester.tap(find.text('源标签'));
        await tester.pumpAndSettle();
        await tester.tap(
            find.descendant(
                of: find.byType(AlertDialog),
                matching: find.text('猫'),
            ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('目标标签'));
        await tester.pumpAndSettle();
        await tester.tap(
            find.descendant(
                of: find.byType(AlertDialog),
                matching: find.text('狗'),
            ),
        );
        await tester.pumpAndSettle();

        expect(find.text('将把 2 张表情合并到「狗」，源标签会被删除'), findsOneWidget);

        final mergeDialog = find.ancestor(
            of: find.text('将把 2 张表情合并到「狗」，源标签会被删除'),
            matching: find.byType(AlertDialog),
        );
        await tester.tap(
            find.descendant(
                of: mergeDialog,
                matching: find.widgetWithText(TextButton, '合并标签'),
            ),
        );
        await tester.pumpAndSettle();

        expect(await seed.database.tagDao.findByName('猫'), isNull);
        expect(await seed.database.tagDao.findByName('狗'), isNotNull);
    });
}
