import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/features/library/application/meme_playback_controller.dart';

void main() {
    test('播放槽按进入顺序取前 8 个，滑出释放递补（A-M3-04）', () {
        final container = ProviderContainer();
        addTearDown(container.dispose);
        final controller =
            container.read(memePlaybackControllerProvider.notifier);

        for (var id = 1; id <= 9; id++) {
            controller.markVisible(id);
        }
        var visible = container.read(memePlaybackControllerProvider);
        expect(visible, hasLength(9));
        for (var id = 1; id <= 8; id++) {
            expect(controller.isPlaying(id), isTrue, reason: '$id 占播放槽');
        }
        expect(controller.isPlaying(9), isFalse, reason: '超出并发上限不播');
        expect(
            MemePlaybackController.slotOf(visible, 5),
            4,
            reason: '槽位按进入顺序',
        );

        // 释放一个槽位后递补。
        controller.markInvisible(3);
        expect(controller.isPlaying(9), isTrue);
        expect(controller.isPlaying(3), isFalse);

        // 幂等与清空。
        controller.markVisible(9);
        visible = container.read(memePlaybackControllerProvider);
        expect(visible, hasLength(8));
        controller.clear();
        expect(container.read(memePlaybackControllerProvider), isEmpty);
        controller.clear();
        expect(controller.isPlaying(1), isFalse);
    });
}
