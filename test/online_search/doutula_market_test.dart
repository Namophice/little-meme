import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/features/online_search/data/doutula_market.dart';
import 'package:little_meme/features/online_search/data/market_http_client.dart';
import 'package:little_meme/features/online_search/domain/meme_market.dart';

/// 生成含指定条目数的斗图啦搜索页 HTML fixture。
String _buildDoutulaHtml({
  required List<String> anchorHtmlList,
  bool includeContainer = true,
  bool includeRelNext = false,
  bool includeSearchResultOnly = false,
}) {
  final anchors = anchorHtmlList.join('\n');
  final pagination = includeRelNext
      ? '<ul class="pagination"><li><a class="page-link" href="?page=2" rel="next">›</a></li></ul>'
      : '<ul class="pagination"></ul>';
  final body = !includeContainer
      ? '<div class="list-group-item miss-box"><h1>这个页面找不到了</h1></div>'
      : includeSearchResultOnly
      ? '<div class="search-result list-group-item">$anchors</div>'
      : '<div class="search-result list-group-item">'
            '<div class="pic-content text-center">'
            '<div class="random_picture">$anchors</div>'
            '</div></div>';
  return '''
<!DOCTYPE html>
<html lang="zh-CN">
<body>
  <div class="list-group">$body</div>
  <div class="text-center">$pagination</div>
</body>
</html>
''';
}

String _anchor({
  required String href,
  String? src,
  String? dataOriginal,
  String? dataBackup,
  String? alt,
  bool gifBadge = false,
}) {
  final attrs = <String>[
    if (src != null) 'src="$src"',
    if (dataOriginal != null) 'data-original="$dataOriginal"',
    if (dataBackup != null) 'data-backup="$dataBackup"',
    if (alt != null) 'alt="$alt"',
    'class="img-responsive image_dtb"',
  ].join(' ');
  final badge = gifBadge ? '<img class="gif" src="//static.doutupk.com/img/gif.png">' : '';
  return '<a class="col-xs-6 col-md-2" href="$href">$badge<img $attrs></a>';
}

/// 启动本地 HTTP 服务器用于测试斗图啦适配器。
Future<HttpServer> _startServer(
  Future<void> Function(HttpRequest request) handler,
) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  server.listen((request) async {
    try {
      await handler(request);
    } catch (_) {
      try {
        request.response.statusCode = HttpStatus.internalServerError;
        await request.response.close();
      } catch (_) {}
    }
  });
  return server;
}

void main() {
  group('DoutulaMarket HTML 解析', () {
    test('解析 72 条结果、地址回退链、gif 角标、标题与 /photo/ 唯一 id', () {
      final market = DoutulaMarket(
        minListRequestInterval: Duration.zero,
      );
      addTearDown(market.dispose);

      final anchors = <String>[
        // 1: 标准 src + data-backup，jpg 静态图
        _anchor(
          href: 'https://www.doutula.com/photo/1001',
          src: 'https://img.doutupk.com/a/1.jpg',
          dataBackup: 'https://img.doutupk.com/a/1_bak.jpg',
          alt: '猫猫一',
        ),
        // 2: 无 src，回退 data-original，且带 gif 角标
        _anchor(
          href: '/photo/1002',
          dataOriginal: '//img.doutupk.com/a/2.png',
          dataBackup: '//img.doutupk.com/a/2_bak.png',
          alt: '猫猫二',
          gifBadge: true,
        ),
        // 3: 无 src 与 data-original，回退 data-backup，URL 后缀 .gif
        _anchor(
          href: '',
          dataBackup: 'https://img.doutupk.com/a/3.gif?sign=1',
          alt: '',
        ),
        // 补足至 72 条
        for (var i = 4; i <= 72; i++)
          _anchor(
            href: 'https://www.doutula.com/photo/$i',
            src: 'https://img.doutupk.com/a/$i.jpg',
            alt: '表情$i',
          ),
      ];

      final page = market.parseSearchHtml(
        _buildDoutulaHtml(anchorHtmlList: anchors, includeRelNext: true),
        page: 1,
      );

      expect(page.items, hasLength(72));
      expect(page.hasMore, isTrue);
      expect(page.nextPage, 2);

      expect(page.items[0].id, '1001');
      expect(page.items[0].title, '猫猫一');
      expect(page.items[0].originalUrl, 'https://img.doutupk.com/a/1.jpg');
      expect(page.items[0].backupUrl, 'https://img.doutupk.com/a/1_bak.jpg');
      expect(page.items[0].isAnimated, isFalse);
      expect(page.items[0].thumbnailUrl, isNull);

      expect(page.items[1].id, '1002');
      expect(page.items[1].title, '猫猫二');
      expect(page.items[1].originalUrl, 'https://img.doutupk.com/a/2.png');
      expect(page.items[1].backupUrl, 'https://img.doutupk.com/a/2_bak.png');
      expect(page.items[1].isAnimated, isTrue);

      // 缺失 /photo/ 与空 alt：id 退化为原图 URL，title 为 null，.gif?sign=1 判动图
      expect(page.items[2].id, 'https://img.doutupk.com/a/3.gif?sign=1');
      expect(page.items[2].title, isNull);
      expect(page.items[2].originalUrl, 'https://img.doutupk.com/a/3.gif?sign=1');
      expect(page.items[2].backupUrl, isNull);
      expect(page.items[2].isAnimated, isTrue);
    });

    test('末页判定：缺 rel=next 或条目 < 72 或达第 50 页时 hasMore 为 false', () {
      final market = DoutulaMarket(minListRequestInterval: Duration.zero);
      addTearDown(market.dispose);

      final full72 = [
        for (var i = 1; i <= 72; i++)
          _anchor(
            href: 'https://www.doutula.com/photo/$i',
            src: 'https://img.doutupk.com/$i.jpg',
            alt: 'e$i',
          ),
      ];

      // 72 条但缺 rel="next"
      final noNext = market.parseSearchHtml(
        _buildDoutulaHtml(anchorHtmlList: full72, includeRelNext: false),
        page: 1,
      );
      expect(noNext.hasMore, isFalse);
      expect(noNext.nextPage, isNull);

      // 有 rel="next" 但条目 < 72
      final partial = market.parseSearchHtml(
        _buildDoutulaHtml(
          anchorHtmlList: full72.take(71).toList(),
          includeRelNext: true,
        ),
        page: 1,
      );
      expect(partial.hasMore, isFalse);
      expect(partial.nextPage, isNull);

      // 第 50 页即使满 72 条且有 rel="next" 也停止
      final capped = market.parseSearchHtml(
        _buildDoutulaHtml(anchorHtmlList: full72, includeRelNext: true),
        page: 50,
      );
      expect(capped.hasMore, isFalse);
      expect(capped.nextPage, isNull);
    });

    test('空结果页（有 .random_picture 但无条目）返回空列表而非 parseFailed', () {
      final market = DoutulaMarket(minListRequestInterval: Duration.zero);
      addTearDown(market.dispose);

      final page = market.parseSearchHtml(
        _buildDoutulaHtml(anchorHtmlList: const []),
        page: 1,
      );
      expect(page.items, isEmpty);
      expect(page.hasMore, isFalse);
      expect(page.nextPage, isNull);
    });

    test('结构异常或字段缺失时降级为 parseFailed（R-OS-01）', () {
      final market = DoutulaMarket(minListRequestInterval: Duration.zero);
      addTearDown(market.dispose);

      // 1) 缺少容器（如 404 / 改版页）
      expect(
        () => market.parseSearchHtml(
          _buildDoutulaHtml(anchorHtmlList: const [], includeContainer: false),
          page: 1,
        ),
        throwsA(
          isA<MarketException>().having(
            (e) => e.code,
            'code',
            MarketErrorCode.parseFailed,
          ),
        ),
      );

      // 2) 容器内有链接但无有效图片地址
      expect(
        () => market.parseSearchHtml(
          _buildDoutulaHtml(
            anchorHtmlList: const ['<a href="/photo/1"><img class="image_dtb"></a>'],
          ),
          page: 1,
        ),
        throwsA(
          isA<MarketException>().having(
            (e) => e.code,
            'code',
            MarketErrorCode.parseFailed,
          ),
        ),
      );
    });
  });

  group('DoutulaMarket HTTP 行为', () {
    test('搜索请求带 UA / Accept-Language / Referer，取图不带 Referer 且支持备用图', () async {
      final searchHeaders = <String, String?>{};
      final imageRefererHeaders = <String?>[];
      var failPrimaryImage = true;
      late HttpServer server;
      server = await _startServer((request) async {
        final path = request.uri.path;
        if (path == '/search') {
          searchHeaders['ua'] = request.headers.value(HttpHeaders.userAgentHeader);
          searchHeaders['lang'] = request.headers.value(
            HttpHeaders.acceptLanguageHeader,
          );
          searchHeaders['referer'] = request.headers.value(
            HttpHeaders.refererHeader,
          );
          searchHeaders['keyword'] = request.uri.queryParameters['keyword'];
          searchHeaders['page'] = request.uri.queryParameters['page'];
          final base = 'http://127.0.0.1:${server.port}';
          request.response.statusCode = HttpStatus.ok;
          request.response.headers.contentType = ContentType.html;
          request.response.write(
            _buildDoutulaHtml(
              anchorHtmlList: [
                _anchor(
                  href: '$base/photo/77',
                  src: '$base/img/primary.jpg',
                  dataBackup: '$base/img/backup.jpg',
                  alt: '测试表情',
                ),
              ],
            ),
          );
          await request.response.close();
          return;
        }
        if (path == '/img/primary.jpg') {
          imageRefererHeaders.add(
            request.headers.value(HttpHeaders.refererHeader),
          );
          if (failPrimaryImage) {
            request.response.statusCode = HttpStatus.internalServerError;
            await request.response.close();
            return;
          }
          request.response.statusCode = HttpStatus.ok;
          request.response.add([1, 2, 3]);
          await request.response.close();
          return;
        }
        if (path == '/img/backup.jpg') {
          imageRefererHeaders.add(
            request.headers.value(HttpHeaders.refererHeader),
          );
          request.response.statusCode = HttpStatus.ok;
          request.response.add([9, 8, 7]);
          await request.response.close();
          return;
        }
        request.response.statusCode = HttpStatus.notFound;
        await request.response.close();
      });
      addTearDown(() => server.close(force: true));

      final baseUri = Uri.parse('http://127.0.0.1:${server.port}');
      final httpClient = MarketHttpClient(readTimeout: const Duration(seconds: 2));
      final market = DoutulaMarket(
        httpClient: httpClient,
        primaryBaseUri: baseUri,
        mirrorBaseUri: baseUri,
        minListRequestInterval: Duration.zero,
      );
      addTearDown(() async {
        await market.dispose();
        await httpClient.close();
      });

      final page = await market.search('猫猫', page: 1);
      expect(page.items, hasLength(1));
      expect(searchHeaders['keyword'], '猫猫');
      expect(searchHeaders['page'], '1');
      expect(searchHeaders['ua'], contains('Mozilla/5.0'));
      expect(searchHeaders['lang'], contains('zh-CN'));
      expect(searchHeaders['referer'], '$baseUri/');

      // 主图 500 后自动重试并回退到 data-backup，且请求不带 Referer。
      final stream = await market.fetchImage(page.items.single);
      final bytes = await stream.stream.expand((c) => c).toList();
      expect(bytes, [9, 8, 7]);
      expect(imageRefererHeaders, isNotEmpty);
      expect(imageRefererHeaders.every((r) => r == null), isTrue);

      // 主图恢复后直接拉取主图字节。
      failPrimaryImage = false;
      final okStream = await market.fetchImage(page.items.single);
      final okBytes = await okStream.stream.expand((c) => c).toList();
      expect(okBytes, [1, 2, 3]);
    });

    test('主站 503 时自动切换备用主机 doutupk 并沿用（AC-OS-02 / R-OS-01）', () async {
      late HttpServer primaryServer;
      late HttpServer mirrorServer;
      primaryServer = await _startServer((request) async {
        request.response.statusCode = HttpStatus.serviceUnavailable;
        await request.response.close();
      });
      mirrorServer = await _startServer((request) async {
        final base = 'http://127.0.0.1:${mirrorServer.port}';
        request.response.statusCode = HttpStatus.ok;
        request.response.write(
          _buildDoutulaHtml(
            anchorHtmlList: [
              _anchor(
                href: '$base/photo/99',
                src: '$base/img/99.jpg',
                alt: '镜像表情',
              ),
            ],
          ),
        );
        await request.response.close();
      });
      addTearDown(() async {
        await primaryServer.close(force: true);
        await mirrorServer.close(force: true);
      });

      final primaryUri = Uri.parse('http://127.0.0.1:${primaryServer.port}');
      final mirrorUri = Uri.parse('http://127.0.0.1:${mirrorServer.port}');
      final market = DoutulaMarket(
        primaryBaseUri: primaryUri,
        mirrorBaseUri: mirrorUri,
        minListRequestInterval: Duration.zero,
        maxRetries: 0,
      );
      addTearDown(market.dispose);

      final result = await market.search('测试', page: 1);
      expect(result.items, hasLength(1));
      expect(result.items.single.id, '99');
      expect(market.activeBaseUri, mirrorUri);
    });

    test('列表结果内存缓存命中与过期后重拉', () async {
      var now = DateTime.utc(2026, 12, 31, 12, 0, 0);
      var requestCount = 0;
      late HttpServer server;
      server = await _startServer((request) async {
        requestCount++;
        final base = 'http://127.0.0.1:${server.port}';
        request.response.statusCode = HttpStatus.ok;
        request.response.write(
          _buildDoutulaHtml(
            anchorHtmlList: [
              _anchor(
                href: '$base/photo/$requestCount',
                src: '$base/img/$requestCount.jpg',
              ),
            ],
          ),
        );
        await request.response.close();
      });
      addTearDown(() => server.close(force: true));

      final baseUri = Uri.parse('http://127.0.0.1:${server.port}');
      final market = DoutulaMarket(
        primaryBaseUri: baseUri,
        mirrorBaseUri: baseUri,
        clock: () => now,
        minListRequestInterval: Duration.zero,
        listCacheTtl: const Duration(minutes: 15),
      );
      addTearDown(market.dispose);

      final first = await market.search('猫', page: 1);
      final second = await market.search('猫', page: 1);
      expect(requestCount, 1);
      expect(first.items.single.id, '1');
      expect(second.items.single.id, '1');

      // 推进 16 分钟后缓存过期，重新请求。
      now = now.add(const Duration(minutes: 16));
      final third = await market.search('猫', page: 1);
      expect(requestCount, 2);
      expect(third.items.single.id, '2');
    });

    test('非 2xx（404）映射为 notFound，超时映射为 timeout', () async {
      final notFoundServer = await _startServer((request) async {
        request.response.statusCode = HttpStatus.notFound;
        await request.response.close();
      });
      final slowServer = await _startServer((request) async {
        await Future<void>.delayed(const Duration(milliseconds: 300));
        request.response.statusCode = HttpStatus.ok;
        request.response.write('<html></html>');
        await request.response.close();
      });
      addTearDown(() async {
        await notFoundServer.close(force: true);
        await slowServer.close(force: true);
      });

      final nfUri = Uri.parse('http://127.0.0.1:${notFoundServer.port}');
      final nfMarket = DoutulaMarket(
        primaryBaseUri: nfUri,
        mirrorBaseUri: nfUri,
        minListRequestInterval: Duration.zero,
        maxRetries: 0,
      );
      addTearDown(nfMarket.dispose);
      await expectLater(
        nfMarket.search('x', page: 1),
        throwsA(
          isA<MarketException>().having(
            (e) => e.code,
            'code',
            MarketErrorCode.notFound,
          ),
        ),
      );

      final slowUri = Uri.parse('http://127.0.0.1:${slowServer.port}');
      final slowHttp = MarketHttpClient(
        connectTimeout: const Duration(milliseconds: 50),
        readTimeout: const Duration(milliseconds: 50),
      );
      final slowMarket = DoutulaMarket(
        httpClient: slowHttp,
        primaryBaseUri: slowUri,
        mirrorBaseUri: slowUri,
        minListRequestInterval: Duration.zero,
        maxRetries: 0,
      );
      addTearDown(() async {
        await slowMarket.dispose();
        await slowHttp.close();
      });
      await expectLater(
        slowMarket.search('y', page: 1),
        throwsA(
          isA<MarketException>().having(
            (e) => e.code,
            'code',
            MarketErrorCode.timeout,
          ),
        ),
      );
    });

    test('列表请求限流（≤ 1 次/秒）', () async {
      final requestTimes = <DateTime>[];
      late HttpServer server;
      server = await _startServer((request) async {
        requestTimes.add(DateTime.now());
        final base = 'http://127.0.0.1:${server.port}';
        request.response.statusCode = HttpStatus.ok;
        request.response.write(
          _buildDoutulaHtml(
            anchorHtmlList: [
              _anchor(
                href: '$base/photo/${requestTimes.length}',
                src: '$base/img/${requestTimes.length}.jpg',
              ),
            ],
          ),
        );
        await request.response.close();
      });
      addTearDown(() => server.close(force: true));

      final baseUri = Uri.parse('http://127.0.0.1:${server.port}');
      final market = DoutulaMarket(
        primaryBaseUri: baseUri,
        mirrorBaseUri: baseUri,
        minListRequestInterval: const Duration(milliseconds: 120),
      );
      addTearDown(market.dispose);

      await market.search('猫A', page: 1);
      await market.search('猫B', page: 1);
      expect(requestTimes, hasLength(2));
      expect(
        requestTimes[1].difference(requestTimes[0]).inMilliseconds,
        greaterThanOrEqualTo(100),
      );
    });
  });
}
