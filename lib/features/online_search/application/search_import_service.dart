import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../../core/db/app_database.dart' show Meme;
import '../../../core/db/daos/meme_dao.dart';
import '../../../core/db/database_providers.dart';
import '../../../core/hashing/image_format_sniffer.dart';
import '../../../core/hashing/sha256_stream.dart';
import '../../import/application/import_controller.dart' show importPipelineProvider;
import '../../import/application/import_pipeline.dart';
import '../../import/application/thumbnail_queue.dart';
import '../../import/domain/cancel_token.dart';
import '../../import/domain/import_models.dart';
import '../domain/meme_market.dart';
import 'search_image_cache.dart';

/// 隐性导入成功结果（含入库或查重命中的本地 [Meme] 记录，AC-OS-09）。
class SearchImportSuccess {
  const SearchImportSuccess({required this.meme, required this.wasNewlyImported});

  final Meme meme;
  final bool wasNewlyImported;
}

/// 隐性导入结果封装：成功返回本地 [Meme]；下载或导入失败返回分类错误（AC-OS-08）。
@immutable
class SearchImportResult {
  const SearchImportResult._({
    this.success,
    this.importFailureCode,
    this.marketFailureCode,
  });

  SearchImportResult.success({required Meme meme, required bool wasNewlyImported})
    : this._(
        success: SearchImportSuccess(
          meme: meme,
          wasNewlyImported: wasNewlyImported,
        ),
      );

  const SearchImportResult.importFailed(ImportFailureCode code)
    : this._(importFailureCode: code);

  const SearchImportResult.marketFailed(MarketErrorCode code)
    : this._(marketFailureCode: code);

  final SearchImportSuccess? success;
  final ImportFailureCode? importFailureCode;
  final MarketErrorCode? marketFailureCode;

  bool get isSuccess => success != null;

  Meme? get meme => success?.meme;
}

/// 搜索结果单击隐性导入服务（FR-OS-06 / D-OS-02 / D-OS-14 / T-OS-05）。
///
/// 流程：获取原图（优先复用缓存，否则下载至 `tmp/search/`）→ 复用既有
/// `ImportPipeline`（SHA-256 去重、复制入 `memes/`、入队生成缩略图）→ 返回本地
/// [Meme] → 清理临时文件。绝不绕过既有导入规则直接写库。
class SearchImportService {
  SearchImportService({
    required this.imageCache,
    required this.pipeline,
    required this.thumbnailQueue,
    required this.dao,
  });

  final SearchImageCache imageCache;
  final ImportProcessor pipeline;
  final ThumbnailQueue thumbnailQueue;
  final MemeDao dao;

  final Set<String> _inFlightItemIds = <String>{};

  /// 指定市场条目当前是否正在隐性导入。
  bool isImporting(String itemId) => _inFlightItemIds.contains(itemId);

  /// 执行隐性导入；同一 [item.id] 并发重入时返回 null，调用方据此忽略重复点击（R-OS-02）。
  Future<SearchImportResult?> importItem(
    MarketItem item, {
    CancelToken? cancel,
  }) async {
    if (!_inFlightItemIds.add(item.id)) {
      return null;
    }
    try {
      return await _importItemInternal(item, cancel: cancel ?? CancelToken());
    } finally {
      _inFlightItemIds.remove(item.id);
    }
  }

  Future<SearchImportResult> _importItemInternal(
    MarketItem item, {
    required CancelToken cancel,
  }) async {
    final downloaded = await _downloadForImport(item);
    if (downloaded.errorCode != null) {
      return SearchImportResult.marketFailed(downloaded.errorCode!);
    }
    final original = downloaded.original!;

    try {
      final stat = await _statOrNull(original.file);
      if (stat == null) {
        return const SearchImportResult.importFailed(ImportFailureCode.notFound);
      }
      final displayName = _buildDisplayName(item, original.file);
      final result = await pipeline.process(
        ImportCandidate(
          sourcePath: original.file.path,
          displayName: displayName,
          byteSize: stat.size,
        ),
        cancel: cancel,
        onImported: (meme) async => thumbnailQueue.enqueue(meme),
      );

      switch (result.status) {
        case ImportItemStatus.succeeded:
          final meme = result.meme ?? await _findByFileHash(original.file);
          if (meme != null) {
            return SearchImportResult.success(meme: meme, wasNewlyImported: true);
          }
          return const SearchImportResult.importFailed(ImportFailureCode.unknown);
        case ImportItemStatus.skipped:
          final existing = result.meme ?? await _findByFileHash(original.file);
          if (existing != null) {
            // 重复条目复用既有记录，不产生重复行（AC-OS-09 / D-OS-14）。
            return SearchImportResult.success(
              meme: existing,
              wasNewlyImported: false,
            );
          }
          return const SearchImportResult.importFailed(ImportFailureCode.dbError);
        case ImportItemStatus.failed:
          return SearchImportResult.importFailed(
            result.failureCode ?? ImportFailureCode.unknown,
          );
      }
    } on ImportCanceledException {
      return const SearchImportResult.marketFailed(MarketErrorCode.cancelled);
    } catch (_) {
      return const SearchImportResult.importFailed(ImportFailureCode.unknown);
    } finally {
      if (original.isEphemeral) {
        await _deleteQuietly(original.file);
      }
    }
  }

  Future<({SearchDownloadedOriginal? original, MarketErrorCode? errorCode})>
  _downloadForImport(MarketItem item) async {
    final marketToken = MarketCancelToken();
    try {
      final original = await imageCache.downloadOriginalForImport(
        item,
        cancel: marketToken,
      );
      return (original: original, errorCode: null);
    } on MarketException catch (error) {
      return (original: null, errorCode: error.code);
    } catch (_) {
      return (original: null, errorCode: MarketErrorCode.unknown);
    }
  }

  Future<Meme?> _findByFileHash(File file) async {
    try {
      final accumulator = Sha256Accumulator();
      await for (final chunk in file.openRead()) {
        accumulator.add(chunk);
      }
      final hash = await accumulator.finish();
      return await dao.findByHash(hash);
    } catch (_) {
      return null;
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
    } on FileSystemException {
      // 忽略临时文件清理错误，tmp/ 启动时兜底清理。
    }
  }

  String _buildDisplayName(MarketItem item, File file) {
    final base = _sanitizeFileStem(item.title ?? item.id);
    final urlPath = Uri.tryParse(item.originalUrl)?.path ?? '';
    var ext = p.extension(urlPath).replaceFirst('.', '').toLowerCase();
    if (ext.isEmpty || !supportedImageExtensions.contains(ext)) {
      final header = _readHeaderSync(file);
      final sniffed = sniffImageHeader(header);
      ext = sniffed != null ? fileExtensionFor(sniffed.format) : 'jpg';
    }
    return '$base.$ext';
  }

  static Uint8List _readHeaderSync(File file) {
    try {
      final raf = file.openSync();
      try {
        final length = raf.lengthSync();
        final size = length.clamp(0, 4096);
        return raf.readSync(size);
      } finally {
        raf.closeSync();
      }
    } on FileSystemException {
      return Uint8List(0);
    }
  }

  static String _sanitizeFileStem(String input) {
    final cleaned = input
        .trim()
        .replaceAll(RegExp(r'[\\/:*?"<>|\s]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    if (cleaned.isEmpty) {
      return 'online_meme';
    }
    return cleaned.length > 40 ? cleaned.substring(0, 40) : cleaned;
  }
}

/// 隐性导入服务 Provider。
final searchImportServiceProvider = Provider<SearchImportService>((ref) {
  return SearchImportService(
    imageCache: ref.watch(searchImageCacheProvider),
    pipeline: ref.watch(importPipelineProvider),
    thumbnailQueue: ref.watch(thumbnailQueueProvider),
    dao: ref.watch(memeDaoProvider),
  );
});

/// 测试与运行期共享文件扩展白名单集合（与 `fileExtensionFor` 对齐）。
const Set<String> supportedImageExtensions = <String>{
  'png',
  'jpg',
  'jpeg',
  'gif',
  'webp',
  'apng',
};
