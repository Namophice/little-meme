import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/app_database.dart' show Meme;
import '../../../core/db/daos/meme_dao.dart';
import '../../../core/db/database_providers.dart';
import '../../../core/db/tables.dart' show searchCacheRecordSource;
import '../../../core/logging/app_logger.dart';
import '../../../core/storage/app_paths.dart';
import '../../../core/storage/storage_providers.dart';
import '../../import/application/import_controller.dart' show importPipelineProvider;
import '../../import/application/import_pipeline.dart';
import '../../import/application/thumbnail_queue.dart';
import '../../import/domain/cancel_token.dart';
import '../../import/domain/import_models.dart';
import '../domain/meme_market.dart';
import 'search_image_cache.dart' show searchCacheMaxBytes;

/// 库内缓存命中结果：本地资源句柄与库内元信息（I49 / FR-I49-05）。
///
/// 与原网络下载产物 [SearchImageDisplayResult] 分工不同：这里只回答
/// 「这个地址本地有没有、资源在哪、长什么样」，不涉及展示态（懒加载 / 首帧）。
class CachedSearchResource {
  const CachedSearchResource({
    required this.meme,
    required this.originalFile,
    required this.thumbFile,
  });

  /// 命中的库内记录（可能是缓存行，也可能是用户已导入的记录）。
  final Meme meme;

  /// 原图文件（`memes/` 下）。
  final File originalFile;

  /// 缩略图文件（`thumbs/` 下）；记录无缩略图时为 null。
  final File? thumbFile;

  bool get isAnimated => meme.isAnimated;
}

/// 注入时钟，便于测试固定缓存最近使用时间。
typedef SearchCacheClock = DateTime Function();

/// 在线市场搜索结果的本地缓存服务（FR-I49-05 / D-I49-01 / D-I49-08 / §9.3）。
///
/// 职责边界（设计 §9.1）：只负责「市场标识 + 图片地址 → 本地资源」的查与存、
/// 容量淘汰与最近使用时间节流；**不决定记录是否可见**（可见集单点判定在
/// `MemeDao`，D-I49-12），也不发网络请求。
///
/// - 查询（CACHE-LOOKUP）：按（市场标识 + 原图地址）查库内任意记录，命中返回
///   本地资源句柄并刷新最近使用时间，不发网络请求。
/// - 写入（CACHE-STORE）：复用既有 `ImportPipeline`（哈希、魔数嗅探、探测、
///   去重、缩略图入队全复用）落库，成功后标记为「仅搜索缓存」并写缓存键；
///   同内容哈希已存在（用户行或缓存行）时**不新增行**，仅在缺地址时补记地址。
/// - 淘汰：缓存行 `byteSize` 合计超 [maxCacheBytes]（沿用 256 MB 量级）时按
///   最近使用时间升序淘汰最旧，**同时删行 + 原图 + 缩略图**，绝不触碰收藏与
///   用户导入记录。
/// - 最近使用时间落盘节流：命中先在内存累计，退出搜索态或距上次落盘超过
///   [usageFlushInterval] 才批量写库（见 [touchUsage] / [flushUsage]）。原因：
///   drift 流按表级变更失效，每次命中都写 `cache_last_used_at` 会让
///   `watchFilteredPage` / `watchFilteredCount` 反复重跑，造成网格抖动。
class SearchResultCache {
  SearchResultCache({
    required this.dao,
    required this.paths,
    required this.pipeline,
    required this.thumbnailQueue,
    SearchCacheClock? now,
    this.maxCacheBytes = searchCacheMaxBytes,
    this.usageFlushInterval = const Duration(minutes: 10),
  }) : now = now ?? DateTime.now;

  final MemeDao dao;
  final AppPaths paths;
  final ImportProcessor pipeline;
  final ThumbnailQueue thumbnailQueue;
  final SearchCacheClock now;

  /// 缓存总量上限（字节）；默认沿用 `searchCacheMaxBytes`（256 MB，A-I49-03）。
  final int maxCacheBytes;

  /// 最近使用时间的批量落盘间隔。
  final Duration usageFlushInterval;

  /// 内存中累计的最近使用时间（memeId → UTC epoch millis）。
  final Map<int, int> _pendingUsage = <int, int>{};

  /// 上次批量落盘时间；null 表示本会话尚未落盘过。
  DateTime? _lastUsageFlushAt;

  /// 在途写入去重：同一缓存键并发落库只执行一次。
  final Map<String, Future<CachedSearchResource?>> _inFlightStores =
      <String, Future<CachedSearchResource?>>{};

  /// 按（市场标识 + 原图地址）查本地缓存（CACHE-LOOKUP，只读、幂等）。
  ///
  /// 命中返回本地资源句柄并把该次命中记入待落盘的最近使用时间；未命中返回
  /// null（调用方走网络下载）。文件已被外部删除时按未命中处理，由调用方重下。
  Future<CachedSearchResource?> lookup(MarketItem item) async {
    final Meme? meme;
    try {
      meme = await dao.findByCacheKey(
        marketId: item.marketId,
        sourceUrl: item.originalUrl,
      );
    } catch (error) {
      // 缓存查询失败不阻断搜索渲染（§9.4 可用性）：退化为未命中。
      AppLogger.warning('搜索缓存查询失败：${item.originalUrl}，$error');
      return null;
    }
    if (meme == null) {
      return null;
    }
    final originalFile = paths.memeFile(meme.fileName);
    if (!await _isNonEmptyFile(originalFile)) {
      // 记录在但文件缺失：按未命中处理，调用方重新下载（§9.3 失败态）。
      return null;
    }
    final thumbName = meme.thumbName;
    final thumbFile = thumbName == null ? null : paths.thumbFile(thumbName);
    noteUsage(meme.id);
    return CachedSearchResource(
      meme: meme,
      originalFile: originalFile,
      thumbFile: thumbFile,
    );
  }

  /// 把已下载成功的原图落为缓存行（CACHE-STORE，按内容去重、幂等）。
  ///
  /// [sourceFile] 为已落盘的原图字节；成功后返回本地资源句柄（**即使本次未
  /// 新增行**也返回既有记录的句柄），失败返回 null（仅记日志，不阻断渲染）。
  Future<CachedSearchResource?> store(
    MarketItem item, {
    required File sourceFile,
    CancelToken? cancel,
  }) {
    final key = _cacheKeyOf(item);
    final existing = _inFlightStores[key];
    if (existing != null) {
      return existing;
    }
    final future = _storeInternal(item, sourceFile: sourceFile, cancel: cancel);
    _inFlightStores[key] = future;
    return future.whenComplete(() {
      if (identical(_inFlightStores[key], future)) {
        _inFlightStores.remove(key);
      }
    });
  }

  Future<CachedSearchResource?> _storeInternal(
    MarketItem item, {
    required File sourceFile,
    CancelToken? cancel,
  }) async {
    final before = await _statOrNull(sourceFile);
    if (before == null) {
      return null;
    }

    // 复用既有导入流水线：哈希、魔数嗅探、解码探测、去重、缩略图入队全复用。
    // cacheMark 非 null → 新记录直接以「仅搜索缓存」身份入库，不会在可见集闪现。
    final result = await pipeline.process(
      ImportCandidate(
        sourcePath: sourceFile.path,
        displayName: _displayNameOf(item),
        byteSize: before.size,
      ),
      cancel: cancel ?? CancelToken(),
      onImported: (meme) async => thumbnailQueue.enqueue(meme),
      cacheMark: ImportCacheMark(
        marketId: item.marketId,
        sourceUrl: item.originalUrl,
        lastUsedAtMs: now().toUtc().millisecondsSinceEpoch,
      ),
    );

    final Meme? stored;
    switch (result.status) {
      case ImportItemStatus.succeeded:
        stored = result.meme;
      case ImportItemStatus.skipped:
        stored = result.meme;
      case ImportItemStatus.failed:
        AppLogger.warning(
          '搜索缓存落库失败：${item.originalUrl}，${result.failureCode}',
        );
        return null;
    }
    if (stored == null) {
      return null;
    }

    // 来源标记与缓存键由导入流水线按 [ImportCacheMark] 在同一次写入中完成：
    // - 新入库 → 插入与标记在同一事务内，缓存行不会以「用户导入」身份闪现；
    // - 哈希已存在 → 不新增行，仅在缺地址时补记缓存键。
    // 这里只做一次回读，拿到含来源标记的完整记录。
    final refreshed = await dao.findByIds([stored.id]);
    final meme = refreshed.isEmpty ? stored : refreshed.first;
    noteUsage(meme.id);
    await evictIfNeeded();
    return CachedSearchResource(
      meme: meme,
      originalFile: paths.memeFile(meme.fileName),
      thumbFile: meme.thumbName == null ? null : paths.thumbFile(meme.thumbName!),
    );
  }

  /// 记录一次命中（内存累计，不写库）。
  void noteUsage(int memeId) {
    _pendingUsage[memeId] = now().toUtc().millisecondsSinceEpoch;
  }

  /// 按节流节奏落盘最近使用时间：距上次落盘超过 [usageFlushInterval] 才写库。
  ///
  /// 供搜索命中链路调用；退出搜索态时改调 [flushUsage] 强制落盘。
  Future<void> touchUsage() async {
    final last = _lastUsageFlushAt;
    final current = now();
    if (last != null && current.difference(last) < usageFlushInterval) {
      return;
    }
    await flushUsage();
  }

  /// 立即把累计的最近使用时间批量落盘（退出搜索态 / 淘汰前调用）。
  Future<void> flushUsage() async {
    if (_pendingUsage.isEmpty) {
      _lastUsageFlushAt = now();
      return;
    }
    final pending = Map<int, int>.of(_pendingUsage);
    _pendingUsage.clear();
    try {
      await dao.touchCacheUsage(pending);
      _lastUsageFlushAt = now();
    } catch (error) {
      // 落盘失败只影响淘汰精度，不影响渲染；把待写数据放回，下次再试。
      _pendingUsage.addAll(pending);
      AppLogger.warning('搜索缓存最近使用时间落盘失败：$error');
    }
  }

  /// 缓存总量超限时按最近使用时间升序淘汰最旧（§9.4 存储约束 / DM-I49-03）。
  ///
  /// 只淘汰缓存行，**绝不触碰收藏与用户导入记录**；同时删除原图与缩略图文件。
  Future<void> evictIfNeeded() async {
    try {
      var usage = await dao.cacheUsage();
      if (usage.bytes <= maxCacheBytes) {
        return;
      }
      // 淘汰前先把内存中的最近使用时间落盘，保证「最旧」判定准确。
      await flushUsage();
      var guard = 0;
      while (usage.bytes > maxCacheBytes && guard < 1000) {
        guard += 1;
        final oldest = await dao.oldestCacheRows(limit: 20);
        if (oldest.isEmpty) {
          return;
        }
        var removedAny = false;
        for (final meme in oldest) {
          if (usage.bytes <= maxCacheBytes) {
            break;
          }
          // 双保险：即使 DAO 条件被改动，这里也只删缓存行。
          if (meme.recordSource != searchCacheRecordSource ||
              meme.favoritedAt != null) {
            continue;
          }
          final ids = <int>[meme.id];
          await dao.deleteByIds(ids);
          _pendingUsage.remove(meme.id);
          await _deleteQuietly(paths.memeFile(meme.fileName));
          final thumbName = meme.thumbName;
          if (thumbName != null) {
            await _deleteQuietly(paths.thumbFile(thumbName));
          }
          usage = (
            count: usage.count - 1,
            bytes: usage.bytes - meme.byteSize,
          );
          removedAny = true;
        }
        if (!removedAny) {
          return;
        }
      }
    } catch (error) {
      AppLogger.warning('搜索缓存淘汰失败：$error');
    }
  }

  /// 当前缓存占用（供测试与诊断核对上限）。
  Future<({int count, int bytes})> usage() => dao.cacheUsage();

  Future<bool> _isNonEmptyFile(File file) async {
    try {
      return await file.exists() && await file.length() > 0;
    } on FileSystemException {
      return false;
    }
  }

  Future<FileStat?> _statOrNull(File file) async {
    try {
      final stat = await file.stat();
      if (stat.type == FileSystemEntityType.notFound) {
        return null;
      }
      return stat;
    } on FileSystemException {
      return null;
    }
  }

  Future<void> _deleteQuietly(File file) async {
    try {
      if (await file.exists()) {
        await file.delete();
      }
    } on FileSystemException catch (error) {
      // 删除失败留待启动自检清理（缓存行已删，文件即成孤儿）。
      AppLogger.warning('淘汰缓存文件失败：${file.path}，$error');
    }
  }

  /// 缓存键：市场标识 + 原图地址完全一致（A-I49-02 / Q-I49-04 默认）。
  static String _cacheKeyOf(MarketItem item) =>
      '${item.marketId}\u0000${item.originalUrl}';

  /// 落库用的展示名：与隐性导入同规则，仅影响日志与失败项展示。
  static String _displayNameOf(MarketItem item) {
    final base = (item.title ?? item.id)
        .trim()
        .replaceAll(RegExp(r'[\\/:*?"<>|\s]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final stem = base.isEmpty ? 'online_meme' : base;
    final trimmed = stem.length > 40 ? stem.substring(0, 40) : stem;
    final urlPath = Uri.tryParse(item.originalUrl)?.path.toLowerCase() ?? '';
    for (final ext in const ['gif', 'png', 'webp', 'jpg', 'jpeg']) {
      if (urlPath.endsWith('.$ext')) {
        return '$trimmed.$ext';
      }
    }
    return '$trimmed.jpg';
  }
}

/// 搜索缓存服务 Provider。
final searchResultCacheProvider = Provider<SearchResultCache>((ref) {
  final cache = SearchResultCache(
    dao: ref.watch(memeDaoProvider),
    paths: ref.watch(appPathsProvider),
    pipeline: ref.watch(importPipelineProvider),
    thumbnailQueue: ref.watch(thumbnailQueueProvider),
  );
  return cache;
});
