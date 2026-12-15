import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/features/library/application/library_selection_controller.dart';

void main() {
    late ProviderContainer container;
    late LibrarySelectionController controller;

    setUp(() {
        container = ProviderContainer();
        addTearDown(container.dispose);
        controller =
            container.read(librarySelectionControllerProvider.notifier);
    });

    test('toggle 进入 / 退出多选，选空自动退出（§2.3）', () {
        controller.toggle(1);
        var state = container.read(librarySelectionControllerProvider);
        expect(state.isActive, isTrue);
        expect(state.selectedIds, {1});
        expect(state.anchorId, 1);

        controller.toggle(2);
        state = container.read(librarySelectionControllerProvider);
        expect(state.selectedIds, {1, 2});
        expect(state.anchorId, 2);

        controller
            ..toggle(1)
            ..toggle(2);
        state = container.read(librarySelectionControllerProvider);
        expect(state.isActive, isFalse);
        expect(state.anchorId, isNull);
    });

    test('长按 select：首次单选，并入已有选中集不丢选', () {
        controller.select(7);
        var state = container.read(librarySelectionControllerProvider);
        expect(state.selectedIds, {7});

        controller.select(8);
        state = container.read(librarySelectionControllerProvider);
        expect(state.selectedIds, {7, 8});
        expect(state.anchorId, 8);
    });

    test('selectRange 锚点连选，锚点失效退化为单选', () {
        final loaded = [1, 2, 3, 4, 5];
        controller
            ..toggle(2)
            ..selectRange(4, loaded);
        var state = container.read(librarySelectionControllerProvider);
        expect(state.selectedIds, {2, 3, 4});
        expect(state.anchorId, 2);

        // 反向范围。
        controller.selectRange(1, loaded);
        state = container.read(librarySelectionControllerProvider);
        expect(state.selectedIds, {1, 2, 3, 4});

        // 锚点不在已加载列表：退化为单选（§2.3）。
        controller.selectRange(5, [5]);
        state = container.read(librarySelectionControllerProvider);
        expect(state.selectedIds, {5});
    });

    test('selectAll 仅选已加载，removeIds 清理锚点与选空退出', () {
        controller.selectAll([1, 2, 3]);
        var state = container.read(librarySelectionControllerProvider);
        expect(state.selectedIds, {1, 2, 3});
        expect(state.anchorId, 1);

        controller.selectAll(const []);
        expect(
            container.read(librarySelectionControllerProvider).isActive,
            isFalse,
        );

        controller
            ..toggle(1)
            ..toggle(2);
        controller.removeIds([1, 2, 3]);
        state = container.read(librarySelectionControllerProvider);
        expect(state.isActive, isFalse);

        controller.toggle(4);
        controller.removeIds([4]);
        expect(
            container.read(librarySelectionControllerProvider).anchorId,
            isNull,
        );

        controller.toggle(5);
        controller.clear();
        expect(
            container.read(librarySelectionControllerProvider).isActive,
            isFalse,
        );
    });
}
