import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/core/db/app_database.dart';
import 'package:little_meme/features/library/application/library_filter_controller.dart';
import 'package:little_meme/platform/platform_services.dart';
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

/// 通过系统导航通道模拟返回键（PopScope 顺序验证用）。
Future<void> _simulateBack(WidgetTester tester) async {
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        'flutter/navigation',
        const JSONMethodCodec().encodeMethodCall(const MethodCall('popRoute')),
        (data) {},
    );
    await tester.pumpAndSettle();
}

Future<void> _pump(
    WidgetTester tester, {
    Size viewSize = const Size(1400, 900),
    List<Override> extraOverrides = const [],
}) {
    return pumpPrismApp(
        tester,
        viewSize: viewSize,
        memeCount: 3,
        gridMemes: List.generate(3, (index) => _meme(index + 1)),
        extraOverrides: extraOverrides,
    );
}

void main() {
    testWidgets('Ctrl+F 聚焦搜索框且占位为「在线搜索」（FR-M3-02 / AC-TS-08）', (tester) async {
        await _pump(tester);
        final search = tester.widget<SearchField>(
            find.byKey(const ValueKey('library_search_field')),
        );
        expect(search.hintText, '在线搜索');
        expect(search.onChanged, isNotNull);
        expect(search.onSubmitted, isNotNull);
        expect(search.focusNode?.hasFocus, isFalse);

        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.keyF);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.keyF);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pump();

        expect(search.focusNode?.hasFocus, isTrue);
    });

    testWidgets('搜索框输入任意内容不触发筛选、查询或计数变化（AC-TS-08 / AC-TS-09）', (tester) async {
        await _pump(tester);
        final container = ProviderScope.containerOf(
            tester.element(find.byKey(const ValueKey('library_search_field'))),
        );
        final beforeFilter = container.read(libraryFilterControllerProvider);
        expect(find.text('共 3 张'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('library_search_field')));
        await tester.pump();
        await tester.enterText(
            find.byKey(const ValueKey('library_search_field')),
            '猫',
        );
        // 等待超过旧防抖窗口，确认不会触发任何查询或筛选变更。
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pumpAndSettle();

        expect(container.read(libraryFilterControllerProvider), beforeFilter);
        expect(find.text('共 3 张'), findsOneWidget);
        expect(find.textContaining('筛选出'), findsNothing);
        expect(_tile(1), findsOneWidget);
        expect(_tile(2), findsOneWidget);
        expect(_tile(3), findsOneWidget);
    });

    testWidgets('Ctrl+A 全选已加载并进入多选（A-M3-01）', (tester) async {
        await _pump(tester);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.keyA);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.keyA);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pumpAndSettle();

        expect(find.text('已选 3 张'), findsOneWidget);
    });

    testWidgets('Ctrl+C 仅恰好选中 1 张时复制（A-M3-02）', (tester) async {
        final fake = _RecordingPlatformServices();
        await _pump(
            tester,
            extraOverrides: [
                platformServicesProvider.overrideWithValue(fake),
            ],
        );

        // 未多选：无动作。
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.keyC);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.keyC);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pumpAndSettle();
        expect(fake.copied, isEmpty);

        // 恰好 1 张：复制该张。
        await tester.longPress(_tile(1));
        await tester.pumpAndSettle();
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.keyC);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.keyC);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pumpAndSettle();
        expect(fake.copied, hasLength(1));
        expect(fake.copied.single, contains('file1.png'));

        // 多于 1 张：无动作。
        await tester.tap(_tile(2));
        await tester.pumpAndSettle();
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.keyC);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.keyC);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pumpAndSettle();
        expect(fake.copied, hasLength(1));
    });

    testWidgets('Delete 打开删除确认、Esc 退出多选（§2.11）', (tester) async {
        await _pump(tester);
        await tester.longPress(_tile(1));
        await tester.pumpAndSettle();

        await tester.sendKeyDownEvent(LogicalKeyboardKey.delete);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.delete);
        await tester.pumpAndSettle();
        expect(find.text('删除 1 张表情？'), findsOneWidget);

        // 对话框的 Esc 由浮层自身处理：先关掉对话框。
        await tester.tap(
            find.descendant(
                of: find.ancestor(
                    of: find.text('删除 1 张表情？'),
                    matching: find.byType(AlertDialog),
                ),
                matching: find.widgetWithText(TextButton, '取消'),
            ),
        );
        await tester.pumpAndSettle();

        await tester.sendKeyDownEvent(LogicalKeyboardKey.escape);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.textContaining('已选'), findsNothing);
    });

    testWidgets('输入框聚焦时 Ctrl+A 放行给文本编辑（§2.11）', (tester) async {
        await _pump(tester);
        await tester.tap(find.byKey(const ValueKey('library_search_field')));
        await tester.pump();
        await tester.enterText(
            find.byKey(const ValueKey('library_search_field')),
            '猫',
        );
        await tester.pump();

        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.keyA);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.keyA);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pumpAndSettle();

        expect(find.textContaining('已选'), findsNothing);
    });

    testWidgets('移动端返回键优先退出多选（§2.11）', (tester) async {
        await _pump(tester, viewSize: const Size(400, 800));
        await tester.longPress(_tile(1));
        await tester.pumpAndSettle();
        expect(find.text('已选 1 张'), findsOneWidget);

        await _simulateBack(tester);
        expect(find.textContaining('已选'), findsNothing);

        // 无多选时再返回：先回到「库」（已在库页则允许退出，此处仅验证不异常）。
        await _simulateBack(tester);
        expect(tester.takeException(), isNull);
    });
}
