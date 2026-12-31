import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/core/storage/app_paths.dart';
import 'package:little_meme/core/storage/storage_providers.dart';
import 'package:little_meme/features/library/application/library_selection_controller.dart';
import 'package:little_meme/features/library/application/meme_playback_controller.dart';
import 'package:little_meme/features/online_search/application/online_search_controller.dart';
import 'package:little_meme/features/online_search/data/doutula_market.dart';
import 'package:little_meme/features/online_search/domain/meme_market.dart';

MarketItem _item(String id, {bool isAnimated = false}) => MarketItem(
  id: id,
  marketId: 'test',
  originalUrl: 'https://example.com/$id.jpg',
  title: '标题$id',
  isAnimated: isAnimated,
);

class _ControlledMarket implements MemeMarket {
  _ControlledMarket(this.handler);

  final Future<MarketSearchPage> Function(
    String keyword,
    int page,
    MarketCancelToken? cancel,
  )
  handler;

  final List<({String keyword, int page})> calls =
      <({String keyword, int page})>[];

  @override
  String get id => 'test';

  @override
  String get displayName => '测试市场';

  @override
  Uri get homeUrl => Uri.parse('https://example.com');

  @override
  Future<MarketSearchPage> search(
    String keyword, {
    int page = 1,
    MarketCancelToken? cancel,
  }) {
    calls.add((keyword: keyword, page: page));
    return handler(keyword, page, cancel);
  }

  @override
  Future<MarketImageStream> fetchImage(
    MarketItem item, {
    MarketCancelToken? cancel,
    bool allowReferer = false,
    int? maxBytes,
  }) async => const MarketImageStream(stream: Stream<List<int>>.empty());

  @override
  Future<void> dispose() async {}
}

void main() {
  ProviderContainer createContainer(_ControlledMarket market) {
    final container = ProviderContainer(
      overrides: [
        appPathsProvider.overrideWithValue(
          AppPaths(
            root: Directory('/tmp/test_ctrl'),
            memes: Directory('/tmp/test_ctrl/memes'),
            thumbs: Directory('/tmp/test_ctrl/thumbs'),
            tmp: Directory('/tmp/test_ctrl/tmp'),
            logs: Directory('/tmp/test_ctrl/logs'),
          ),
        ),
        memeMarketProvider.overrideWithValue(market),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  test('空关键词提交不发起请求、界面保持 idle（AC-OS-01 / D-OS-05）', () async {
    final market = _ControlledMarket((keyword, page, cancel) async {
      return MarketSearchPage(items: [_item('1')], hasMore: false);
    });
    final container = createContainer(market);
    final controller = container.read(onlineSearchControllerProvider.notifier);

    await controller.submit('   ');
    expect(market.calls, isEmpty);
    expect(container.read(onlineSearchControllerProvider).phase, OnlineSearchPhase.idle);
    expect(container.read(onlineSearchControllerProvider).isActive, isFalse);
  });

  test('提交仅发一次请求、分配负整数 localId 并清空本地多选与播放槽（D-OS-19）', () async {
    final market = _ControlledMarket((keyword, page, cancel) async {
      return MarketSearchPage(items: [_item('a'), _item('b')], hasMore: true, nextPage: 2);
    });
    final container = createContainer(market);
    container.read(librarySelectionControllerProvider.notifier).select(7);
    container.read(memePlaybackControllerProvider.notifier).setVisible([7]);

    final controller = container.read(onlineSearchControllerProvider.notifier);
    await controller.submit('  猫猫  ');

    final state = container.read(onlineSearchControllerProvider);
    expect(market.calls, [(keyword: '猫猫', page: 1)]);
    expect(state.phase, OnlineSearchPhase.ready);
    expect(state.query, '猫猫');
    expect(state.items.map((e) => e.item.id).toList(), ['a', 'b']);
    expect(state.items.every((e) => e.localId < 0), isTrue);
    expect(state.items[0].localId, isNot(state.items[1].localId));
    expect(state.hasMore, isTrue);
    expect(container.read(librarySelectionControllerProvider).isActive, isFalse);
    expect(container.read(memePlaybackControllerProvider), isEmpty);
  });

  test('竞态防护：先提交的请求晚于后提交返回时被丢弃，仅展示后者（AC-OS-12）', () async {
    final firstCompleter = Completer<MarketSearchPage>();
    final secondCompleter = Completer<MarketSearchPage>();
    final market = _ControlledMarket((keyword, page, cancel) {
      return keyword == '旧词' ? firstCompleter.future : secondCompleter.future;
    });
    final container = createContainer(market);
    final controller = container.read(onlineSearchControllerProvider.notifier);

    final firstFuture = controller.submit('旧词');
    final secondFuture = controller.submit('新词');

    // 第二次先返回。
    secondCompleter.complete(
      MarketSearchPage(items: [_item('new-1')], hasMore: false),
    );
    await secondFuture;

    // 第一次晚返回，绝不能覆盖第二次结果。
    firstCompleter.complete(
      MarketSearchPage(items: [_item('old-1')], hasMore: false),
    );
    await firstFuture;

    final state = container.read(onlineSearchControllerProvider);
    expect(state.query, '新词');
    expect(state.phase, OnlineSearchPhase.ready);
    expect(state.items.map((e) => e.item.id).toList(), ['new-1']);
  });

  test('分页追加并按 MarketItem.id 跨页去重，失败保留已有条目且可重试（AC-OS-11）', () async {
    var failSecondPageOnce = true;
    final market = _ControlledMarket((keyword, page, cancel) async {
      if (page == 1) {
        return MarketSearchPage(
          items: [_item('p1-a'), _item('p1-b')],
          hasMore: true,
          nextPage: 2,
        );
      }
      if (page == 2 && failSecondPageOnce) {
        failSecondPageOnce = false;
        throw const MarketException(MarketErrorCode.network, '断网');
      }
      return MarketSearchPage(
        items: [_item('p1-b'), _item('p2-c')], // 含跨页重复项 p1-b
        hasMore: false,
      );
    });
    final container = createContainer(market);
    final controller = container.read(onlineSearchControllerProvider.notifier);

    await controller.submit('测试');
    expect(
      container.read(onlineSearchControllerProvider).items.map((e) => e.item.id),
      ['p1-a', 'p1-b'],
    );

    // 第 2 页失败：保留已有条目，标记 loadMoreError。
    await controller.loadMore();
    var state = container.read(onlineSearchControllerProvider);
    expect(state.items.map((e) => e.item.id).toList(), ['p1-a', 'p1-b']);
    expect(state.loadingMore, isFalse);
    expect(state.loadMoreError, isTrue);

    // 重试第 2 页成功：追加 p2-c、去重 p1-b、hasMore 变 false。
    await controller.loadMore();
    state = container.read(onlineSearchControllerProvider);
    expect(state.items.map((e) => e.item.id).toList(), ['p1-a', 'p1-b', 'p2-c']);
    expect(state.hasMore, isFalse);
    expect(state.loadMoreError, isFalse);
  });

  test('首次失败进入 error 态，retry 后恢复；exit 清空并使在途请求失效（AC-OS-05 / AC-OS-06）', () async {
    var shouldFail = true;
    final exitRaceCompleter = Completer<MarketSearchPage>();
    final market = _ControlledMarket((keyword, page, cancel) async {
      if (keyword == '慢词') {
        return exitRaceCompleter.future;
      }
      if (shouldFail) {
        shouldFail = false;
        throw const MarketException(MarketErrorCode.timeout, '超时');
      }
      return MarketSearchPage(items: [_item('ok')], hasMore: false);
    });
    final container = createContainer(market);
    final controller = container.read(onlineSearchControllerProvider.notifier);

    await controller.submit('错误词');
    var state = container.read(onlineSearchControllerProvider);
    expect(state.phase, OnlineSearchPhase.error);
    expect(state.errorCode, MarketErrorCode.timeout);

    await controller.retry();
    state = container.read(onlineSearchControllerProvider);
    expect(state.phase, OnlineSearchPhase.ready);
    expect(state.items.map((e) => e.item.id).toList(), ['ok']);

    // 提交慢词后立刻 exit，晚到的慢词响应不应污染 idle 状态。
    final slowFuture = controller.submit('慢词');
    expect(container.read(onlineSearchControllerProvider).phase, OnlineSearchPhase.loading);
    final resyncBefore = container.read(memePlaybackResyncProvider);
    controller.exit();
    expect(container.read(onlineSearchControllerProvider).phase, OnlineSearchPhase.idle);
    expect(container.read(memePlaybackResyncProvider), greaterThan(resyncBefore));

    exitRaceCompleter.complete(
      MarketSearchPage(items: [_item('late')], hasMore: false),
    );
    await slowFuture;
    expect(container.read(onlineSearchControllerProvider).phase, OnlineSearchPhase.idle);
    expect(container.read(onlineSearchControllerProvider).items, isEmpty);
  });
}
