import 'package:flutter/gestures.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/app/widgets/app_glyphs.dart';
import 'package:little_meme/core/db/app_database.dart';
import 'package:little_meme/features/library/application/meme_actions.dart';
import 'package:little_meme/platform/platform_services.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../support/pump_prism_app.dart';

class _RecordingPlatformServices implements PlatformServices {
    final List<String> copied = <String>[];

    @override

    @override
    bool get supportsSystemShare => false;

    @override
    Future<void> copyImage(String absolutePath) async {
        copied.add(absolutePath);
    }

    @override
    Future<void> shareImage(String absolutePath) async {}
}

class _RecordingMemeActions implements MemeActions {
    final List<List<int>> favorited = [];
    final List<List<int>> unfavorited = [];
    final List<List<int>> deleted = [];

    @override
    Future<void> favorite(Iterable<int> ids) async {
        favorited.add(ids.toList());
    }

    @override
    Future<void> unfavorite(Iterable<int> ids) async {
        unfavorited.add(ids.toList());
    }

    @override
    Future<void> deleteMemes(Iterable<int> ids) async {
        deleted.add(ids.toList());
    }

    @override
    Future<void> applyTagChanges({
        required Iterable<int> memeIds,
        required Iterable<int> addTagIds,
        required Iterable<int> removeTagIds,
    }) async {}

    @override
    Future<bool> copyRandom() async => true;
}

Meme _meme(int id, {bool isAnimated = false, bool favorited = false}) => Meme(
    id: id,
    fileName: 'ab/cd/file$id.png',
    thumbName: 'ef/thumb$id.webp',
    contentHash: 'hash-$id',
    format: isAnimated ? 'gif' : 'png',
    isAnimated: isAnimated,
    width: 16,
    height: 16,
    byteSize: 10,
    importedAt: id,
    favoritedAt: favorited ? 1000 : null,
);

Finder _tile(int id) => find.byKey(ValueKey('meme_tile_$id'));

void main() {
    testWidgets('动图 GIF 胶囊与右下角收藏按钮（D-UX16）', (tester) async {
        await pumpPrismApp(
            tester,
            viewSize: const Size(1400, 900),
            memeCount: 2,
            gridMemes: [
                _meme(1, isAnimated: true, favorited: true),
                _meme(2),
            ],
        );

        expect(find.text('GIF'), findsOneWidget);
        // 右下角五角星收藏按钮：每张瓦片一个（已收藏实心、未收藏空心）。
        final starButtons = find.descendant(
            of: _tile(1),
            matching: find.byWidgetPredicate(
                (widget) => widget is GlyphIcon && widget.glyph == appStarGlyph,
            ),
        );
        expect(starButtons, findsOneWidget);
        // 右上角不再有独立 ★ 收藏角标（已由右下角按钮取代）。
        expect(find.text('已收藏'), findsNothing);
    });

    testWidgets('右下角收藏按钮切换收藏态且不触发复制（D-UX16）', (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.windows;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);
        final fakePlatform = _RecordingPlatformServices();
        final fakeActions = _RecordingMemeActions();
        await pumpPrismApp(
            tester,
            viewSize: const Size(1400, 900),
            memeCount: 1,
            gridMemes: [_meme(1)],
            extraOverrides: [
                platformServicesProvider.overrideWithValue(fakePlatform),
                memeActionsProvider.overrideWithValue(fakeActions),
            ],
        );

        final starButton = find.descendant(
            of: _tile(1),
            matching: find.byWidgetPredicate(
                (widget) => widget is GlyphIcon && widget.glyph == appStarGlyph,
            ),
        );
        expect(starButton, findsOneWidget);

        await tester.tap(starButton);
        await tester.pumpAndSettle();
        expect(fakeActions.favorited, [
            [1],
        ]);
        expect(fakePlatform.copied, isEmpty, reason: '收藏按钮点击不触发瓦片复制');
    });

    testWidgets('桌面右键菜单：复制 / 收藏 / 设标签 / 删除（§2.10）', (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.windows;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);
        final fakeActions = _RecordingMemeActions();
        await pumpPrismApp(
            tester,
            viewSize: const Size(1400, 900),
            memeCount: 1,
            gridMemes: [_meme(1)],
            extraOverrides: [
                memeActionsProvider.overrideWithValue(fakeActions),
            ],
        );

        await tester.tap(_tile(1), buttons: kSecondaryMouseButton);
        await tester.pumpAndSettle();

        for (final label in ['复制', '收藏', '设标签', '删除']) {
            expect(find.text(label), findsWidgets);
        }

        // 删除走二次确认（§2.5），确认后调用删除动作。
        await tester.tap(find.text('删除'));
        await tester.pumpAndSettle();
        expect(find.text('删除 1 张表情？'), findsOneWidget);
        expect(find.text('将同时删除本地文件，不可恢复。'), findsOneWidget);

        final confirm = find.descendant(
            of: find.ancestor(
                of: find.text('删除 1 张表情？'),
                matching: find.byType(AlertDialog),
            ),
            matching: find.widgetWithText(TextButton, '删除'),
        );
        await tester.tap(confirm);
        await tester.pumpAndSettle();
        expect(fakeActions.deleted, [
            [1],
        ]);
    });
}
