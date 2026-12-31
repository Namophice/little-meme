import 'dart:async';

/// 市场请求取消令牌（协作式取消，语义对齐导入流水线 CancelToken）。
class MarketCancelToken {
  bool _canceled = false;
  final List<void Function()> _listeners = <void Function()>[];

  bool get isCanceled => _canceled;

  /// 注册取消回调，返回反注册函数。
  void Function() onCancel(void Function() listener) {
    if (_canceled) {
      listener();
      return () {};
    }
    _listeners.add(listener);
    return () => _listeners.remove(listener);
  }

  /// 幂等取消。
  void cancel() {
    if (_canceled) {
      return;
    }
    _canceled = true;
    final callbacks = List<void Function()>.of(_listeners);
    _listeners.clear();
    for (final callback in callbacks) {
      callback();
    }
  }

  /// 已取消时抛出 [MarketException]。
  void throwIfCanceled() {
    if (_canceled) {
      throw const MarketException(MarketErrorCode.cancelled, '请求已取消');
    }
  }
}

/// 市场适配层统一错误码（写法参考 `backup_error_code.dart`）。
enum MarketErrorCode {
  /// DNS / 连接失败等网络异常。
  network,

  /// 请求连接或读取超时。
  timeout,

  /// 服务端返回非 2xx HTTP 状态码。
  httpStatus,

  /// 响应 HTML / JSON 结构变化或无法解析。
  parseFailed,

  /// 目标资源不存在（404）。
  notFound,

  /// 响应体超出大小上限。
  tooLarge,

  /// 请求被调用方取消。
  cancelled,

  /// 未分类错误。
  unknown,
}

/// 市场适配层异常：把底层网络 / 解析 / 状态码差异统一收敛为 [code]。
class MarketException implements Exception {
  const MarketException(this.code, this.message, {this.statusCode});

  final MarketErrorCode code;
  final String message;
  final int? statusCode;

  @override
  String toString() => 'MarketException($code): $message';
}

/// 市场搜索结果条目（FR-OS-02 / D-OS-06）。
class MarketItem {
  const MarketItem({
    required this.id,
    required this.originalUrl,
    required this.marketId,
    this.title,
    this.backupUrl,
    this.thumbnailUrl,
    this.width,
    this.height,
    this.isAnimated,
    this.detailUrl,
  });

  /// 市场内稳定唯一标识（斗图啦取详情页 `/photo/` 段，缺失时退化为原图 URL）。
  final String id;

  /// 来源市场标识（如 `doutula`）。
  final String marketId;

  /// 原图直链 URL。
  final String originalUrl;

  /// 标题（可空）。
  final String? title;

  /// 备用图片地址（可空，如斗图啦 `data-backup`）。
  final String? backupUrl;

  /// 缩略图 URL（可空；斗图啦无独立缩略图）。
  final String? thumbnailUrl;

  /// 图片宽度（可空）。
  final int? width;

  /// 图片高度（可空）。
  final int? height;

  /// 是否为动图（可空）。
  final bool? isAnimated;

  /// 详情页链接（可空）。
  final String? detailUrl;

  @override
  bool operator ==(Object other) {
    return other is MarketItem &&
        other.id == id &&
        other.marketId == marketId &&
        other.originalUrl == originalUrl;
  }

  @override
  int get hashCode => Object.hash(id, marketId, originalUrl);
}

/// 市场搜索单页结果（D-OS-03 / D-OS-06）。
class MarketSearchPage {
  const MarketSearchPage({
    required this.items,
    required this.hasMore,
    this.nextPage,
  });

  final List<MarketItem> items;
  final bool hasMore;
  final int? nextPage;
}

/// 原图下载流与元信息（支持流式消费与主动取消）。
class MarketImageStream {
  const MarketImageStream({
    required this.stream,
    this.contentLength,
    this.contentType,
    this.cancel,
  });

  final Stream<List<int>> stream;
  final int? contentLength;
  final String? contentType;
  final Future<void> Function()? cancel;
}

/// 表情包市场通用适配器接口（FR-OS-02 / D-OS-06）。
///
/// 业务层仅依赖此契约，不直接耦合具体站点 URL 与 DOM 解析逻辑。
abstract interface class MemeMarket {
  /// 市场唯一标识。
  String get id;

  /// 市场展示名称。
  String get displayName;

  /// 市场首页地址。
  Uri get homeUrl;

  /// 按关键词分页搜索。
  Future<MarketSearchPage> search(
    String keyword, {
    int page = 1,
    MarketCancelToken? cancel,
  });

  /// 获取条目原图字节流。
  Future<MarketImageStream> fetchImage(
    MarketItem item, {
    MarketCancelToken? cancel,
    bool allowReferer = false,
    int? maxBytes,
  });

  /// 释放底层网络资源。
  Future<void> dispose();
}
