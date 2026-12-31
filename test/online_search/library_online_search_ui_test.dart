import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:little_meme/app/shell/app_dock.dart';
import 'package:little_meme/app/shell/grouped_sidebar.dart';
import 'package:little_meme/core/db/app_database.dart';
import 'package:little_meme/core/db/database_providers.dart';
import 'package:little_meme/core/image/share_normalizer.dart';
import 'package:little_meme/features/import/domain/cancel_token.dart';
import 'package:little_meme/features/online_search/application/search_image_cache.dart';
import 'package:little_meme/features/online_search/application/search_import_service.dart';
import 'package:little_meme/features/online_search/domain/meme_market.dart';
import 'package:little_meme/features/online_search/presentation/search_result_grid.dart';
import 'package:little_meme/features/settings/presentation/settings_page.dart';
import 'package:little_meme/platform/platform_services.dart';
import 'package:little_meme/platform/url_launcher_service.dart';
import 'package:prism_ui/prism_ui.dart';

import '../support/pump_prism_app.dart';
import '../support/share_test_support.dart';

Meme _localMeme(int id, {int? favoritedAt}) => Meme(
  id: id,
  fileName: 'ab/cd/local$id.png',
  thumbName: null,
  contentHash: 'local-hash-$id',
  format: 'png',
  isAnimated: false,
  width: 16,
  height: 16,
  byteSize: 10,
  importedAt: id,
  favoritedAt: favoritedAt,
);

MarketItem _marketItem(String id) => MarketItem(
  id: id,
  marketId: 'doutula',
  originalUrl: 'https://example.com/$id.png',
  title: '在线_$id',
  isAnimated: false,
);

Uint8List _pngBytes({int r = 80}) {
  final image = img.Image(width: 16, height: 16);
  img.fill(image, color: img.ColorRgb8(r, 120, 200));
  return img.encodePng(image);
}

class _ScriptedMarket implements MemeMarket {
  _ScriptedMarket(this.onSearch);

  final Future<MarketSearchPage> Function(String keyword, int page) onSearch;
  final List<({String keyword, int page})> searchCalls =
      <({String keyword, int page})>[];

  @override
  String get id => 'doutula';

  @override
  String get displayName => '斗图啦';

  @override
  Uri get homeUrl => Uri.parse('https://www.doutula.com');

  @override
  Future<MarketSearchPage> search(
    String keyword, {
    int page = 1,
    MarketCancelToken? cancel,
  }) {
    searchCalls.add((keyword: keyword, page: page));
    return onSearch(keyword, page);
  }

  @override
  Future<MarketImageStream> fetchImage(
    MarketItem item, {
    MarketCancelToken? cancel,
    bool allowReferer = false,
    int? maxBytes,
  }) async {
    final bytes = _pngBytes();
    return MarketImageStream(
      stream: Stream.value(bytes),
      contentLength: bytes.length,
      contentType: 'image/png',
    );
  }

  @override
  Future<void> dispose() async {}
}

class _InMemoryDisplayCache extends SearchImageCache {
  _InMemoryDisplayCache({required super.paths, required super.market});

  @override
  Future<SearchImageDisplayResult> loadForDisplay(
    MarketItem item, {
    required bool playAnimated,
    MarketCancelToken? cancel,
  }) async {
    return SearchImageDisplayResult(staticBytes: _pngBytes());
  }

  @override
  Future<SearchDownloadedOriginal> downloadOriginalForImport(
    MarketItem item, {
    MarketCancelToken? cancel,
  }) {
    throw UnimplementedError();
  }
}

class _RecordingPlatformServices implements PlatformServices {
  final List<String> copied = <String>[];

  @override
  bool get supportsSystemShare => false;

  @override
  Future<void> copyImage(String absolutePath) async {
    copied.add(absolutePath);
  }

  @override
  Future<void> shareImage(String absolutePath) async {}
}

class _RecordingSharePlatform implements PlatformServices {
  _RecordingSharePlatform(this.sharedPaths);

  final List<String> sharedPaths;

  @override
  bool get supportsSystemShare => true;

  @override
  Future<void> copyImage(String absolutePath) async {}

  @override
  Future<void> shareImage(String absolutePath) async {
    sharedPaths.add(absolutePath);
  }
}

class _RecordingImportService implements SearchImportService {
  _RecordingImportService(this.byItemId);

  final Map<String, Meme> byItemId;
  final List<String> importedIds = <String>[];
  final Set<String> _inFlight = <String>{};

  @override
  bool isImporting(String itemId) => _inFlight.contains(itemId);

  @override
  Future<SearchImportResult?> importItem(
    MarketItem item, {
    CancelToken? cancel,
  }) async {
    if (!_inFlight.add(item.id)) {
      return null;
    }
    try {
      importedIds.add(item.id);
      final meme = byItemId[item.id];
      if (meme == null) {
        return const SearchImportResult.marketFailed(MarketErrorCode.network);
      }
      return SearchImportResult.success(meme: meme, wasNewlyImported: true);
    } finally {
      _inFlight.remove(item.id);
    }
  }

  @override
  SearchImageCache get imageCache => throw UnimplementedError();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _RecordingUrlLauncher implements UrlLauncherService {
  final List<Uri> opened = <Uri>[];
  bool result = true;

  @override
  Future<bool> openExternal(Uri url) async {
    opened.add(url);
    return result;
  }
}

Future<void> _settleBanner(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 7));
  await tester.pumpAndSettle();
}

Future<void> _simulateBack(WidgetTester tester) async {
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    'flutter/navigation',
    const JSONMethodCodec().encodeMethodCall(const MethodCall('popRoute')),
    (data) {},
  );
  await tester.pumpAndSettle();
}

void main() {
  const wide = Size(1400, 900);
  const mobile = Size(400, 800);
  final fakePaths = testAppPaths();

  testWidgets('显式提交（回车 / 点搜索按钮）、空词守卫、隐藏四控件与计数、展示 loading → 结果（AC-OS-01 / AC-OS-04 / D-OS-12）', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final searchCompleter = Completer<MarketSearchPage>();
    final market = _ScriptedMarket((keyword, page) {
      if (keyword == '猫') {
        return searchCompleter.future;
      }
      return Future.value(const MarketSearchPage(items: [], hasMore: false));
    });

    await pumpPrismApp(
      tester,
      viewSize: wide,
      memeCount: 2,
      gridMemes: [_localMeme(1), _localMeme(2)],
      market: market,
    );

    // 初始本地态可见四控件、本地瓦片与计数。
    expect(find.byKey(const ValueKey('library_sort_button')), findsOneWidget);
    expect(find.byKey(const ValueKey('library_random_button')), findsOneWidget);
    expect(find.byKey(const ValueKey('library_filter_row')), findsOneWidget);
    expect(find.byKey(const ValueKey('library_count_label')), findsOneWidget);

    // 空关键词提交不请求、界面不变（AC-OS-01）。
    await tester.tap(find.byKey(const ValueKey('library_search_submit_button')));
    await tester.pumpAndSettle();
    expect(market.searchCalls, isEmpty);
    expect(find.byKey(const ValueKey('library_count_label')), findsOneWidget);

    // 输入关键词但不提交不请求（AC-OS-01）。
    await tester.enterText(
      find.byKey(const ValueKey('library_search_field')),
      '猫',
    );
    await tester.pumpAndSettle();
    expect(market.searchCalls, isEmpty);

    // 按回车显式提交 → 立即隐藏本地网格、四控件与计数，展示 loading（AC-OS-04 / D-OS-12）。
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();
    expect(market.searchCalls, [(keyword: '猫', page: 1)]);
    expect(find.byKey(const ValueKey('online_search_loading')), findsOneWidget);
    expect(find.byKey(const ValueKey('library_sort_button')), findsNothing);
    expect(find.byKey(const ValueKey('library_random_button')), findsNothing);
    expect(find.byKey(const ValueKey('library_filter_row')), findsNothing);
    expect(find.byKey(const ValueKey('library_count_label')), findsNothing);
    expect(find.byKey(const ValueKey('meme_tile_1')), findsNothing);

    // 结果返回 → 展示结果网格（AC-OS-05）。
    searchCompleter.complete(
      MarketSearchPage(
        items: [_marketItem('m1'), _marketItem('m2')],
        hasMore: false,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('online_search_loading')), findsNothing);
    expect(find.byType(SearchResultGrid), findsOneWidget);
    expect(find.byKey(const ValueKey('online_search_tile_-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('online_search_tile_-2')), findsOneWidget);
    expect(find.byKey(const ValueKey('library_count_label')), findsNothing);
  });

  testWidgets('空态与失败重试（AC-OS-05）', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    var shouldFail = true;
    final market = _ScriptedMarket((keyword, page) async {
      if (keyword == '空结果') {
        return const MarketSearchPage(items: [], hasMore: false);
      }
      if (shouldFail) {
        shouldFail = false;
        throw const MarketException(MarketErrorCode.timeout, '超时');
      }
      return MarketSearchPage(items: [_marketItem('ok')], hasMore: false);
    });

    await pumpPrismApp(
      tester,
      viewSize: wide,
      memeCount: 1,
      gridMemes: [_localMeme(1)],
      market: market,
    );

    // 无结果 → 展示空态。
    await tester.enterText(
      find.byKey(const ValueKey('library_search_field')),
      '空结果',
    );
    await tester.tap(find.byKey(const ValueKey('library_search_submit_button')));
    await tester.pumpAndSettle();
    expect(find.text('未找到相关表情'), findsOneWidget);

    // 失败 → 展示错误态与重试按钮，点重试后成功。
    await tester.enterText(
      find.byKey(const ValueKey('library_search_field')),
      '报错词',
    );
    await tester.tap(find.byKey(const ValueKey('library_search_submit_button')));
    await tester.pumpAndSettle();
    expect(find.text('在线搜索失败'), findsOneWidget);
    expect(find.text('请求超时，请稍后重试。'), findsOneWidget);

    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('online_search_tile_-1')), findsOneWidget);
  });

  testWidgets('Esc / 框内清除按钮退出搜索态并恢复本地网格与原「仅收藏」筛选（AC-OS-06 / D-OS-11 / D-OS-18）', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await db.memeDao.insertMeme(
      MemesCompanion.insert(
        fileName: 'ab/cd/fav1.png',
        contentHash: 'fav-h1',
        format: 'png',
        width: 16,
        height: 16,
        byteSize: 10,
        importedAt: 1,
        favoritedAt: const Value(1000),
      ),
    );
    await db.memeDao.insertMeme(
      MemesCompanion.insert(
        fileName: 'ab/cd/plain2.png',
        contentHash: 'plain-h2',
        format: 'png',
        width: 16,
        height: 16,
        byteSize: 10,
        importedAt: 2,
      ),
    );
    final market = _ScriptedMarket((keyword, page) async {
      return MarketSearchPage(items: [_marketItem('r1')], hasMore: false);
    });

    await pumpPrismApp(
      tester,
      viewSize: wide,
      useRealGrid: true,
      market: market,
      extraOverrides: [appDatabaseProvider.overrideWithValue(db)],
    );

    // 先切到「仅收藏」。
    await tester.tap(find.text('仅收藏'));
    await tester.pumpAndSettle();
    expect(find.text('筛选出 1 张'), findsOneWidget);

    // 搜索 → 进入搜索态。
    await tester.enterText(
      find.byKey(const ValueKey('library_search_field')),
      '猫',
    );
    await tester.tap(find.byKey(const ValueKey('library_search_submit_button')));
    await tester.pumpAndSettle();
    expect(find.byType(SearchResultGrid), findsOneWidget);

    // 手动把关键词删空不退出搜索态（D-OS-18）。
    await tester.enterText(
      find.byKey(const ValueKey('library_search_field')),
      '',
    );
    await tester.pumpAndSettle();
    expect(find.byType(SearchResultGrid), findsOneWidget);

    // Esc 退出搜索态并恢复原「仅收藏」筛选（AC-OS-06）。
    await tester.sendKeyDownEvent(LogicalKeyboardKey.escape);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(SearchResultGrid), findsNothing);
    expect(find.text('筛选出 1 张'), findsOneWidget);

    // 再次搜索，然后点搜索框内清除按钮退出，焦点留在搜索框（D-OS-11）。
    await tester.enterText(
      find.byKey(const ValueKey('library_search_field')),
      '狗',
    );
    await tester.tap(find.byKey(const ValueKey('library_search_submit_button')));
    await tester.pumpAndSettle();
    expect(find.byType(SearchResultGrid), findsOneWidget);
    final clearButton = find.byTooltip('清除搜索');
    expect(clearButton, findsOneWidget);
    await tester.tap(clearButton);
    await tester.pumpAndSettle();
    expect(find.byType(SearchResultGrid), findsNothing);
    expect(find.text('筛选出 1 张'), findsOneWidget);
    final searchWidget = tester.widget<SearchField>(
      find.byKey(const ValueKey('library_search_field')),
    );
    expect(searchWidget.focusNode?.hasFocus, isTrue);

    // 卸载树结束 drift 订阅。
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });

  testWidgets('移动端返回键退出搜索态（AC-OS-06 / D-OS-04）', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final market = _ScriptedMarket((keyword, page) async {
      return MarketSearchPage(items: [_marketItem('m1')], hasMore: false);
    });

    await pumpPrismApp(
      tester,
      viewSize: mobile,
      memeCount: 2,
      gridMemes: [_localMeme(1), _localMeme(2)],
      market: market,
    );

    // 手机端进入搜索态时排序与随机一张等分行同样隐藏（D-OS-08）。
    expect(find.byKey(const ValueKey('library_sort_button')), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('library_search_field')),
      '猫',
    );
    await tester.tap(find.byKey(const ValueKey('library_search_submit_button')));
    await tester.pumpAndSettle();
    expect(find.byType(SearchResultGrid), findsOneWidget);
    expect(find.byKey(const ValueKey('library_sort_button')), findsNothing);
    expect(find.byKey(const ValueKey('library_count_label')), findsNothing);

    // 移动系统返回键优先退出搜索态、恢复本地网格。
    await _simulateBack(tester);
    expect(find.byType(SearchResultGrid), findsNothing);
    expect(find.byKey(const ValueKey('library_sort_button')), findsOneWidget);
    expect(find.byKey(const ValueKey('library_count_label')), findsOneWidget);
    expect(find.byType(AppDock), findsOneWidget);
  });

  testWidgets('切换到设置页再回库页保留当前搜索词与结果；重启后回本地网格（AC-OS-07）', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final market = _ScriptedMarket((keyword, page) async {
      return MarketSearchPage(items: [_marketItem('keep1')], hasMore: false);
    });

    await pumpPrismApp(
      tester,
      viewSize: wide,
      memeCount: 1,
      gridMemes: [_localMeme(1)],
      market: market,
    );

    await tester.enterText(
      find.byKey(const ValueKey('library_search_field')),
      '保留词',
    );
    await tester.tap(find.byKey(const ValueKey('library_search_submit_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('online_search_tile_-1')), findsOneWidget);

    // 切去设置页再切回表情库：保留搜索词与结果。
    await tester.tap(
      find.descendant(
        of: find.byType(GroupedSidebar),
        matching: find.text('设置'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(SettingsPage), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byType(GroupedSidebar),
        matching: find.text('表情库'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(SearchResultGrid), findsOneWidget);
    expect(find.byKey(const ValueKey('online_search_tile_-1')), findsOneWidget);
    final searchWidget = tester.widget<SearchField>(
      find.byKey(const ValueKey('library_search_field')),
    );
    expect(searchWidget.controller?.text, '保留词');

    // 模拟重启应用（新 ProviderScope）：回到本地网格。
    await pumpPrismApp(
      tester,
      viewSize: wide,
      memeCount: 1,
      gridMemes: [_localMeme(1)],
      market: market,
    );
    expect(find.byType(SearchResultGrid), findsNothing);
    expect(find.byKey(const ValueKey('meme_tile_1')), findsOneWidget);
  });

  testWidgets('桌面单击结果先隐性导入再复制，重复点击复用既有记录（AC-OS-08 / AC-OS-09）', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final savedMeme = _localMeme(42);
    final market = _ScriptedMarket(
      (keyword, page) async => MarketSearchPage(
        items: [_marketItem('net-1'), _marketItem('net-2')],
        hasMore: false,
      ),
    );
    final cache = _InMemoryDisplayCache(paths: fakePaths, market: market);
    final importService = _RecordingImportService({
      'net-1': savedMeme,
      'net-2': savedMeme, // 同内容重复命中同一本地记录
    });
    final platform = _RecordingPlatformServices();

    await pumpPrismApp(
      tester,
      viewSize: wide,
      memeCount: 0,
      gridMemes: const [],
      paths: fakePaths,
      market: market,
      searchImageCache: cache,
      searchImportService: importService,
      extraOverrides: [platformServicesProvider.overrideWithValue(platform)],
    );

    await tester.enterText(
      find.byKey(const ValueKey('library_search_field')),
      '猫',
    );
    await tester.tap(find.byKey(const ValueKey('library_search_submit_button')));
    await tester.pumpAndSettle();

    // 单击第一个搜索结果 → 隐性导入拿到 Meme 42 + 复制。
    await tester.tap(find.byKey(const ValueKey('online_search_tile_-1')));
    await tester.pumpAndSettle();
    expect(importService.importedIds, ['net-1']);
    expect(platform.copied, hasLength(1));
    expect(platform.copied.single, contains('local42.png'));
    expect(find.text('已复制'), findsOneWidget);
    await _settleBanner(tester);

    // 单击第二个重复结果 → 复用既有 Meme 42 + 复制同一路径（AC-OS-09）。
    await tester.tap(find.byKey(const ValueKey('online_search_tile_-2')));
    await tester.pumpAndSettle();
    expect(importService.importedIds, ['net-1', 'net-2']);
    expect(platform.copied, hasLength(2));
    expect(platform.copied[1], contains('local42.png'));
    await _settleBanner(tester);
  });

  testWidgets('移动点按结果先隐性导入再调起系统分享，导入失败不分享（AC-OS-08）', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final workspace = ShareTestWorkspace.create();
    addTearDown(workspace.dispose);
    final sharedPaths = <String>[];
    final sharePlatform = _RecordingSharePlatform(sharedPaths);
    final normalizer = FakeShareNormalizer(
      ShareNormalized.converted(
        bytes: Uint8List.fromList(const [1, 2, 3]),
        extension: 'png',
      ),
    );
    final localMeme = _localMeme(88);
    final market = _ScriptedMarket(
      (keyword, page) async =>
          MarketSearchPage(items: [_marketItem('s1')], hasMore: false),
    );
    final successImport = _RecordingImportService({'s1': localMeme});
    final cache = _InMemoryDisplayCache(paths: workspace.paths, market: market);

    await pumpPrismApp(
      tester,
      viewSize: mobile,
      memeCount: 0,
      gridMemes: const [],
      paths: workspace.paths,
      market: market,
      searchImageCache: cache,
      searchImportService: successImport,
      extraOverrides: [
        shareServiceOverride(
          paths: workspace.paths,
          platformServices: sharePlatform,
          normalizer: normalizer,
        ),
      ],
    );

    await tester.enterText(
      find.byKey(const ValueKey('library_search_field')),
      '分享',
    );
    await tester.tap(find.byKey(const ValueKey('library_search_submit_button')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('online_search_tile_-1')));
    await tester.pumpAndSettle();
    expect(sharedPaths, hasLength(1));
    expect(sharedPaths.single, endsWith('local88.png'));

    // 替换导入服务为失败态：点按提示失败且不调起分享（AC-OS-08）。
    await pumpPrismApp(
      tester,
      viewSize: mobile,
      memeCount: 0,
      gridMemes: const [],
      paths: workspace.paths,
      market: market,
      searchImageCache: cache,
      searchImportService: _RecordingImportService(const {}),
      extraOverrides: [
        shareServiceOverride(
          paths: workspace.paths,
          platformServices: sharePlatform,
          normalizer: normalizer,
        ),
      ],
    );
    await tester.enterText(
      find.byKey(const ValueKey('library_search_field')),
      '失败',
    );
    await tester.tap(find.byKey(const ValueKey('library_search_submit_button')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('online_search_tile_-1')));
    await tester.pumpAndSettle();
    expect(sharedPaths, hasLength(1)); // 未新增分享调用
    expect(find.text('下载图片失败，请重试'), findsOneWidget);
    await _settleBanner(tester);
  });

  testWidgets('设置页展示接入市场名称、链接与版权致谢，点击打开主页（AC-OS-03）', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final launcher = _RecordingUrlLauncher();
    await pumpPrismApp(
      tester,
      viewSize: wide,
      extraOverrides: [urlLauncherServiceProvider.overrideWithValue(launcher)],
    );

    await tester.tap(
      find.descendant(
        of: find.byType(GroupedSidebar),
        matching: find.text('设置'),
      ),
    );
    await tester.pumpAndSettle();
    final scrollable = find.descendant(
      of: find.byType(SettingsPage),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('settings_online_market_doutula')),
      300,
      scrollable: scrollable,
    );
    await tester.drag(scrollable, const Offset(0, -120));
    await tester.pumpAndSettle();

    expect(find.text('在线表情包市场'), findsOneWidget);
    expect(
      find.text('感谢 斗图啦（https://www.doutula.com）提供在线搜索；图片版权归原作者与市场所有'),
      findsOneWidget,
    );

    await tester.tap(
      find.byKey(const ValueKey('settings_online_market_doutula')),
    );
    await tester.pumpAndSettle();
    expect(launcher.opened, [Uri.parse('https://www.doutula.com')]);
  });
}
