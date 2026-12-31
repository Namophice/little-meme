import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:little_meme/core/image/thumbnail_generator.dart';
import 'package:little_meme/core/storage/app_paths.dart';
import 'package:little_meme/features/online_search/application/search_image_cache.dart';
import 'package:little_meme/features/online_search/domain/meme_market.dart';
import 'package:path/path.dart' as p;

Uint8List _pngBytes({int width = 16, int height = 16}) {
  final image = img.Image(width: width, height: height);
  img.fill(image, color: img.ColorRgb8(40, 120, 200));
  return img.encodePng(image);
}

Uint8List _animatedGifBytes() {
  final frame1 = img.Image(width: 12, height: 12);
  img.fill(frame1, color: img.ColorRgb8(255, 0, 0));
  final frame2 = img.Image(width: 12, height: 12);
  img.fill(frame2, color: img.ColorRgb8(0, 255, 0));
  frame1.addFrame(frame2);
  return img.encodeGif(frame1);
}

class _FakeMemeMarket implements MemeMarket {
  _FakeMemeMarket(this.onFetch);

  final Future<MarketImageStream> Function(
    MarketItem item,
    MarketCancelToken? cancel,
    int? maxBytes,
  )
  onFetch;

  int activeRequests = 0;
  int maxObservedConcurrency = 0;
  int fetchCount = 0;

  @override
  String get id => 'fake';

  @override
  String get displayName => '假市场';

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
  }) async {
    fetchCount++;
    activeRequests++;
    if (activeRequests > maxObservedConcurrency) {
      maxObservedConcurrency = activeRequests;
    }
    try {
      return await onFetch(item, cancel, maxBytes);
    } finally {
      activeRequests--;
    }
  }

  @override
  Future<void> dispose() async {}
}

void main() {
  late Directory root;
  late AppPaths paths;

  setUp(() async {
    root = Directory.systemTemp.createTempSync('little_meme_search_cache_');
    paths = AppPaths(
      root: root,
      memes: Directory(p.join(root.path, 'memes')),
      thumbs: Directory(p.join(root.path, 'thumbs')),
      tmp: Directory(p.join(root.path, 'tmp')),
      logs: Directory(p.join(root.path, 'logs')),
    );
    await paths.ensureLayout();
  });

  tearDown(() {
    if (root.existsSync()) {
      root.deleteSync(recursive: true);
    }
  });

  test('并发下载不超过 2（D-OS-17）', () async {
    final gate = Completer<void>();
    final market = _FakeMemeMarket((item, cancel, maxBytes) async {
      await gate.future;
      final bytes = _pngBytes();
      return MarketImageStream(
        stream: Stream.value(bytes),
        contentLength: bytes.length,
        contentType: 'image/png',
      );
    });
    final cache = SearchImageCache(
      paths: paths,
      market: market,
      maxConcurrentDownloads: 2,
    );

    final items = List.generate(
      5,
      (i) => MarketItem(
        id: 'item-$i',
        marketId: 'fake',
        originalUrl: 'https://example.com/$i.png',
        isAnimated: false,
      ),
    );
    final futures = [
      for (final item in items)
        cache.loadForDisplay(item, playAnimated: false),
    ];
    // 放行等待队列。
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(market.maxObservedConcurrency, lessThanOrEqualTo(2));
    gate.complete();
    final results = await Future.wait(futures);
    expect(results, hasLength(5));
    expect(results.every((r) => r.file != null), isTrue);
  });

  test('超过 2 MB 显示阈值时中止并标记懒加载，但导入下载不受该阈值限制（D-OS-17）', () async {
    final bigBytes = Uint8List(3 * 1024 * 1024);
    final market = _FakeMemeMarket((item, cancel, maxBytes) async {
      if (maxBytes != null && bigBytes.length > maxBytes) {
        throw MarketException(MarketErrorCode.tooLarge, '超过上限');
      }
      return MarketImageStream(
        stream: Stream.value(bigBytes),
        contentLength: bigBytes.length,
        contentType: 'image/png',
      );
    });
    final cache = SearchImageCache(
      paths: paths,
      market: market,
      lazyLoadByteThreshold: 2 * 1024 * 1024,
    );

    const item = MarketItem(
      id: 'big-1',
      marketId: 'fake',
      originalUrl: 'https://example.com/big.png',
      isAnimated: false,
    );

    final display = await cache.loadForDisplay(item, playAnimated: false);
    expect(display.isLazy, isTrue);
    expect(display.file, isNull);

    // 点击隐性导入时不受 2 MB 展示阈值约束，完整落盘。
    final downloaded = await cache.downloadOriginalForImport(item);
    expect(downloaded.file.existsSync(), isTrue);
    expect(downloaded.file.lengthSync(), bigBytes.length);
  });

  test('失败不写缓存且可重试成功', () async {
    var shouldFail = true;
    final png = _pngBytes();
    final market = _FakeMemeMarket((item, cancel, maxBytes) async {
      if (shouldFail) {
        throw const MarketException(MarketErrorCode.network, '断网');
      }
      return MarketImageStream(
        stream: Stream.value(png),
        contentLength: png.length,
        contentType: 'image/png',
      );
    });
    final cache = SearchImageCache(paths: paths, market: market);
    const item = MarketItem(
      id: 'retry-1',
      marketId: 'fake',
      originalUrl: 'https://example.com/r.png',
      isAnimated: false,
    );

    await expectLater(
      cache.loadForDisplay(item, playAnimated: false),
      throwsA(isA<MarketException>()),
    );
    expect(await cache.currentCacheBytes(), 0);

    shouldFail = false;
    final ok = await cache.loadForDisplay(item, playAnimated: false);
    expect(ok.fromCache, isFalse);
    expect(ok.file, isNotNull);
    // 二次请求直接命中缓存。
    final cached = await cache.loadForDisplay(item, playAnimated: false);
    expect(cached.fromCache, isTrue);
  });

  test('动图非槽位提取静态首帧，槽位内返回原图（D-OS-10）', () async {
    final gif = _animatedGifBytes();
    final market = _FakeMemeMarket((item, cancel, maxBytes) async {
      return MarketImageStream(
        stream: Stream.value(gif),
        contentLength: gif.length,
        contentType: 'image/gif',
      );
    });
    final cache = SearchImageCache(paths: paths, market: market);
    const item = MarketItem(
      id: 'gif-1',
      marketId: 'fake',
      originalUrl: 'https://example.com/a.gif',
      isAnimated: true,
    );

    final staticResult = await cache.loadForDisplay(item, playAnimated: false);
    expect(staticResult.isAnimated, isTrue);
    expect(staticResult.staticBytes, isNotNull);
    expect(img.decodeImage(staticResult.staticBytes!), isNotNull);

    final animResult = await cache.loadForDisplay(item, playAnimated: true);
    expect(animResult.isAnimated, isTrue);
    expect(animResult.file, isNotNull);
    expect(animResult.staticBytes, isNull);
  });

  test('有缩略图 URL 时非槽位优先拉取缩略图（D-OS-10）', () async {
    final thumb = _pngBytes(width: 8, height: 8);
    final requestedUrls = <String>[];
    final market = _FakeMemeMarket((item, cancel, maxBytes) async {
      requestedUrls.add(item.originalUrl);
      return MarketImageStream(
        stream: Stream.value(thumb),
        contentLength: thumb.length,
        contentType: 'image/png',
      );
    });
    final cache = SearchImageCache(paths: paths, market: market);
    const item = MarketItem(
      id: 'thumb-1',
      marketId: 'fake',
      originalUrl: 'https://example.com/orig.gif',
      thumbnailUrl: 'https://example.com/thumb.png',
      isAnimated: true,
    );

    final res = await cache.loadForDisplay(item, playAnimated: false);
    expect(res.staticBytes, thumb);
    expect(requestedUrls, ['https://example.com/thumb.png']);
  });

  test('总量超限时清理最旧缓存文件', () async {
    var call = 0;
    final market = _FakeMemeMarket((item, cancel, maxBytes) async {
      call++;
      final bytes = Uint8List(600)..[0] = call;
      return MarketImageStream(
        stream: Stream.value(bytes),
        contentLength: bytes.length,
        contentType: 'image/png',
      );
    });
    final cache = SearchImageCache(
      paths: paths,
      market: market,
      maxCacheBytes: 1000,
    );

    for (var i = 1; i <= 3; i++) {
      await cache.loadForDisplay(
        MarketItem(
          id: 'evict-$i',
          marketId: 'fake',
          originalUrl: 'https://example.com/$i.png',
          isAnimated: false,
        ),
        playAnimated: false,
      );
      // 略微错开文件修改时间以确保确定性 LRU 顺序。
      await Future<void>.delayed(const Duration(milliseconds: 15));
    }

    expect(await cache.currentCacheBytes(), lessThanOrEqualTo(1000));
    expect(cache.cacheDirectory.existsSync(), isTrue);
    expect(generateThumbnailSync(_pngBytes()).bytes, isNotEmpty);
  });
}
