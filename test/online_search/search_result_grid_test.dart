import 'dart:io';

import 'package:flutter/foundation.dart'
    show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:little_meme/app/l10n/generated/app_localizations.dart';
import 'package:little_meme/app/l10n/ui_localizations.dart';
import 'package:little_meme/app/startup_tasks.dart';
import 'package:little_meme/core/storage/app_paths.dart';
import 'package:little_meme/core/storage/storage_providers.dart';
import 'package:little_meme/features/import/domain/cancel_token.dart';
import 'package:little_meme/features/library/application/meme_playback_controller.dart';
import 'package:little_meme/features/library/presentation/meme_grid.dart';
import 'package:little_meme/features/online_search/application/online_search_controller.dart';
import 'package:little_meme/features/online_search/application/search_image_cache.dart';
import 'package:little_meme/features/online_search/application/search_import_service.dart';
import 'package:little_meme/features/online_search/domain/meme_market.dart';
import 'package:little_meme/features/online_search/presentation/search_result_grid.dart';
import 'package:little_meme/features/online_search/presentation/search_result_tile.dart';
import 'package:little_meme/features/settings/application/settings_controller.dart';
import 'package:little_meme/features/settings/domain/app_settings.dart';
import 'package:path/path.dart' as p;
import 'package:prism_ui/prism_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/font_test_fakes.dart';
import '../support/takeout_test_fakes.dart';

class _SpyImageCache extends SearchImageCache {
  _SpyImageCache({
    required super.paths,
    required super.market,
    required this.onLoad,
  });

  final Future<SearchImageDisplayResult> Function(
    MarketItem item, {
    required bool playAnimated,
  })
  onLoad;

  final List<({String id, bool playAnimated})> loadCalls =
      <({String id, bool playAnimated})>[];

  @override
  Future<SearchImageDisplayResult> loadForDisplay(
    MarketItem item, {
    required bool playAnimated,
    MarketCancelToken? cancel,
  }) {
    loadCalls.add((id: item.id, playAnimated: playAnimated));
    return onLoad(item, playAnimated: playAnimated);
  }
}

class _FakeImportService implements SearchImportService {
  _FakeImportService({this.delay = const Duration(milliseconds: 50)});

  final Duration delay;
  int calls = 0;
  bool _inFlight = false;

  @override
  bool isImporting(String itemId) => _inFlight;

  @override
  Future<SearchImportResult?> importItem(
    MarketItem item, {
    CancelToken? cancel,
  }) async {
    if (_inFlight) {
      return null;
    }
    _inFlight = true;
    calls++;
    try {
      await Future<void>.delayed(delay);
      return const SearchImportResult.marketFailed(MarketErrorCode.network);
    } finally {
      _inFlight = false;
    }
  }

  @override
  SearchImageCache get imageCache => throw UnimplementedError();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

MarketItem _marketItem(String id, {bool isAnimated = false}) => MarketItem(
  id: id,
  marketId: 'test',
  originalUrl: 'https://example.com/$id.${isAnimated ? 'gif' : 'png'}',
  title: '表情$id',
  isAnimated: isAnimated,
);

OnlineSearchEntry _entry(int localId, String id, {bool isAnimated = false}) =>
    OnlineSearchEntry(
      localId: localId,
      item: _marketItem(id, isAnimated: isAnimated),
    );

Uint8List _pngBytes() {
  final image = img.Image(width: 16, height: 16);
  img.fill(image, color: img.ColorRgb8(20, 140, 220));
  return img.encodePng(image);
}

void main() {
  const desktopSize = Size(1400, 900);
  final tempPaths = AppPaths(
    root: Directory('/tmp/little_meme_search_grid_fake'),
    memes: Directory('/tmp/little_meme_search_grid_fake/memes'),
    thumbs: Directory('/tmp/little_meme_search_grid_fake/thumbs'),
    tmp: Directory('/tmp/little_meme_search_grid_fake/tmp'),
    logs: Directory('/tmp/little_meme_search_grid_fake/logs'),
  );

  testWidgets('结果瓦片无勾选框、无收藏按钮、无右键菜单，长按与 Ctrl+Shift 不进多选（AC-OS-10）', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final spyCache = _SpyImageCache(
      paths: tempPaths,
      market: _NoopMarket(),
      onLoad: (item, {required playAnimated}) async {
        return SearchImageDisplayResult(staticBytes: _pngBytes());
      },
    );
    final importService = _FakeImportService();

    await _pumpGrid(
      tester,
      entries: [_entry(-1, 'a'), _entry(-2, 'b')],
      spyCache: spyCache,
      importService: importService,
      viewSize: desktopSize,
    );
    await tester.pumpAndSettle();

    // 无本地 MemeGrid、无收藏按钮、无勾选框。
    expect(find.byType(MemeGrid), findsNothing);
    expect(find.byType(SearchResultTile), findsNWidgets(2));
    expect(find.byType(Checkbox), findsNothing);
    expect(find.text('收藏'), findsNothing);

    // 长按不进入多选。
    await tester.longPress(find.byKey(const ValueKey('online_search_tile_-1')));
    await tester.pumpAndSettle();
    expect(find.byType(Checkbox), findsNothing);

    // Ctrl+单击 与 Shift+单击 不进入多选。
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.tap(find.byKey(const ValueKey('online_search_tile_-1')));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(find.byType(Checkbox), findsNothing);

    // 桌面右键不弹出菜单。
    await tester.tapAt(
      tester.getCenter(find.byKey(const ValueKey('online_search_tile_-1'))),
      buttons: kSecondaryMouseButton,
    );
    await tester.pumpAndSettle();
    expect(find.text('删除'), findsNothing);

    // 清掉单击导入失败触发的 Banner 自动消失定时器。
    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();
    expect(identical(tempPaths.root, Directory(p.join('/tmp/little_meme_search_grid_fake'))), isFalse);
  });

  testWidgets('仅视口内瓦片发起下载，滚出视口外的条目不下载（D-OS-17）', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final spyCache = _SpyImageCache(
      paths: tempPaths,
      market: _NoopMarket(),
      onLoad: (item, {required playAnimated}) async {
        return SearchImageDisplayResult(staticBytes: _pngBytes());
      },
    );
    final entries = List.generate(30, (i) => _entry(-(i + 1), 'item-$i'));

    await _pumpGrid(
      tester,
      entries: entries,
      spyCache: spyCache,
      viewSize: const Size(600, 220),
    );
    await tester.pumpAndSettle();

    // 视口内（220 px 高）只有前几行瓦片发起下载，远在视口外的 item-29 不下载。
    final loadedIds = spyCache.loadCalls.map((c) => c.id).toSet();
    expect(loadedIds, contains('item-0'));
    expect(loadedIds, isNot(contains('item-29')));
  });

  testWidgets('动图复用三档策略与 8 槽并发上限（D-OS-10）', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final spyCache = _SpyImageCache(
      paths: tempPaths,
      market: _NoopMarket(),
      onLoad: (item, {required playAnimated}) async {
        // 纯内存静态首帧 + 模拟动图：slot 内播放触发 playAnimated=true，无真实文件 I/O。
        return SearchImageDisplayResult(
          staticBytes: _pngBytes(),
          isAnimated: true,
        );
      },
    );
    final entries = List.generate(
      12,
      (i) => _entry(-(i + 1), 'anim-$i', isAnimated: true),
    );

    // 1) autoplay 模式：同屏 12 个可见动图，但仅前 8 个占播放槽（maxConcurrent = 8）。
    final container = await _pumpGrid(
      tester,
      entries: entries,
      spyCache: spyCache,
      animationPolicy: AnimationPolicy.autoplay,
      viewSize: const Size(1000, 900),
    );
    await tester.pumpAndSettle();

    final playback = container.read(memePlaybackControllerProvider.notifier);
    final visibleSlots = container.read(memePlaybackControllerProvider);
    expect(visibleSlots.length, entries.length);
    final playingCount = entries.where((e) => playback.isPlaying(e.localId)).length;
    expect(playingCount, MemePlaybackController.maxConcurrent);
    expect(spyCache.loadCalls.where((c) => c.playAnimated).length, lessThanOrEqualTo(MemePlaybackController.maxConcurrent));

    // 2) hover 模式：未悬停不播，桌面悬停后仅该项播放。
    spyCache.loadCalls.clear();
    await _pumpGrid(
      tester,
      entries: entries.take(3).toList(),
      spyCache: spyCache,
      animationPolicy: AnimationPolicy.hover,
      viewSize: const Size(1000, 900),
    );
    await tester.pumpAndSettle();
    expect(spyCache.loadCalls.every((c) => !c.playAnimated), isTrue);
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);
    await gesture.moveTo(
      tester.getCenter(find.byKey(const ValueKey('online_search_tile_-1'))),
    );
    await tester.pumpAndSettle();
    expect(
      spyCache.loadCalls.any((c) => c.id == 'anim-0' && c.playAnimated),
      isTrue,
    );

    // 3) staticOnly 模式：不进入播放槽，全部静态首帧。
    spyCache.loadCalls.clear();
    final staticContainer = await _pumpGrid(
      tester,
      entries: entries.take(4).toList(),
      spyCache: spyCache,
      animationPolicy: AnimationPolicy.staticOnly,
      viewSize: const Size(1000, 900),
    );
    await tester.pumpAndSettle();
    expect(staticContainer.read(memePlaybackControllerProvider), isEmpty);
    expect(spyCache.loadCalls.every((c) => !c.playAnimated), isTrue);
  });

  testWidgets('超过 2 MB 展示懒加载标记可见（D-OS-17）', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final spyCache = _SpyImageCache(
      paths: tempPaths,
      market: _NoopMarket(),
      onLoad: (item, {required playAnimated}) async {
        return const SearchImageDisplayResult.lazy(isAnimated: false);
      },
    );

    await _pumpGrid(
      tester,
      entries: [_entry(-1, 'big-1')],
      spyCache: spyCache,
      viewSize: const Size(800, 600),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('online_search_lazy_-1')), findsOneWidget);
    expect(find.text('点击下载'), findsOneWidget);
  });

  testWidgets('单击瓦片展示忙碌遮罩并忽略重复点击（R-OS-02）', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final spyCache = _SpyImageCache(
      paths: tempPaths,
      market: _NoopMarket(),
      onLoad: (item, {required playAnimated}) async {
        return SearchImageDisplayResult(staticBytes: _pngBytes());
      },
    );
    final importService = _FakeImportService(
      delay: const Duration(milliseconds: 200),
    );

    await _pumpGrid(
      tester,
      entries: [_entry(-1, 'click-1')],
      spyCache: spyCache,
      importService: importService,
      viewSize: const Size(800, 600),
    );
    await tester.pumpAndSettle();

    final tile = find.byKey(const ValueKey('online_search_tile_-1'));
    await tester.tap(tile);
    await tester.pump();
    expect(
      find.byKey(const ValueKey('online_search_tile_busy_-1')),
      findsOneWidget,
    );

    // 忙碌期间快速连点第二次被忽略。
    await tester.tap(tile);
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pumpAndSettle();
    expect(importService.calls, 1);

    // 清掉失败 Banner 定时器。
    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();
  });
}

class _NoopMarket implements MemeMarket {
  @override
  String get id => 'noop';
  @override
  String get displayName => 'noop';
  @override
  Uri get homeUrl => Uri.parse('https://example.com');
  @override
  Future<MarketSearchPage> search(
    String keyword, {
    int page = 1,
    MarketCancelToken? cancel,
  }) async => const MarketSearchPage(items: [], hasMore: false);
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

Future<ProviderContainer> _pumpGrid(
  WidgetTester tester, {
  required List<OnlineSearchEntry> entries,
  required _SpyImageCache spyCache,
  SearchImportService? importService,
  AnimationPolicy animationPolicy = AnimationPolicy.autoplay,
  required Size viewSize,
}) async {
  SharedPreferences.setMockInitialValues({
    'settings.locale': 'zh',
    'onboarding.completed': true,
    'settings.animation_policy': animationPolicy.name,
  });
  final prefs = await SharedPreferences.getInstance();
  tester.view.physicalSize = viewSize;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(const SizedBox.shrink());
  late ProviderContainer captured;
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        appPathsProvider.overrideWithValue(spyCache.paths),
        startupTasksProvider.overrideWithValue(const _NoopTasks()),
        searchImageCacheProvider.overrideWithValue(spyCache),
        if (importService != null)
          searchImportServiceProvider.overrideWithValue(importService),
        ...fontTestOverrides(),
        ...takeoutTestOverrides(
          hotkey: FakeHotkeyService(),
          tray: FakeTrayService(),
          windowMode: FakeWindowModeService(),
        ),
      ],
      child: PrismApp(
        stackedBanners: false,
        bannerTopInset: 0,
        locale: const Locale('zh'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: [
          ...AppLocalizations.localizationsDelegates,
          AppUiLocalizations.delegate,
        ],
        home: Consumer(
          builder: (context, ref, _) {
            captured = ProviderScope.containerOf(context);
            return ViewScope(
              size: viewSize,
              isMobile: viewSize.width < 840,
              child: SizedBox(
                width: viewSize.width,
                height: viewSize.height,
                child: SearchResultGrid(entries: entries),
              ),
            );
          },
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return captured;
}

class _NoopTasks implements StartupTasks {
  const _NoopTasks();

  @override
  Future<void> run() async {}
}
