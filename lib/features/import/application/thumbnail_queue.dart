import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../../core/db/app_database.dart' show Meme;
import '../../../core/db/daos/meme_dao.dart';
import '../../../core/db/database_providers.dart';
import '../../../core/image/thumbnail_generator.dart';
import '../../../core/logging/app_logger.dart';
import '../../../core/storage/meme_storage.dart';
import '../../../core/storage/storage_providers.dart';

/// 缩略图生成函数签名（测试注入）。
typedef ThumbnailGenerator = Future<ThumbnailBytes> Function(File file);

/// 缩略图任务；[attempt] 记录重试次数（最多重试 1 次，设计 §7.3）。
class _ThumbTask {
  _ThumbTask(this.meme, this.attempt);

  final Meme meme;
  final int attempt;
}

/// 缩略图队列（T-IM-08）：单并发、幂等入队、失败重试 1 次后保留 NULL。
class ThumbnailQueue {
  ThumbnailQueue({
    required this.dao,
    required this.storage,
    ThumbnailGenerator? generator,
  }) : generator = generator ?? generateThumbnail;

  final MemeDao dao;
  final MemeStorage storage;
  final ThumbnailGenerator generator;

  final List<_ThumbTask> _queue = [];
  final Set<int> _queuedOrInFlight = {};
  Future<void>? _draining;

  /// 幂等入队；同一 meme 不重复排队。
  void enqueue(Meme meme) {
    _enqueue(meme);
    unawaited(drain());
  }

  /// 只入队、不立即启动任务（供批量补跑时统一 drain）。
  void _enqueue(Meme meme) {
    if (!_queuedOrInFlight.add(meme.id)) {
      return;
    }
    _queue.add(_ThumbTask(meme, 0));
  }

  /// 启动补跑：读取 `thumb_name IS NULL` 的记录，并检测已记录缩略图路径但
  /// 文件缺失（如被历史版本启动自检误删）的记录，一并入队重建。
  ///
  /// 用 `id ASC` 游标分批读取并逐批入队、逐批等待 drain，每批完成后以该批
  /// 最后一条的 id 推进游标。生成失败也推进游标，不会反复占据前 50 个名额，
  /// 从而确保超过一批（默认 50 条）的记录全部被补跑。
  Future<void> backfillMissing() async {
    var afterId = 0;
    while (true) {
      final missing = await dao.pendingThumbs(afterId: afterId);
      if (missing.isEmpty) {
        break;
      }
      for (final meme in missing) {
        _enqueue(meme);
      }
      afterId = missing.last.id;
      await drain();
    }

    // 缩略图文件丢失但 thumb_name 仍在时，缩略图不会自动重建（网格回退原图），
    // 这里逐条检查并补入队，恢复历史误删造成的空白。
    for (final meme in await dao.withThumbName()) {
      final thumbName = meme.thumbName;
      if (thumbName == null) {
        continue;
      }
      if (await storage.paths.thumbFile(thumbName).exists()) {
        continue;
      }
      _enqueue(meme);
    }
    await drain();
  }

  /// 处理队列直到清空；并发调用共享同一次 drain（单并发）。
  Future<void> drain() {
    final current = _draining;
    if (current != null) {
      return current;
    }
    final future = _drain();
    _draining = future;
    return future.whenComplete(() {
      _draining = null;
      if (_queue.isNotEmpty) {
        unawaited(drain());
      }
    });
  }

  Future<void> _drain() async {
    while (_queue.isNotEmpty) {
      final task = _queue.removeAt(0);
      try {
        final file = storage.paths.memeFile(task.meme.fileName);
        final thumb = await generator(file);
        // 缩略图与源文件同编码、换扩展名，复用分片目录。
        final code = p.posix.basenameWithoutExtension(task.meme.fileName);
        final relative = await storage.writeThumb(
          code,
          thumb.bytes,
          thumb.extension,
        );
        await dao.setThumbName(task.meme.id, relative);
      } catch (error) {
        AppLogger.warning(
          '缩略图生成失败（第 ${task.attempt + 1} 次）: ${task.meme.fileName}',
        );
        if (task.attempt == 0) {
          // 重试 1 次；仍失败保留 thumb_name = NULL（网格回退原图）。
          _queue.add(_ThumbTask(task.meme, 1));
          continue;
        }
      } finally {
        _queuedOrInFlight.remove(task.meme.id);
      }
    }
  }
}

/// 供测试注入空实现。
final thumbnailQueueProvider = Provider<ThumbnailQueue>((ref) {
  return ThumbnailQueue(
    dao: ref.watch(memeDaoProvider),
    storage: ref.watch(memeStorageProvider),
  );
});
