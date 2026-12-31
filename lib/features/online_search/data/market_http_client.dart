import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../domain/meme_market.dart';

/// 市场 HTTP 文本响应。
class MarketHttpResponse {
  const MarketHttpResponse({
    required this.statusCode,
    required this.body,
    required this.effectiveUri,
    this.contentType,
    this.contentLength,
  });

  final int statusCode;
  final Uint8List body;
  final Uri effectiveUri;
  final String? contentType;
  final int? contentLength;

  String decodeUtf8() => utf8.decode(body, allowMalformed: true);
}

/// 市场 HTTP 流式响应（原图下载用）。
class MarketHttpStreamResponse {
  const MarketHttpStreamResponse({
    required this.statusCode,
    required this.stream,
    required this.effectiveUri,
    this.contentType,
    this.contentLength,
    this.onCancel,
  });

  final int statusCode;
  final Stream<List<int>> stream;
  final Uri effectiveUri;
  final String? contentType;
  final int? contentLength;
  final Future<void> Function()? onCancel;
}

/// 基于 `dart:io` `HttpClient` 的轻量传输层（D-OS-13，与 `webdav_client.dart` 同款，
/// 不引入 `http` 包）。
///
/// 职责：浏览器 UA / Accept-Language / 可选 Referer 头、连接与读取超时、gzip 自动
/// 解压、状态码 → [MarketErrorCode] 映射、响应体大小上限与取消。
class MarketHttpClient {
  MarketHttpClient({
    HttpClient? httpClient,
    this.connectTimeout = defaultTimeout,
    this.readTimeout = defaultTimeout,
    this.userAgent = defaultUserAgent,
    this.acceptLanguage = defaultAcceptLanguage,
  }) : _http =
           httpClient ??
           (HttpClient()
             ..connectionTimeout = connectTimeout
             ..autoUncompress = true);

  /// 默认连接与读取超时：10 s（D-OS-17）。
  static const Duration defaultTimeout = Duration(seconds: 10);

  /// 桌面 / 移动浏览器 UA，降低被站点简单拦截的概率。
  static const String defaultUserAgent =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) '
      'AppleWebKit/537.36 (KHTML, like Gecko) '
      'Chrome/131.0.0.0 Safari/537.36';

  static const String defaultAcceptLanguage = 'zh-CN,zh;q=0.9';

  /// 搜索页 HTML 响应默认上限（4 MB）。
  static const int defaultMaxHtmlBytes = 4 * 1024 * 1024;

  final HttpClient _http;
  final Duration connectTimeout;
  final Duration readTimeout;
  final String userAgent;
  final String acceptLanguage;

  bool _closed = false;

  /// 发起 GET 请求并读取完整响应字节（受 [maxBytes] 上限约束）。
  Future<MarketHttpResponse> getBytes(
    Uri uri, {
    String? referer,
    Duration? timeout,
    int maxBytes = defaultMaxHtmlBytes,
    MarketCancelToken? cancel,
  }) async {
    cancel?.throwIfCanceled();
    final limit = timeout ?? readTimeout;
    final request = await _openRequest(
      uri,
      referer: referer,
      timeout: limit,
      cancel: cancel,
    );
    HttpClientResponse? response;
    final removeCancel = _bindCancel(request, response: () => response, cancel: cancel);
    try {
      response = await request.close().timeout(limit);
      cancel?.throwIfCanceled();
      _checkStatusCode(response.statusCode, uri);
      final length = response.contentLength >= 0 ? response.contentLength : null;
      if (length != null && length > maxBytes) {
        throw MarketException(
          MarketErrorCode.tooLarge,
          '响应体超过上限（$length > $maxBytes）',
        );
      }
      final builder = BytesBuilder(copy: false);
      await for (final chunk in response.timeout(limit)) {
        cancel?.throwIfCanceled();
        builder.add(chunk);
        if (builder.length > maxBytes) {
          request.abort();
          throw MarketException(
            MarketErrorCode.tooLarge,
            '响应体超过上限（$maxBytes 字节）',
          );
        }
      }
      return MarketHttpResponse(
        statusCode: response.statusCode,
        body: builder.takeBytes(),
        effectiveUri: uri,
        contentType: response.headers.contentType?.mimeType,
        contentLength: length,
      );
    } catch (error) {
      throw _mapError(error);
    } finally {
      removeCancel();
    }
  }

  /// 发起流式 GET 请求；用于原图下载。
  Future<MarketHttpStreamResponse> getStream(
    Uri uri, {
    String? referer,
    Duration? timeout,
    int? maxBytes,
    MarketCancelToken? cancel,
  }) async {
    cancel?.throwIfCanceled();
    final limit = timeout ?? readTimeout;
    final request = await _openRequest(
      uri,
      referer: referer,
      timeout: limit,
      cancel: cancel,
    );
    HttpClientResponse? response;
    var aborted = false;
    Future<void> abortRequest() async {
      if (aborted) {
        return;
      }
      aborted = true;
      try {
        request.abort();
      } catch (_) {}
    }

    final removeCancel = _bindCancel(
      request,
      response: () => response,
      cancel: cancel,
    );
    try {
      response = await request.close().timeout(limit);
      cancel?.throwIfCanceled();
      _checkStatusCode(response.statusCode, uri);
      final length = response.contentLength >= 0 ? response.contentLength : null;
      if (maxBytes != null && length != null && length > maxBytes) {
        await abortRequest();
        throw MarketException(
          MarketErrorCode.tooLarge,
          '图片超过上限（$length > $maxBytes）',
        );
      }

      var received = 0;
      late final StreamController<List<int>> controller;
      StreamSubscription<List<int>>? sub;
      controller = StreamController<List<int>>(
        onListen: () {
          sub = response!
              .timeout(limit)
              .listen(
                (chunk) {
                  if (cancel?.isCanceled ?? false) {
                    controller.addError(
                      const MarketException(MarketErrorCode.cancelled, '请求已取消'),
                    );
                    unawaited(abortRequest());
                    unawaited(sub?.cancel());
                    unawaited(controller.close());
                    return;
                  }
                  received += chunk.length;
                  if (maxBytes != null && received > maxBytes) {
                    controller.addError(
                      MarketException(
                        MarketErrorCode.tooLarge,
                        '图片超过上限（$maxBytes 字节）',
                      ),
                    );
                    unawaited(abortRequest());
                    unawaited(sub?.cancel());
                    unawaited(controller.close());
                    return;
                  }
                  controller.add(chunk);
                },
                onError: (Object error, StackTrace stackTrace) {
                  controller.addError(_mapError(error), stackTrace);
                },
                onDone: () {
                  removeCancel();
                  unawaited(controller.close());
                },
                cancelOnError: true,
              );
        },
        onPause: () => sub?.pause(),
        onResume: () => sub?.resume(),
        onCancel: () async {
          removeCancel();
          await sub?.cancel();
          await abortRequest();
        },
      );

      return MarketHttpStreamResponse(
        statusCode: response.statusCode,
        stream: controller.stream,
        effectiveUri: uri,
        contentType: response.headers.contentType?.mimeType,
        contentLength: length,
        onCancel: () async {
          removeCancel();
          await sub?.cancel();
          await abortRequest();
        },
      );
    } catch (error) {
      removeCancel();
      throw _mapError(error);
    }
  }

  Future<void> close() async {
    if (_closed) {
      return;
    }
    _closed = true;
    _http.close(force: true);
  }

  Future<HttpClientRequest> _openRequest(
    Uri uri, {
    required String? referer,
    required Duration timeout,
    required MarketCancelToken? cancel,
  }) async {
    try {
      final request = await _http.getUrl(uri).timeout(timeout);
      if (cancel?.isCanceled ?? false) {
        request.abort();
        throw const MarketException(MarketErrorCode.cancelled, '请求已取消');
      }
      request.headers.set(HttpHeaders.userAgentHeader, userAgent);
      request.headers.set(HttpHeaders.acceptLanguageHeader, acceptLanguage);
      request.headers.set(HttpHeaders.acceptHeader, '*/*');
      if (referer != null && referer.isNotEmpty) {
        request.headers.set(HttpHeaders.refererHeader, referer);
      }
      return request;
    } catch (error) {
      throw _mapError(error);
    }
  }

  void Function() _bindCancel(
    HttpClientRequest request, {
    required HttpClientResponse? Function() response,
    required MarketCancelToken? cancel,
  }) {
    if (cancel == null) {
      return () {};
    }
    return cancel.onCancel(() {
      try {
        request.abort();
      } catch (_) {}
    });
  }

  void _checkStatusCode(int statusCode, Uri uri) {
    if (statusCode >= 200 && statusCode < 300) {
      return;
    }
    if (statusCode == HttpStatus.notFound) {
      throw MarketException(
        MarketErrorCode.notFound,
        '目标不存在（HTTP $statusCode）：$uri',
        statusCode: statusCode,
      );
    }
    throw MarketException(
      MarketErrorCode.httpStatus,
      '请求失败（HTTP $statusCode）：$uri',
      statusCode: statusCode,
    );
  }

  MarketException _mapError(Object error) {
    if (error is MarketException) {
      return error;
    }
    if (error is TimeoutException) {
      return const MarketException(MarketErrorCode.timeout, '请求超时');
    }
    if (error is SocketException || error is HttpException) {
      return MarketException(MarketErrorCode.network, '网络错误：$error');
    }
    return MarketException(MarketErrorCode.unknown, '未知网络错误：$error');
  }
}
