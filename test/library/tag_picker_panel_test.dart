import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/core/db/app_database.dart';
import 'package:little_meme/core/db/daos/tag_dao.dart';
import 'package:little_meme/core/db/database_providers.dart';
import 'package:little_meme/features/common/widgets/tag_picker_panel.dart';
import 'package:little_meme/features/library/application/meme_actions.dart';
import 'package:little_meme/features/library/presentation/library_page.dart';
import 'package:prism_ui/prism_ui.dart';

import '../support/pump_prism_app.dart';

class _RecordingMemeActions implements MemeActions {
    final List<({List<int> memeIds, List<int> add, List<int> remove})> calls = [];

    @override
    Future<void> favorite(Iterable<int> ids) async {}

    @override
    Future<void> unfavorite(Iterable<int> ids) async {}

    @override
    Future<void> deleteMemes(Iterable<int> ids) async {}

    @override
    Future<void> applyTagChanges({
        required Iterable<int> memeIds,
        required Iterable<int> addTagIds,
        required Iterable<int> removeTagIds,
    }) async {
        calls.add((
            memeIds: memeIds.toList(),
            add: addTagIds.toList(),
            remove: removeTagIds.toList(),
        ));
    }

    @override
    Future<bool> copyRandom() async => true;
}

Finder get _panel => find.byKey(const ValueKey('tag_picker_panel'));

Finder _inPanel(Finder matcher) =>
    find.descendant(of: _panel, matching: matcher);

/// 内存数据库：m1 命中 猫+通用，m2 命中 通用（三态：未包含 / 部分 / 已含）。
Future<
    (
        AppDatabase,
        List<TagWithCount>,
        ({int none, int partial, int included}),
    )>
_seedTags() async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final m1 = await database.memeDao.insertMeme(
        MemesCompanion.insert(
            fileName: 'panel/1.png',
            contentHash: 'panel-1',
            format: 'png',
            width: 16,
            height: 16,
            byteSize: 1,
            importedAt: 0,
        ),
    );
    final m2 = await database.memeDao.insertMeme(
        MemesCompanion.insert(
            fileName: 'panel/2.png',
            contentHash: 'panel-2',
            format: 'png',
            width: 16,
            height: 16,
            byteSize: 1,
            importedAt: 1,
        ),
    );
    final noneId = await database.tagDao.createTag(name: '沙雕');
    final partialId = await database.tagDao.createTag(name: '猫');
    final includedId = await database.tagDao.createTag(name: '通用');
    await database.tagDao.attachToMemes(memeIds: [m1], tagId: partialId);
    await database.tagDao.attachToMemes(
        memeIds: [m1, m2],
        tagId: includedId,
    );
    final summaries = [
        TagWithCount(
            tag: Tag(id: noneId, name: '沙雕', color: null, createdAt: 0),
            count: 0,
        ),
        TagWithCount(
            tag: Tag(id: partialId, name: '猫', color: 0xFFFF7A45, createdAt: 0),
            count: 1,
        ),
        TagWithCount(
            tag: Tag(id: includedId, name: '通用', color: null, createdAt: 0),
            count: 2,
        ),
    ];
    return (
        database,
        summaries,
        (none: noneId, partial: partialId, included: includedId),
    );
}

Future<void> _openPanel(WidgetTester tester) async {
    unawaited(
        showTagPickerPanel(tester.element(find.byType(LibraryPage)), [1, 2]),
    );
    await tester.pumpAndSettle();
    expect(_panel, findsOneWidget);
}

/// 面板底部「确定」（FilledButton）与对话框动作按钮（TextButton）分开定位。
Finder _panelConfirm() =>
    _inPanel(find.widgetWithText(FilledButton, '确定'));

Finder _dialogConfirm() => find.descendant(
    of: find.ancestor(
        of: find.text('创建标签「新标签」？'),
        matching: find.byType(AlertDialog),
    ),
    matching: find.widgetWithText(TextButton, '确定'),
);

void main() {
    testWidgets('三态展示与追加标记提交（D-M3-13）', (tester) async {
        final (database, summaries, ids) = await _seedTags();
        final fake = _RecordingMemeActions();
        await pumpPrismApp(
            tester,
            viewSize: const Size(1400, 900),
            memeCount: 2,
            tagSummaries: summaries,
            extraOverrides: [
                appDatabaseProvider.overrideWithValue(database),
                memeActionsProvider.overrideWithValue(fake),
            ],
        );
        await _openPanel(tester);

        expect(find.text('为 2 张表情添加标签'), findsOneWidget);
        expect(_inPanel(find.text('沙雕')), findsOneWidget);
        expect(_inPanel(find.text('猫')), findsOneWidget);

        // 胶囊结构断言（interaction-refine §2.3）：按 key 定位三个胶囊。
        for (final id in [ids.none, ids.partial, ids.included]) {
            expect(find.byKey(ValueKey('tag_pill_$id')), findsOneWidget);
        }

        // 追加模式：点「未包含」标记待追加，确定后单事务提交。
        await tester.tap(_inPanel(find.text('沙雕')));
        await tester.pump();
        await tester.tap(_panelConfirm());
        await tester.pumpAndSettle();

        expect(fake.calls, hasLength(1));
        expect(fake.calls.single.memeIds, [1, 2]);
        expect(fake.calls.single.add, [ids.none]);
        expect(fake.calls.single.remove, isEmpty);
    });

    testWidgets('追加模式下「已含」不可操作（§2.4）', (tester) async {
        final (database, summaries, _) = await _seedTags();
        final fake = _RecordingMemeActions();
        await pumpPrismApp(
            tester,
            viewSize: const Size(1400, 900),
            memeCount: 2,
            tagSummaries: summaries,
            extraOverrides: [
                appDatabaseProvider.overrideWithValue(database),
                memeActionsProvider.overrideWithValue(fake),
            ],
        );
        await _openPanel(tester);

        await tester.tap(_inPanel(find.text('通用')));
        await tester.pump();
        await tester.tap(_panelConfirm());
        await tester.pumpAndSettle();

        expect(fake.calls, isEmpty, reason: '无标记提交只关闭面板');
    });

    testWidgets('移除模式标记待移除并提交（§2.4）', (tester) async {
        final (database, summaries, ids) = await _seedTags();
        final fake = _RecordingMemeActions();
        await pumpPrismApp(
            tester,
            viewSize: const Size(1400, 900),
            memeCount: 2,
            tagSummaries: summaries,
            extraOverrides: [
                appDatabaseProvider.overrideWithValue(database),
                memeActionsProvider.overrideWithValue(fake),
            ],
        );
        await _openPanel(tester);

        await tester.tap(_inPanel(find.byType(Switch)));
        await tester.pump();
        await tester.tap(_inPanel(find.text('通用')));
        await tester.pump();
        await tester.tap(_inPanel(find.text('猫')));
        await tester.pump();
        // 移除模式下「未包含」不可操作。
        await tester.tap(_inPanel(find.text('沙雕')));
        await tester.pump();
        await tester.tap(_panelConfirm());
        await tester.pumpAndSettle();

        expect(fake.calls, hasLength(1));
        expect(fake.calls.single.add, isEmpty);
        expect(fake.calls.single.remove.toSet(), {ids.included, ids.partial});
    });

    testWidgets('回车新建带二次确认，创建后标记待追加（A-M3-05）', (tester) async {
        final (database, summaries, _) = await _seedTags();
        final fake = _RecordingMemeActions();
        await pumpPrismApp(
            tester,
            viewSize: const Size(1400, 900),
            memeCount: 2,
            tagSummaries: summaries,
            extraOverrides: [
                appDatabaseProvider.overrideWithValue(database),
                memeActionsProvider.overrideWithValue(fake),
            ],
        );
        await _openPanel(tester);

        await tester.enterText(
            _inPanel(find.byType(SearchField)),
            '  新标签  ',
        );
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();

        expect(find.text('创建标签「新标签」？'), findsOneWidget);
        await tester.tap(_dialogConfirm());
        await tester.pumpAndSettle();

        final created = await database.tagDao.findByName('新标签');
        expect(created, isNotNull);

        await tester.tap(_panelConfirm());
        await tester.pumpAndSettle();
        expect(fake.calls, hasLength(1));
        expect(fake.calls.single.add, [created!.id]);
    });

    testWidgets('取消丢弃全部标记（§2.4）', (tester) async {
        final (database, summaries, _) = await _seedTags();
        final fake = _RecordingMemeActions();
        await pumpPrismApp(
            tester,
            viewSize: const Size(1400, 900),
            memeCount: 2,
            tagSummaries: summaries,
            extraOverrides: [
                appDatabaseProvider.overrideWithValue(database),
                memeActionsProvider.overrideWithValue(fake),
            ],
        );
        await _openPanel(tester);

        await tester.tap(_inPanel(find.text('沙雕')));
        await tester.pump();
        await tester.tap(_inPanel(find.widgetWithText(TextButton, '取消')));
        await tester.pumpAndSettle();

        expect(fake.calls, isEmpty);
        expect(_panel, findsNothing);
    });
}
