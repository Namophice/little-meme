import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../../core/image/image_probe.dart';
import '../../../core/image/thumbnail_generator.dart';
import '../../../core/logging/app_logger.dart';
import '../../../core/storage/app_paths.dart';
import '../../../core/storage/storage_providers.dart';
import '../data/doutula_market.dart';
import '../domain/meme_market.dart';
import 'search_result_cache.dart';

/// 展示阶段单图懒加载阈值：2 MB（D-OS-17）。
const int searchLazyLoadByteThreshold = 2 * 1024 * 1024;

/// 搜索图片磁盘缓存总上限：256 MB（D-OS-17）。
const int searchCacheMaxBytes = 256 * 1024 * 1024;

/// 图片展示下载并发上限：2（D-OS-17）。
const int searchImageDownloadConcurrency = 2;

/// 展示取图结果（D-OS-10 / D-OS-17）。
class SearchImageDisplayResult {
  const SearchImageDisplayResult({
    this.file,
    this.staticBytes,
    this.isAnimated = false,
    this.isLazy = false,
    this.fromCache = false,
    this.fromLibrary = false,
    this.libraryThumbFile,
  });

  /// 原图缓存文件（静态图直接展示，动图槽位内播放）。
  final File? file;

  /// 静态展示字节（优先取缩略图 URL，或动图提取的静态首帧）。
  final Uint8List? staticBytes;

  /// 是否动图（来自站点元信息或解码探测）。
  final bool isAnimated;

  /// 是否因超过 2 MB 展示阈值中止并标记为懒加载（D-OS-17）。
  final bool isLazy;

  /// 是否直接命中本地缓存。
  final bool fromCache;

  /// 是否命中库内记录（I49 / D-I49-08）；与 [fromCache] 区分：后者含
  /// `tmp/search/` 临时命中。
  final bool fromLibrary;

  /// 构造懒加载中止结果。
  const SearchImageDisplayResult.lazy({this.isAnimated = false})
    : file = null,
      staticBytes = null,
      isLazy = true,
      fromCache = false,
      fromLibrary = false,
      libraryThumbFile = null;

  /// 构造库内缓存命中结果（I49 / D-I49-08）：直接使用本地库资源，
  /// 不发网络请求。文件选择与本地瓦片（`MemeGrid._buildImage`）口径一致：
  ///
  /// - 播放态：给原图文件（动图完整播放）；
  /// - 非播放态静态图：优先缩略图，无缩略图时回落原图；
  /// - 非播放态动图：只给缩略图，**不回落原图**（避免误播放）；无缩略图时
  ///   `file` 为 null，瓦片渲染占位，与本地库一致。
  const SearchImageDisplayResult.fromLibrary({
    required this.isAnimated,
    required bool playing,
    File? originalFile,
    File? thumbFile,
  }) : file = playing
           ? originalFile
           : (isAnimated ? thumbFile : (thumbFile ?? originalFile)),
       staticBytes = null,
       isLazy = false,
       fromCache = true,
       fromLibrary = true,
       libraryThumbFile = playing ? null : thumbFile;

  /// 库内命中、非播放态下的缩略图文件（I49）；null 表示无缩略图或播放态。
  final File? libraryThumbFile;
}

/// 搜索原图导入下载产物：[file] 为落盘文件；[isEphemeral] 为 true 时调用方导入后
/// 应删除临时文件，为 false 时由 [SearchImageCache] 统一按总量上限回收。
class SearchDownloadedOriginal {
  const SearchDownloadedOriginal({required this.file, required this.isEphemeral});

  final File file;
  final bool isEphemeral;
}

/// 搜索图片临时缓存与下载调度（D-OS-10 / D-OS-17）。
///
/// - 目录固定在 `<root>/tmp/search/`，启动时由 `AppPaths.clearTmp()` 自动清空，
///   绝不写 `cache/share_plus`。
/// - 展示下载并发 ≤ 2、受 2 MB 懒加载阈值约束、失败不写缓存且可重试。
/// - 导入点击下载不受 2 MB 展示阈值约束，仅受 `maxImageBytes`（100 MB）限制。
/// - 磁盘总占用设上限（默认 256 MB），超限按修改时间最早顺序清理。
class SearchImageCache {
  SearchImageCache({
    required this.paths,
    required this.market,
    this.libraryCache,
    this.maxConcurrentDownloads = searchImageDownloadConcurrency,
    this.lazyLoadByteThreshold = searchLazyLoadByteThreshold,
    this.maxCacheBytes = searchCacheMaxBytes,
    Future<ThumbnailBytes> Function(File file)? thumbnailGenerator,
    Future<ImageProbeResult?> Function(File file)? imageProbe,
  }) : _thumbnailGenerator = thumbnailGenerator ?? generateThumbnail,
       _imageProbe = imageProbe ?? probe;

  static const String cacheDirName = 'search';

  final AppPaths paths;
  final MemeMarket market;

  /// 库内搜索缓存服务（I49 / FR-I49-05）；null = 未接入（既有单测的临时目录
  /// 缓存行为不变），此时不发库内查询、下载后也不落库。
  final SearchResultCache? libraryCache;

  final int maxConcurrentDownloads;
  final int lazyLoadByteThreshold;
  final int maxCacheBytes;
  final Future<ThumbnailBytes> Function(File file) _thumbnailGenerator;
  final Future<ImageProbeResult?> Function(File file) _imageProbe;

  late final _AsyncSemaphore _downloadSemaphore = _AsyncSemaphore(
    maxConcurrentDownloads,
  );
  final Map<String, Future<SearchImageDisplayResult>> _inFlightDisplay =
      <String, Future<SearchImageDisplayResult>>{};
  final Map<String, File> _knownCacheFiles = <String, File>{};
  MarketCancelToken _displaySessionToken = MarketCancelToken();

  /// 当前展示会话取消令牌（退出搜索态时调用 [cancelDisplayDownloads] 一并取消）。
  MarketCancelToken get displaySessionToken => _displaySessionToken;

  Directory get cacheDirectory =>
      Directory(p.join(paths.tmp.path, cacheDirName));

  /// 取消当前搜索态尚未完成或排队中的展示图片下载，并开启新的展示会话令牌。
  void cancelDisplayDownloads() {
    _displaySessionToken.cancel();
    _displaySessionToken = MarketCancelToken();
    _inFlightDisplay.clear();
    // 退出搜索态：把累计的缓存最近使用时间落盘（I49 节流策略）。
    final cache = libraryCache;
    if (cache != null) {
      unawaited(cache.flushUsage());
    }
  }

  /// 清空内存索引与磁盘上的 `tmp/search/` 缓存文件。
  Future<void> clearCache() async {
    _knownCacheFiles.clear();
    final dir = cacheDirectory;
    try {
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
    } on FileSystemException catch (error) {
      AppLogger.warning('清理搜索图片缓存失败：$error');
    }
  }

  /// 当前缓存目录总字节数（供测试与监控核对上限）。
  Future<int> currentCacheBytes() async {
    final dir = cacheDirectory;
    if (!await dir.exists()) {
      return 0;
    }
    var total = 0;
    try {
      await for (final entity in dir.list(followLinks: false)) {
        if (entity is File) {
          total += await entity.length();
        }
      }
    } on FileSystemException {
      return total;
    }
    return total;
  }

  /// 为展示加载图片（D-OS-10 / D-OS-17）：
  /// - [playAnimated] 为 true 时需要播放完整动图原图；
  /// - 否则优先取 `item.thumbnailUrl`，无缩略图时下载原图并为动图提取静态首帧；
  /// - 超过 [lazyLoadByteThreshold]（2 MB）时中止并标记懒加载。
  Future<SearchImageDisplayResult> loadForDisplay(
    MarketItem item, {
    required bool playAnimated,
    MarketCancelToken? cancel,
  }) {
    final key = '${_cacheKeyOf(item)}_${playAnimated ? 'anim' : 'static'}';
    final existing = _inFlightDisplay[key];
    if (existing != null) {
      return existing;
    }
    final effectiveToken = cancel ?? _displaySessionToken;
    final future = _loadForDisplayInternal(
      item,
      playAnimated: playAnimated,
      cancel: effectiveToken,
    );
    _inFlightDisplay[key] = future;
    return future.whenComplete(() {
      if (identical(_inFlightDisplay[key], future)) {
        _inFlightDisplay.remove(key);
      }
    });
  }

  /// 为单击隐性导入下载原图（D-OS-02 / D-OS-17）：
  /// 不受 2 MB 展示懒加载阈值约束，仅受 `maxImageBytes` 约束；
  /// 若已缓存原图文件则直接复用，否则流式落盘到 `tmp/search/`。
  Future<SearchDownloadedOriginal> downloadOriginalForImport(
    MarketItem item, {
    MarketCancelToken? cancel,
  }) async {
    cancel?.throwIfCanceled();
    final cacheKey = _cacheKeyOf(item);

    // 1) 若展示阶段已经缓存了完整原图，直接复用，避免二次下载。
    final cachedOriginal = await _findCachedFileByPrefix('full_$cacheKey.');
    if (cachedOriginal != null && await _isNonEmptyFile(cachedOriginal)) {
      return SearchDownloadedOriginal(file: cachedOriginal, isEphemeral: false);
    }

    final dir = await _ensureCacheDir();
    final importTemp = File(
      p.join(
        dir.path,
        'import_${cacheKey}_${DateTime.now().microsecondsSinceEpoch}.part',
      ),
    );

    await _downloadSemaphore.acquire(cancel: cancel);
    try {
      cancel?.throwIfCanceled();
      final stream = await market.fetchImage(
        item,
        cancel: cancel,
        allowReferer: false,
        maxBytes: maxImageBytes,
      );
      await _writeStreamToFile(stream, importTemp, cancel: cancel);
    } catch (_) {
      await _deleteQuietly(importTemp);
      rethrow;
    } finally {
      _downloadSemaphore.release();
    }

    // 若体积未超展示懒加载阈值，顺手晋升为展示缓存文件，方便再次显示与重复点击复用。
    final length = await importTemp.length();
    if (length > 0 && length <= lazyLoadByteThreshold) {
      final ext = _guessExtension(item, contentType: null);
      final promoted = File(p.join(dir.path, 'full_$cacheKey.$ext'));
      try {
        if (await promoted.exists()) {
          await promoted.delete();
        }
        final saved = await importTemp.rename(promoted.path);
        _knownCacheFiles[saved.path] = saved;
        await _evictIfNeeded();
        return SearchDownloadedOriginal(file: saved, isEphemeral: false);
      } on FileSystemException {
        // 重命名失败时保留临时文件直接交给导入流水线。
      }
    }
    return SearchDownloadedOriginal(file: importTemp, isEphemeral: true);
  }

  Future<SearchImageDisplayResult> _loadForDisplayInternal(
    MarketItem item, {
    required bool playAnimated,
    required MarketCancelToken cancel,
  }) async {
    cancel.throwIfCanceled();
    final dir = await _ensureCacheDir();
    final cacheKey = _cacheKeyOf(item);
    final animatedHint = item.isAnimated ?? false;

    // 0) 库内缓存优先（I49 / D-I49-08）：同（市场 + 原图地址）已入库则直接以
    //    本地资源渲染，不发网络请求。
    final libraryHit = await _libraryHitResult(item, playAnimated: playAnimated);
    if (libraryHit != null) {
      return libraryHit;
    }

    // 1) 非播放态且市场提供独立缩略图 URL → 优先加载缩略图（D-OS-10）。
    if (!playAnimated &&
        item.thumbnailUrl != null &&
        item.thumbnailUrl!.trim().isNotEmpty) {
      final cachedThumb = await _findCachedFileByPrefix('thumb_$cacheKey.');
      if (cachedThumb != null && await _isNonEmptyFile(cachedThumb)) {
        return SearchImageDisplayResult(
          file: cachedThumb,
          isAnimated: animatedHint,
          fromCache: true,
        );
      }
      return _downloadThumbnail(
        item,
        dir: dir,
        cacheKey: cacheKey,
        cancel: cancel,
      );
    }

    // 2) 检查本地原图与首帧缓存。
    final cachedFull = await _findCachedFileByPrefix('full_$cacheKey.');
    if (cachedFull != null && await _isNonEmptyFile(cachedFull)) {
      if (playAnimated) {
        return SearchImageDisplayResult(
          file: cachedFull,
          isAnimated: true,
          fromCache: true,
        );
      }
      if (!animatedHint) {
        return SearchImageDisplayResult(
          file: cachedFull,
          isAnimated: false,
          fromCache: true,
        );
      }
      final cachedFrame = await _findCachedFileByPrefix('frame_$cacheKey.');
      if (cachedFrame != null && await _isNonEmptyFile(cachedFrame)) {
        return SearchImageDisplayResult(
          file: cachedFrame,
          staticBytes: await cachedFrame.readAsBytes(),
          isAnimated: true,
          fromCache: true,
        );
      }
      final extracted = await _extractAndStoreFirstFrame(
        cachedFull,
        dir: dir,
        cacheKey: cacheKey,
      );
      return SearchImageDisplayResult(
        file: cachedFull,
        staticBytes: extracted.bytes,
        isAnimated: extracted.isAnimated,
        fromCache: true,
      );
    }

    // 3) 下载原图（受并发 ≤ 2 与 2 MB 展示懒加载阈值约束，D-OS-17）。
    final partFile = File(
      p.join(dir.path, 'full_${cacheKey}_${DateTime.now().microsecondsSinceEpoch}.part'),
    );
    await _downloadSemaphore.acquire(cancel: cancel);
    String? contentType;
    try {
      cancel.throwIfCanceled();
      final stream = await market.fetchImage(
        item,
        cancel: cancel,
        allowReferer: false,
        maxBytes: lazyLoadByteThreshold,
      );
      contentType = stream.contentType;
      await _writeStreamToFile(stream, partFile, cancel: cancel);
    } on MarketException catch (error) {
      await _deleteQuietly(partFile);
      if (error.code == MarketErrorCode.tooLarge) {
        // contentLength > 2 MB 或流式读超 2 MB：中止并标记「懒加载」。
        return SearchImageDisplayResult.lazy(isAnimated: animatedHint);
      }
      rethrow;
    } catch (_) {
      await _deleteQuietly(partFile);
      rethrow;
    } finally {
      _downloadSemaphore.release();
    }

    final ext = _guessExtension(item, contentType: contentType);
    final fullFile = File(p.join(dir.path, 'full_$cacheKey.$ext'));
    try {
      if (await fullFile.exists()) {
        await fullFile.delete();
      }
      await partFile.rename(fullFile.path);
    } on FileSystemException {
      await _deleteQuietly(partFile);
      rethrow;
    }
    _knownCacheFiles[fullFile.path] = fullFile;
    await _evictIfNeeded();

    // 展示下载成功 → 落为库内缓存行（I49 / CACHE-STORE）。
    //
    // 只有走完这里的原图下载才落缓存：超 2 MB 的图在上面已返回懒加载结果，
    // 不会到这里（D-I49-08 口径：超阈值图不落缓存）。落库失败不阻断展示。
    await _storeToLibraryCache(item, fullFile);

    if (playAnimated) {
      return SearchImageDisplayResult(
        file: fullFile,
        isAnimated: true,
        fromCache: false,
      );
    }

    // 判定是否动图：优先站点元信息，缺失时通过 image_probe 确认。
    var detectedAnimated = animatedHint;
    if (item.isAnimated == null) {
      try {
        final probed = await _imageProbe(fullFile);
        if (probed != null) {
          detectedAnimated = probed.isAnimated;
        }
      } catch (_) {
        // 探测失败时维持站点推断，不阻断展示。
      }
    }

    if (!detectedAnimated) {
      return SearchImageDisplayResult(
        file: fullFile,
        isAnimated: false,
        fromCache: false,
      );
    }

    final extracted = await _extractAndStoreFirstFrame(
      fullFile,
      dir: dir,
      cacheKey: cacheKey,
    );
    return SearchImageDisplayResult(
      file: fullFile,
      staticBytes: extracted.bytes,
      isAnimated: extracted.isAnimated,
      fromCache: false,
    );
  }

  /// 库内缓存命中判定（I49 / D-I49-08）：命中返回本地资源展示结果，
  /// 未命中返回 null。缓存查询失败一律按未命中处理，不阻断展示。
  Future<SearchImageDisplayResult?> _libraryHitResult(
    MarketItem item, {
    required bool playAnimated,
  }) async {
    final cache = libraryCache;
    if (cache == null) {
      return null;
    }
    final CachedSearchResource? hit;
    try {
      hit = await cache.lookup(item);
    } catch (_) {
      // 查询失败退化为未命中，后续走网络下载（§9.4 可用性）。
      return null;
    }
    if (hit == null) {
      return null;
    }
    return SearchImageDisplayResult.fromLibrary(
      isAnimated: hit.isAnimated,
      playing: playAnimated,
      originalFile: hit.originalFile,
      thumbFile: hit.thumbFile,
    );
  }

  /// 把已下载的原图落为库内缓存行（I49 / CACHE-STORE）。
  ///
  /// 失败只记日志：缓存是体验优化，不得阻断本次展示（§9.4 可用性）。
  Future<void> _storeToLibraryCache(MarketItem item, File file) async {
    final cache = libraryCache;
    if (cache == null) {
      return;
    }
    try {
      await cache.store(item, sourceFile: file);
    } catch (error) {
      AppLogger.warning('搜索图片落库缓存失败：${item.originalUrl}，$error');
    }
  }

  Future<SearchImageDisplayResult> _downloadThumbnail(
    MarketItem item, {
    required Directory dir,
    required String cacheKey,
    required MarketCancelToken cancel,
  }) async {
    final thumbUri = Uri.parse(item.thumbnailUrl!.trim());
    final partFile = File(
      p.join(
        dir.path,
        'thumb_${cacheKey}_${DateTime.now().microsecondsSinceEpoch}.part',
      ),
    );
    await _downloadSemaphore.acquire(cancel: cancel);
    String? contentType;
    try {
      cancel.throwIfCanceled();
      final stream = await _fetchThumbnailStream(
        item,
        thumbUri,
        cancel: cancel,
        maxBytes: lazyLoadByteThreshold,
      );
      contentType = stream.contentType;
      await _writeStreamToFile(stream, partFile, cancel: cancel);
    } on MarketException catch (error) {
      await _deleteQuietly(partFile);
      if (error.code == MarketErrorCode.tooLarge) {
        return SearchImageDisplayResult.lazy(
          isAnimated: item.isAnimated ?? false,
        );
      }
      rethrow;
    } catch (_) {
      await _deleteQuietly(partFile);
      rethrow;
    } finally {
      _downloadSemaphore.release();
    }

    final ext = _guessExtension(item, contentType: contentType);
    final thumbFile = File(p.join(dir.path, 'thumb_$cacheKey.$ext'));
    try {
      if (await thumbFile.exists()) {
        await thumbFile.delete();
      }
      await partFile.rename(thumbFile.path);
    } on FileSystemException {
      await _deleteQuietly(partFile);
      rethrow;
    }
    _knownCacheFiles[thumbFile.path] = thumbFile;
    await _evictIfNeeded();
    return SearchImageDisplayResult(
      file: thumbFile,
      staticBytes: await thumbFile.readAsBytes(),
      isAnimated: item.isAnimated ?? false,
      fromCache: false,
    );
  }

  /// 缩略图流获取：若适配器本身能直接按缩略图 URL 拉取则走适配器；
  /// 斗图啦无缩略图，扩展市场若提供 thumbnailUrl 时仍走 MemeMarket.fetchImage。
  Future<MarketImageStream> _fetchThumbnailStream(
    MarketItem item,
    Uri thumbUri, {
    required MarketCancelToken cancel,
    required int maxBytes,
  }) {
    final thumbItem = MarketItem(
      id: item.id,
      marketId: item.marketId,
      originalUrl: thumbUri.toString(),
      backupUrl: item.backupUrl,
      title: item.title,
      thumbnailUrl: item.thumbnailUrl,
      width: item.width,
      height: item.height,
      isAnimated: false,
      detailUrl: item.detailUrl,
    );
    return market.fetchImage(
      thumbItem,
      cancel: cancel,
      allowReferer: false,
      maxBytes: maxBytes,
    );
  }

  Future<({Uint8List bytes, bool isAnimated})> _extractAndStoreFirstFrame(
    File sourceFile, {
    required Directory dir,
    required String cacheKey,
  }) async {
    final thumb = await _thumbnailGenerator(sourceFile);
    final frameFile = File(p.join(dir.path, 'frame_$cacheKey.${thumb.extension}'));
    try {
      await frameFile.writeAsBytes(thumb.bytes, flush: true);
      _knownCacheFiles[frameFile.path] = frameFile;
      await _evictIfNeeded();
    } on FileSystemException catch (error) {
      AppLogger.warning('写入搜索首帧缓存失败：$error');
    }
    return (bytes: thumb.bytes, isAnimated: true);
  }

  Future<void> _writeStreamToFile(
    MarketImageStream stream,
    File target, {
    required MarketCancelToken? cancel,
  }) async {
    final sink = target.openWrite();
    var received = 0;
    try {
      await for (final chunk in stream.stream) {
        if (cancel?.isCanceled ?? false) {
          throw const MarketException(MarketErrorCode.cancelled, '下载已取消');
        }
        received += chunk.length;
        sink.add(chunk);
      }
      await sink.flush();
    } catch (_) {
      rethrow;
    } finally {
      await sink.close();
      if (received == 0 && await target.exists()) {
        await _deleteQuietly(target);
        throw const MarketException(MarketErrorCode.network, '下载得到空响应体');
      }
    }
  }

  Future<Directory> _ensureCacheDir() async {
    final dir = cacheDirectory;
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<File?> _findCachedFileByPrefix(String prefix) async {
    final dir = cacheDirectory;
    if (!await dir.exists()) {
      return null;
    }
    try {
      await for (final entity in dir.list(followLinks: false)) {
        if (entity is! File) {
          continue;
        }
        final name = p.basename(entity.path);
        if (name.startsWith(prefix) && !name.endsWith('.part')) {
          return entity;
        }
      }
    } on FileSystemException {
      return null;
    }
    return null;
  }

  /// 按文件修改时间清理最旧缓存，直到总量不超过 [maxCacheBytes]（D-OS-17）。
  Future<void> _evictIfNeeded() async {
    final dir = cacheDirectory;
    if (!await dir.exists()) {
      return;
    }
    final files = <({File file, int size, DateTime modified})>[];
    var total = 0;
    try {
      await for (final entity in dir.list(followLinks: false)) {
        if (entity is! File) {
          continue;
        }
        final stat = await entity.stat();
        files.add((file: entity, size: stat.size, modified: stat.modified));
        total += stat.size;
      }
    } on FileSystemException {
      return;
    }
    if (total <= maxCacheBytes) {
      return;
    }
    files.sort((a, b) => a.modified.compareTo(b.modified));
    for (final entry in files) {
      if (total <= maxCacheBytes) {
        break;
      }
      try {
        await entry.file.delete();
        _knownCacheFiles.remove(entry.file.path);
        total -= entry.size;
      } on FileSystemException catch (error) {
        AppLogger.warning('清理过期搜索缓存文件失败：${entry.file.path}，$error');
      }
    }
  }

  Future<bool> _isNonEmptyFile(File file) async {
    try {
      return await file.exists() && await file.length() > 0;
    } on FileSystemException {
      return false;
    }
  }

  Future<void> _deleteQuietly(File file) async {
    try {
      if (await file.exists()) {
        await file.delete();
      }
    } on FileSystemException {
      // 忽略清理错误，tmp/ 启动时兜底清理。
    }
  }

  static String _cacheKeyOf(MarketItem item) {
    // 用稳定摘要字符避免文件名非法字符与过长路径。
    var hash = 0x811c9dc5;
    for (final unit in item.id.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0xFFFFFFFF;
    }
    final hex = hash.toRadixString(16).padLeft(8, '0');
    final safeId = item.id
        .replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_')
        .substring(0, item.id.length.clamp(1, 24));
    return '${hex}_$safeId';
  }

  static String _guessExtension(MarketItem item, {required String? contentType}) {
    final urlPath = Uri.tryParse(item.originalUrl)?.path.toLowerCase() ?? '';
    for (final ext in const ['gif', 'png', 'webp', 'jpg', 'jpeg']) {
      if (urlPath.endsWith('.$ext')) {
        return ext;
      }
    }
    return switch (contentType?.toLowerCase()) {
      'image/gif' => 'gif',
      'image/png' => 'png',
      'image/webp' => 'webp',
      _ => 'jpg',
    };
  }
}

/// 轻量异步信号量：保证图片下载并发不超过设定上限（D-OS-17）。
class _AsyncSemaphore {
  _AsyncSemaphore(this.maxConcurrent)
    : assert(maxConcurrent >= 1, 'maxConcurrent must be >= 1');

  final int maxConcurrent;
  int _active = 0;
  final List<Completer<void>> _waiters = <Completer<void>>[];

  Future<void> acquire({MarketCancelToken? cancel}) async {
    cancel?.throwIfCanceled();
    if (_active < maxConcurrent) {
      _active++;
      return;
    }
    final waiter = Completer<void>();
    _waiters.add(waiter);
    final removeCancel = cancel?.onCancel(() {
      if (!waiter.isCompleted) {
        _waiters.remove(waiter);
        waiter.completeError(
          const MarketException(MarketErrorCode.cancelled, '下载已取消'),
        );
      }
    });
    try {
      await waiter.future;
    } catch (_) {
      // 若取消发生但已被直接授予许可，则归还许可避免泄漏。
      if (!waiter.isCompleted) {
        rethrow;
      }
      rethrow;
    } finally {
      removeCancel?.call();
    }
  }

  void release() {
    if (_waiters.isNotEmpty) {
      final next = _waiters.removeAt(0);
      next.complete();
    } else if (_active > 0) {
      _active--;
    }
  }
}

/// 搜索图片缓存 Provider（依赖路径、当前激活市场与库内搜索缓存服务）。
final searchImageCacheProvider = Provider<SearchImageCache>((ref) {
  final cache = SearchImageCache(
    paths: ref.watch(appPathsProvider),
    market: ref.watch(memeMarketProvider),
    libraryCache: ref.watch(searchResultCacheProvider),
  );
  ref.onDispose(cache.cancelDisplayDownloads);
  return cache;
});
