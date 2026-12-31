import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;

import '../../../core/logging/app_logger.dart';
import '../domain/meme_market.dart';
import 'market_http_client.dart';

/// 斗图啦市场适配器（FR-OS-02 / D-OS-06 / D-OS-16 / D-OS-17）。
///
/// 封装全部斗图啦站点细节：搜索地址、请求头、HTML DOM 解析与地址回退、
/// 72 条/页与末页判定、取图不带 Referer、备用主机 `doutupk.com`、列表限流
/// （≤ 1 次/秒）与内存缓存（15 分钟）、解析失败降级（R-OS-01）。
class DoutulaMarket implements MemeMarket {
  DoutulaMarket({
    MarketHttpClient? httpClient,
    Uri? primaryBaseUri,
    Uri? mirrorBaseUri,
    DateTime Function()? clock,
    this.minListRequestInterval = defaultMinListInterval,
    this.listCacheTtl = defaultListCacheTtl,
    this.maxListCacheEntries = 64,
    this.maxRetries = defaultMaxRetries,
  }) : _http = httpClient ?? MarketHttpClient(),
       _ownsHttpClient = httpClient == null,
       _primaryBaseUri = _normalizeBase(
         primaryBaseUri ?? Uri.parse(defaultHomeUrl),
       ),
       _mirrorBaseUri = _normalizeBase(
         mirrorBaseUri ?? Uri.parse(defaultMirrorUrl),
       ),
       _clock = clock ?? DateTime.now {
    _activeBaseUri = _primaryBaseUri;
  }

  static const String marketId = 'doutula';
  static const String marketDisplayName = '斗图啦';
  static const String defaultHomeUrl = 'https://www.doutula.com';
  static const String defaultMirrorUrl = 'https://www.doutupk.com';

  /// 每页条目数（斗图啦实测 72 条/页）。
  static const int pageSize = 72;

  /// 最大翻页上限（1..50，约 3600 条）。
  static const int maxPage = 50;

  /// 列表请求最小间隔：≤ 1 次/秒（D-OS-17）。
  static const Duration defaultMinListInterval = Duration(seconds: 1);

  /// 列表结果内存缓存有效期：15 分钟（D-OS-17，10–30 分钟区间）。
  static const Duration defaultListCacheTtl = Duration(minutes: 15);

  /// 网络 / 超时错误的最大重试次数（D-OS-17：10 s 超时 + 最多 2 次重试）。
  static const int defaultMaxRetries = 2;

  static final RegExp _photoIdPattern = RegExp(r'/photo/([^/?#]+)');

  final MarketHttpClient _http;
  final bool _ownsHttpClient;
  final Uri _primaryBaseUri;
  final Uri _mirrorBaseUri;
  final DateTime Function() _clock;

  /// 列表请求最小间隔（D-OS-17）。
  final Duration minListRequestInterval;

  /// 列表结果内存缓存有效期（D-OS-17）。
  final Duration listCacheTtl;

  /// 内存缓存最多条目数。
  final int maxListCacheEntries;

  /// 网络 / 超时错误的最大重试次数（D-OS-17）。
  final int maxRetries;

  late Uri _activeBaseUri;
  DateTime? _lastListRequestAt;
  Future<void> _rateLimitChain = Future<void>.value();

  /// LRU 内存缓存：key = `keyword\0page` → 缓存条目。
  final Map<String, _CachedSearchPage> _listCache = <String, _CachedSearchPage>{};

  @override
  String get id => marketId;

  @override
  String get displayName => marketDisplayName;

  @override
  Uri get homeUrl => _primaryBaseUri;

  /// 当前生效的基地址（主站或回退后的镜像站）。
  Uri get activeBaseUri => _activeBaseUri;

  @override
  Future<MarketSearchPage> search(
    String keyword, {
    int page = 1,
    MarketCancelToken? cancel,
  }) async {
    cancel?.throwIfCanceled();
    final trimmed = keyword.trim();
    final safePage = page.clamp(1, maxPage);
    final cacheKey = '$trimmed\x00$safePage';

    final cached = _readCache(cacheKey);
    if (cached != null) {
      return cached;
    }

    await _waitForRateLimit(cancel: cancel);
    cancel?.throwIfCanceled();

    // 先请求当前活跃主机；若遇主机级网络/超时/5xx 错误且存在不同备用主机，
    // 切换到备用主机（D-OS-16 / R-OS-01）。
    final attemptedBases = <Uri>[_activeBaseUri];
    if (_mirrorBaseUri != _activeBaseUri && _mirrorBaseUri != _primaryBaseUri) {
      attemptedBases.add(_mirrorBaseUri);
    } else if (_activeBaseUri != _primaryBaseUri &&
        _mirrorBaseUri != _primaryBaseUri) {
      attemptedBases.add(_primaryBaseUri);
    }

    MarketException? lastError;
    for (final base in attemptedBases) {
      try {
        final result = await _fetchSearchPageWithRetry(
          base,
          keyword: trimmed,
          page: safePage,
          cancel: cancel,
        );
        _activeBaseUri = base;
        _writeCache(cacheKey, result);
        return result;
      } on MarketException catch (error) {
        if (error.code == MarketErrorCode.cancelled) {
          rethrow;
        }
        lastError = error;
        if (!_shouldFallbackToMirror(error)) {
          rethrow;
        }
      }
    }
    throw lastError ??
        const MarketException(MarketErrorCode.unknown, '搜索请求失败');
  }

  @override
  Future<MarketImageStream> fetchImage(
    MarketItem item, {
    MarketCancelToken? cancel,
    bool allowReferer = false,
    int? maxBytes,
  }) async {
    cancel?.throwIfCanceled();
    // 构造主图与可选备用图地址列表（取图默认不带 Referer，实测无防盗链）。
    final candidateUris = <Uri>[
      Uri.parse(item.originalUrl),
      if (item.backupUrl != null &&
          item.backupUrl!.isNotEmpty &&
          item.backupUrl != item.originalUrl)
        Uri.parse(item.backupUrl!),
    ];
    final referer = allowReferer ? _refererForActiveBase() : null;

    MarketException? lastError;
    for (final uri in candidateUris) {
      for (var attempt = 0; attempt <= maxRetries; attempt++) {
        cancel?.throwIfCanceled();
        try {
          final response = await _http.getStream(
            uri,
            referer: referer,
            cancel: cancel,
            maxBytes: maxBytes,
          );
          return MarketImageStream(
            stream: response.stream,
            contentLength: response.contentLength,
            contentType: response.contentType,
            cancel: response.onCancel,
          );
        } on MarketException catch (error) {
          if (error.code == MarketErrorCode.cancelled ||
              error.code == MarketErrorCode.tooLarge) {
            rethrow;
          }
          lastError = error;
          if (!_isRetryableImageError(error) || attempt >= maxRetries) {
            break;
          }
        }
      }
    }
    throw lastError ??
        const MarketException(MarketErrorCode.unknown, '下载图片失败');
  }

  @override
  Future<void> dispose() async {
    _listCache.clear();
    if (_ownsHttpClient) {
      await _http.close();
    }
  }

  /// 解析斗图啦搜索结果 HTML；公开以便单元测试直接喂入 fixture HTML。
  MarketSearchPage parseSearchHtml(String html, {required int page}) {
    final document = html_parser.parse(html);
    final container =
        document.querySelector('div.random_picture') ??
        document.querySelector('div.search-result');

    if (container == null) {
      // 容器缺失：站点结构变化或返回了非结果页（如 404 / 风控页）→ parseFailed。
      AppLogger.warning('斗图啦搜索结果页结构异常：缺少 .random_picture / .search-result 容器');
      throw const MarketException(
        MarketErrorCode.parseFailed,
        '搜索结果页面结构异常',
      );
    }

    final anchors = container.querySelectorAll('a[href]');
    if (anchors.isEmpty) {
      // 容器存在但无条目：合法空结果。
      return const MarketSearchPage(items: <MarketItem>[], hasMore: false);
    }

    final items = <MarketItem>[];
    for (final anchor in anchors) {
      final item = _parseAnchor(anchor);
      if (item != null) {
        items.add(item);
      }
    }

    if (items.isEmpty) {
      // 容器内有链接但一条有效表情都没解析出来 → 结构变更降级。
      AppLogger.warning('斗图啦搜索结果解析失败：命中 ${anchors.length} 个链接但无有效条目');
      throw const MarketException(
        MarketErrorCode.parseFailed,
        '搜索结果条目解析失败',
      );
    }

    final hasRelNext = _hasNextPageLink(document);
    final hasMore = page < maxPage && hasRelNext && items.length >= pageSize;
    return MarketSearchPage(
      items: List<MarketItem>.unmodifiable(items),
      hasMore: hasMore,
      nextPage: hasMore ? page + 1 : null,
    );
  }

  Future<MarketSearchPage> _fetchSearchPageWithRetry(
    Uri base, {
    required String keyword,
    required int page,
    required MarketCancelToken? cancel,
  }) async {
    final uri = _buildSearchUri(base, keyword: keyword, page: page);
    final referer = _refererFor(base);
    for (var attempt = 0; attempt <= maxRetries; attempt++) {
      cancel?.throwIfCanceled();
      try {
        _lastListRequestAt = _clock();
        final response = await _http.getBytes(
          uri,
          referer: referer,
          cancel: cancel,
        );
        return parseSearchHtml(response.decodeUtf8(), page: page);
      } on MarketException catch (error) {
        if (error.code == MarketErrorCode.cancelled ||
            error.code == MarketErrorCode.parseFailed ||
            error.code == MarketErrorCode.notFound) {
          rethrow;
        }
        if (!_isRetryableNetworkError(error) || attempt >= maxRetries) {
          rethrow;
        }
        await _waitBackoff(attempt, cancel: cancel);
      }
    }
    throw const MarketException(MarketErrorCode.unknown, '搜索请求失败');
  }

  MarketItem? _parseAnchor(dom.Element anchor) {
    final img =
        anchor.querySelector('img.img-responsive.image_dtb') ??
        anchor.querySelector('img');
    if (img == null) {
      return null;
    }

    // 图片地址优先级：src → data-original → data-backup（实测站点由 data-original 改至 src）。
    final rawSrc = _nonEmpty(img.attributes['src']);
    final rawDataOriginal = _nonEmpty(img.attributes['data-original']);
    final rawDataBackup = _nonEmpty(img.attributes['data-backup']);

    final originalUrl = _resolveHttpUrl(
      rawSrc ?? rawDataOriginal ?? rawDataBackup,
      _activeBaseUri,
    );
    if (originalUrl == null) {
      return null;
    }

    final resolvedBackup = _resolveHttpUrl(rawDataBackup, _activeBaseUri);
    final backupUrl =
        resolvedBackup != null && resolvedBackup != originalUrl
        ? resolvedBackup.toString()
        : null;

    final rawHref = _nonEmpty(anchor.attributes['href']);
    final detailUri = _resolveHttpUrl(rawHref, _activeBaseUri);

    final id = _extractPhotoId(rawHref) ?? originalUrl.toString();
    final rawTitle = _nonEmpty(img.attributes['alt']);

    final hasGifBadge = anchor.querySelector('img.gif') != null;
    final isGifUrl = _hasGifExtension(originalUrl);
    final isAnimated = hasGifBadge || isGifUrl;

    return MarketItem(
      id: id,
      marketId: marketId,
      originalUrl: originalUrl.toString(),
      backupUrl: backupUrl,
      title: rawTitle,
      thumbnailUrl: null,
      isAnimated: isAnimated,
      detailUrl: detailUri?.toString(),
    );
  }

  static String? _extractPhotoId(String? href) {
    if (href == null || href.isEmpty) {
      return null;
    }
    final match = _photoIdPattern.firstMatch(href);
    return match?.group(1);
  }

  static bool _hasGifExtension(Uri uri) {
    final lowerPath = uri.path.toLowerCase();
    return lowerPath.endsWith('.gif');
  }

  static bool _hasNextPageLink(dom.Document document) {
    for (final anchor in document.querySelectorAll('a[rel]')) {
      final rel = anchor.attributes['rel'];
      if (rel == null) {
        continue;
      }
      final tokens = rel.trim().toLowerCase().split(RegExp(r'\s+'));
      if (tokens.contains('next')) {
        return true;
      }
    }
    return false;
  }

  static Uri? _resolveHttpUrl(String? raw, Uri base) {
    final trimmed = _nonEmpty(raw);
    if (trimmed == null) {
      return null;
    }
    final Uri? parsed;
    try {
      parsed = Uri.parse(trimmed);
    } on FormatException {
      return null;
    }
    final resolved = base.resolveUri(parsed);
    if (resolved.scheme != 'http' && resolved.scheme != 'https') {
      return null;
    }
    return resolved;
  }

  static String? _nonEmpty(String? value) {
    if (value == null) {
      return null;
    }
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  Uri _buildSearchUri(Uri base, {required String keyword, required int page}) {
    return base.replace(
      path: '/search',
      queryParameters: <String, String>{
        'type': 'photo',
        'more': '1',
        'keyword': keyword,
        'page': '$page',
      },
    );
  }

  String _refererFor(Uri base) => base.replace(path: '/').toString();

  String _refererForActiveBase() => _refererFor(_activeBaseUri);

  static Uri _normalizeBase(Uri uri) {
    final text = uri.toString();
    return Uri.parse(text.endsWith('/') ? text.substring(0, text.length - 1) : text);
  }

  bool _shouldFallbackToMirror(MarketException error) {
    return error.code == MarketErrorCode.network ||
        error.code == MarketErrorCode.timeout ||
        (error.code == MarketErrorCode.httpStatus &&
            (error.statusCode ?? 0) >= 500);
  }

  bool _isRetryableNetworkError(MarketException error) {
    return error.code == MarketErrorCode.network ||
        error.code == MarketErrorCode.timeout ||
        (error.code == MarketErrorCode.httpStatus &&
            (error.statusCode ?? 0) >= 500);
  }

  bool _isRetryableImageError(MarketException error) {
    return error.code == MarketErrorCode.network ||
        error.code == MarketErrorCode.timeout ||
        (error.code == MarketErrorCode.httpStatus &&
            (error.statusCode ?? 0) >= 500);
  }

  Future<void> _waitForRateLimit({required MarketCancelToken? cancel}) {
    if (minListRequestInterval <= Duration.zero) {
      return Future<void>.value();
    }
    final previous = _rateLimitChain;
    final completer = Completer<void>();
    _rateLimitChain = previous.then((_) => completer.future);
    return previous.then((_) async {
      try {
        cancel?.throwIfCanceled();
        final last = _lastListRequestAt;
        if (last != null) {
          final elapsed = _clock().difference(last);
          final remaining = minListRequestInterval - elapsed;
          if (remaining > Duration.zero) {
            await _delayCancelable(remaining, cancel: cancel);
          }
        }
      } finally {
        completer.complete();
      }
    });
  }

  Future<void> _waitBackoff(int attempt, {required MarketCancelToken? cancel}) {
    final ms = (150 * (attempt + 1)).clamp(150, 600);
    return _delayCancelable(Duration(milliseconds: ms), cancel: cancel);
  }

  Future<void> _delayCancelable(
    Duration duration, {
    required MarketCancelToken? cancel,
  }) async {
    cancel?.throwIfCanceled();
    final completer = Completer<void>();
    final timer = Timer(duration, () {
      if (!completer.isCompleted) {
        completer.complete();
      }
    });
    final removeListener = cancel?.onCancel(() {
      if (!completer.isCompleted) {
        completer.completeError(
          const MarketException(MarketErrorCode.cancelled, '请求已取消'),
        );
      }
    });
    try {
      await completer.future;
    } finally {
      timer.cancel();
      removeListener?.call();
    }
  }

  MarketSearchPage? _readCache(String key) {
    final entry = _listCache.remove(key);
    if (entry == null) {
      return null;
    }
    if (_clock().difference(entry.storedAt) > listCacheTtl) {
      return null;
    }
    _listCache[key] = entry;
    return entry.page;
  }

  void _writeCache(String key, MarketSearchPage page) {
    _listCache.remove(key);
    _listCache[key] = _CachedSearchPage(storedAt: _clock(), page: page);
    while (_listCache.length > maxListCacheEntries) {
      _listCache.remove(_listCache.keys.first);
    }
  }
}

class _CachedSearchPage {
  const _CachedSearchPage({required this.storedAt, required this.page});

  final DateTime storedAt;
  final MarketSearchPage page;
}

/// 默认启用的斗图啦市场实例（可由测试 override）。
final memeMarketProvider = Provider<MemeMarket>((ref) {
  final market = DoutulaMarket();
  ref.onDispose(() => unawaited(market.dispose()));
  return market;
});
