import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../library/application/library_selection_controller.dart';
import '../../library/application/meme_playback_controller.dart';
import '../data/doutula_market.dart';
import '../domain/meme_market.dart';

/// 在线搜索界面状态阶段（FR-OS-04 / FR-OS-09 / T-OS-03）。
enum OnlineSearchPhase {
  /// 非搜索态：展示本地表情库网格。
  idle,

  /// 首次搜索进行中。
  loading,

  /// 已有搜索结果。
  ready,

  /// 请求成功但无匹配条目。
  empty,

  /// 首次搜索失败（网络 / 超时 / 解析失败等）。
  error,
}

/// 搜索结果列表项：绑定会话内稳定的负整数 [localId]，专供动图播放槽
/// （`MemePlaybackController` 的 `Set<int>`）使用，避免与本地库自增正整数冲突。
@immutable
class OnlineSearchEntry {
  const OnlineSearchEntry({required this.localId, required this.item});

  final int localId;
  final MarketItem item;

  @override
  bool operator ==(Object other) =>
      other is OnlineSearchEntry &&
      other.localId == localId &&
      other.item == item;

  @override
  int get hashCode => Object.hash(localId, item);
}

/// 在线搜索完整不可变状态（FR-OS-04 / FR-OS-08 / FR-OS-09）。
@immutable
class OnlineSearchState {
  const OnlineSearchState({
    this.phase = OnlineSearchPhase.idle,
    this.query = '',
    this.items = const <OnlineSearchEntry>[],
    this.page = 0,
    this.nextPage,
    this.hasMore = false,
    this.loadingMore = false,
    this.loadMoreError = false,
    this.generation = 0,
    this.errorCode,
  });

  final OnlineSearchPhase phase;
  final String query;
  final List<OnlineSearchEntry> items;
  final int page;
  final int? nextPage;
  final bool hasMore;
  final bool loadingMore;
  final bool loadMoreError;
  final int generation;
  final MarketErrorCode? errorCode;

  /// 是否处于搜索态（非 idle）。
  bool get isActive => phase != OnlineSearchPhase.idle;

  /// 是否正在执行首次搜索。
  bool get isLoading => phase == OnlineSearchPhase.loading;

  /// 是否有已加载的搜索结果条目。
  bool get hasItems => items.isNotEmpty;

  OnlineSearchState copyWith({
    OnlineSearchPhase? phase,
    String? query,
    List<OnlineSearchEntry>? items,
    int? page,
    int? nextPage,
    bool clearNextPage = false,
    bool? hasMore,
    bool? loadingMore,
    bool? loadMoreError,
    int? generation,
    MarketErrorCode? errorCode,
    bool clearErrorCode = false,
  }) {
    return OnlineSearchState(
      phase: phase ?? this.phase,
      query: query ?? this.query,
      items: items ?? this.items,
      page: page ?? this.page,
      nextPage: clearNextPage ? null : (nextPage ?? this.nextPage),
      hasMore: hasMore ?? this.hasMore,
      loadingMore: loadingMore ?? this.loadingMore,
      loadMoreError: loadMoreError ?? this.loadMoreError,
      generation: generation ?? this.generation,
      errorCode: clearErrorCode ? null : (errorCode ?? this.errorCode),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is OnlineSearchState &&
        other.phase == phase &&
        other.query == query &&
        listEquals(other.items, items) &&
        other.page == page &&
        other.nextPage == nextPage &&
        other.hasMore == hasMore &&
        other.loadingMore == loadingMore &&
        other.loadMoreError == loadMoreError &&
        other.generation == generation &&
        other.errorCode == errorCode;
  }

  @override
  int get hashCode => Object.hash(
    phase,
    query,
    Object.hashAll(items),
    page,
    nextPage,
    hasMore,
    loadingMore,
    loadMoreError,
    generation,
    errorCode,
  );
}

/// 在线搜索全局控制器（FR-OS-04 / FR-OS-05 / FR-OS-08 / FR-OS-09 / T-OS-03）。
///
/// 挂在全局 `ProviderScope`：切页（如到设置页再回库页）保留搜索结果，
/// 应用重启不写入本地偏好、自然回到本地网格（D-OS-04 / AC-OS-07）。
final onlineSearchControllerProvider =
    NotifierProvider<OnlineSearchController, OnlineSearchState>(
      OnlineSearchController.new,
    );

class OnlineSearchController extends Notifier<OnlineSearchState> {
  MarketCancelToken? _activeSearchCancel;
  MarketCancelToken? _activeLoadMoreCancel;
  int _generation = 0;
  int _nextLocalId = -1;

  @override
  OnlineSearchState build() {
    ref.onDispose(_cancelActiveRequests);
    return const OnlineSearchState();
  }

  int _allocateLocalId() => _nextLocalId--;

  /// 显式提交搜索（D-OS-05 / AC-OS-01 / AC-OS-12）：
  /// - 去首尾空白后为空 → 不发请求、界面不变；
  /// - 递增世代号并取消在途请求，旧响应回来比对世代号不符直接丢弃；
  /// - 进入搜索态时清空本地多选集与播放槽（D-OS-19）。
  Future<void> submit(String rawKeyword) async {
    final trimmed = rawKeyword.trim();
    if (trimmed.isEmpty) {
      return;
    }

    _cancelActiveRequests();
    final cancel = MarketCancelToken();
    _activeSearchCancel = cancel;
    final currentGen = ++_generation;

    // 进入搜索态清空本地多选与播放槽（D-OS-19），结果网格接管播放槽。
    ref.read(librarySelectionControllerProvider.notifier).clear();
    ref.read(memePlaybackControllerProvider.notifier).clear();

    state = OnlineSearchState(
      phase: OnlineSearchPhase.loading,
      query: trimmed,
      items: const <OnlineSearchEntry>[],
      page: 1,
      nextPage: null,
      hasMore: false,
      loadingMore: false,
      loadMoreError: false,
      generation: currentGen,
    );

    try {
      final market = ref.read(memeMarketProvider);
      final result = await market.search(trimmed, page: 1, cancel: cancel);
      if (state.generation != currentGen || cancel.isCanceled) {
        return;
      }
      _activeSearchCancel = null;

      final seenIds = <String>{};
      final entries = <OnlineSearchEntry>[];
      for (final item in result.items) {
        if (seenIds.add(item.id)) {
          entries.add(OnlineSearchEntry(localId: _allocateLocalId(), item: item));
        }
      }

      if (entries.isEmpty) {
        state = OnlineSearchState(
          phase: OnlineSearchPhase.empty,
          query: trimmed,
          items: const <OnlineSearchEntry>[],
          page: 1,
          nextPage: null,
          hasMore: false,
          generation: currentGen,
        );
      } else {
        state = OnlineSearchState(
          phase: OnlineSearchPhase.ready,
          query: trimmed,
          items: List<OnlineSearchEntry>.unmodifiable(entries),
          page: 1,
          nextPage: result.nextPage,
          hasMore: result.hasMore,
          generation: currentGen,
        );
      }
    } on MarketException catch (error) {
      if (state.generation != currentGen ||
          cancel.isCanceled ||
          error.code == MarketErrorCode.cancelled) {
        return;
      }
      _activeSearchCancel = null;
      state = OnlineSearchState(
        phase: OnlineSearchPhase.error,
        query: trimmed,
        items: const <OnlineSearchEntry>[],
        page: 1,
        nextPage: null,
        hasMore: false,
        generation: currentGen,
        errorCode: error.code,
      );
    } catch (_) {
      if (state.generation != currentGen || cancel.isCanceled) {
        return;
      }
      _activeSearchCancel = null;
      state = OnlineSearchState(
        phase: OnlineSearchPhase.error,
        query: trimmed,
        items: const <OnlineSearchEntry>[],
        page: 1,
        nextPage: null,
        hasMore: false,
        generation: currentGen,
        errorCode: MarketErrorCode.unknown,
      );
    }
  }

  /// 错误态重试当前关键词（AC-OS-05 / FR-OS-09）。
  Future<void> retry() async {
    final currentQuery = state.query.trim();
    if (currentQuery.isEmpty) {
      return;
    }
    await submit(currentQuery);
  }

  /// 加载下一页并按 `MarketItem.id` 跨页去重（D-OS-03 / FR-OS-08 / AC-OS-11）。
  Future<void> loadMore() async {
    if (state.phase != OnlineSearchPhase.ready ||
        !state.hasMore ||
        state.loadingMore) {
      return;
    }
    final targetPage = state.nextPage ?? (state.page + 1);
    final currentGen = state.generation;
    final cancel = MarketCancelToken();
    _activeLoadMoreCancel?.cancel();
    _activeLoadMoreCancel = cancel;

    state = state.copyWith(loadingMore: true, loadMoreError: false);

    try {
      final market = ref.read(memeMarketProvider);
      final pageResult = await market.search(
        state.query,
        page: targetPage,
        cancel: cancel,
      );
      if (state.generation != currentGen || cancel.isCanceled) {
        return;
      }
      _activeLoadMoreCancel = null;

      final existingIds = <String>{
        for (final entry in state.items) entry.item.id,
      };
      final added = <OnlineSearchEntry>[];
      for (final item in pageResult.items) {
        if (existingIds.add(item.id)) {
          added.add(OnlineSearchEntry(localId: _allocateLocalId(), item: item));
        }
      }
      final merged = List<OnlineSearchEntry>.unmodifiable([
        ...state.items,
        ...added,
      ]);
      final hasMore =
          pageResult.hasMore &&
          added.isNotEmpty &&
          targetPage < DoutulaMarket.maxPage;
      state = state.copyWith(
        items: merged,
        page: targetPage,
        nextPage: pageResult.nextPage,
        clearNextPage: pageResult.nextPage == null,
        hasMore: hasMore,
        loadingMore: false,
        loadMoreError: false,
      );
    } on MarketException catch (error) {
      if (state.generation != currentGen ||
          cancel.isCanceled ||
          error.code == MarketErrorCode.cancelled) {
        return;
      }
      _activeLoadMoreCancel = null;
      // 分页失败保留已加载条目，底部展示重试行（D-OS-03 / AC-OS-11）。
      state = state.copyWith(loadingMore: false, loadMoreError: true);
    } catch (_) {
      if (state.generation != currentGen || cancel.isCanceled) {
        return;
      }
      _activeLoadMoreCancel = null;
      state = state.copyWith(loadingMore: false, loadMoreError: true);
    }
  }

  /// 退出搜索态（D-OS-04 / FR-OS-05 / D-OS-19）：
  /// 取消在途请求、递增世代号使晚到响应失效、清空状态回 idle，
  /// 并清空播放槽且递增 resync 供恢复显示的本地网格按几何重算可见动图。
  void exit() {
    _cancelActiveRequests();
    _generation++;
    ref.read(memePlaybackControllerProvider.notifier).clear();
    ref.read(memePlaybackResyncProvider.notifier).bump();
    state = OnlineSearchState(generation: _generation);
  }

  void _cancelActiveRequests() {
    _activeSearchCancel?.cancel();
    _activeSearchCancel = null;
    _activeLoadMoreCancel?.cancel();
    _activeLoadMoreCancel = null;
  }
}
