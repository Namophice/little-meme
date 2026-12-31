import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/features/library/application/meme_playback_controller.dart';

void main() {
  late ProviderContainer container;

  setUp(() {
    container = ProviderContainer();
    addTearDown(container.dispose);
  });

  MemePlaybackController controller() =>
      container.read(memePlaybackControllerProvider.notifier);

  Set<int> visible() => container.read(memePlaybackControllerProvider);

  test('setVisible 按给定顺序取前 8 个播放槽，超出的不播（A-M3-04）', () {
    final ordered = [for (var id = 1; id <= 9; id++) id];
    controller().setVisible(ordered);

    expect(visible().toList(), ordered, reason: '集合保持给定顺序');
    for (var id = 1; id <= 8; id++) {
      expect(controller().isPlaying(id), isTrue, reason: '$id 占播放槽');
    }
    expect(controller().isPlaying(9), isFalse, reason: '超出并发上限不播');
    expect(
      MemePlaybackController.slotOf(visible(), 5),
      4,
      reason: '槽位按给定顺序',
    );
  });

  test('可见集缩小后其余 id 递补进入播放槽', () {
    controller().setVisible([1, 2, 3, 4, 5, 6, 7, 8, 9]);

    controller().setVisible([1, 2, 4, 5, 6, 7, 8, 9]);

    expect(controller().isPlaying(3), isFalse, reason: '滚出视口即停止');
    expect(controller().isPlaying(9), isTrue, reason: '空出的槽位由 9 递补');
  });

  test('相同顺序的输入不改状态（no-op）', () {
    final notifications = <int>[];
    container.listen(
      memePlaybackControllerProvider,
      (_, next) => notifications.add(next.length),
    );

    controller().setVisible([1, 2, 3]);
    controller().setVisible([1, 2, 3]);

    expect(notifications, [3], reason: '重复写入同一可见集只通知一次');
  });

  test('集合相同但顺序不同视为变化，槽位随之改变', () {
    controller().setVisible([1, 2, 3]);

    controller().setVisible([3, 2, 1]);

    expect(visible().toList(), [3, 2, 1]);
    expect(MemePlaybackController.slotOf(visible(), 3), 0);
    expect(MemePlaybackController.slotOf(visible(), 1), 2);
  });

  test('重复的 id 只保留一个槽位', () {
    controller().setVisible([4, 4, 5]);

    expect(visible().toList(), [4, 5]);
  });

  test('clear 清空全部播放槽且可重复调用（§2.7）', () {
    controller().setVisible([1, 2]);
    expect(controller().isPlaying(1), isTrue);

    controller().clear();
    expect(visible(), isEmpty);
    expect(controller().isPlaying(1), isFalse);

    controller().clear();
    expect(visible(), isEmpty);

    controller().setVisible([1]);
    expect(controller().isPlaying(1), isTrue, reason: '清空后可整体重建');
  });

  test('重算世代号递增触发网格重算请求（Issue #43）', () {
    expect(container.read(memePlaybackResyncProvider), 0);

    container.read(memePlaybackResyncProvider.notifier).bump();
    container.read(memePlaybackResyncProvider.notifier).bump();

    expect(container.read(memePlaybackResyncProvider), 2);
  });
}
