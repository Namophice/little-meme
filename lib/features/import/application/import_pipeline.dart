import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:sqlite3/sqlite3.dart' show SqliteException;

import '../../../core/db/app_database.dart' show Meme, MemesCompanion;
import '../../../core/db/daos/meme_dao.dart';
import '../../../core/hashing/image_format_sniffer.dart';
import '../../../core/hashing/sha256_stream.dart';
import '../../../core/image/image_probe.dart';
import '../../../core/storage/meme_code.dart';
import '../../../core/storage/meme_storage.dart';
import '../domain/cancel_token.dart';
import '../domain/import_models.dart';

/// 注入时钟，便于测试固定 importedAt。
typedef ImportClock = DateTime Function();

/// 魔数嗅探读取的文件头字节数（D-P08）。
const int _headerBytes = 4 * 1024;

/// SQLite 唯一键冲突（SQLITE_CONSTRAINT_UNIQUE）。
const int _sqliteConstraintUnique = 2067;

/// 单文件处理抽象；[ImportPipeline] 实现之，任务层依赖抽象便于测试。
abstract interface class ImportProcessor {
  Future<ImportItemResult> process(
    ImportCandidate candidate, {
    required CancelToken cancel,
    Future<void> Function(Meme meme)? onImported,
  });
}

/// 单文件导入流水线（设计 §7.2）。
///
/// 单遍完成：读源文件 → 写 tmp + 流式哈希 + 保留文件头 → 嗅探 → 查重 →
/// 解码探测 → 移动入库 → 插入数据库。
class ImportPipeline implements ImportProcessor {
  ImportPipeline({
    required this.dao,
    required this.storage,
    required this.now,
  });

  final MemeDao dao;
  final MemeStorage storage;
  final ImportClock now;

  /// 处理单个候选；[onImported] 在成功入库后回调（缩略图入队）。
  @override
  Future<ImportItemResult> process(
    ImportCandidate candidate, {
    required CancelToken cancel,
    Future<void> Function(Meme meme)? onImported,
  }) async {
    cancel.throwIfCanceled();
    final before = await _statOrNull(candidate.sourcePath);
    if (before == null) {
      return const ImportItemResult.failed(ImportFailureCode.notFound);
    }

    File? temp;
    try {
      // 单遍复制 + 哈希 + 文件头。
      temp = await storage.createTempFile();
      final accumulator = Sha256Accumulator();
      final header = <int>[];
      final sink = temp.openWrite();
      try {
        await for (final chunk in File(candidate.sourcePath).openRead()) {
          cancel.throwIfCanceled();
          accumulator.add(chunk);
          sink.add(chunk);
          if (header.length < _headerBytes) {
            final rest = _headerBytes - header.length;
            header.addAll(chunk.take(rest));
          }
        }
        await sink.close();
      } catch (_) {
        await sink.close();
        rethrow;
      }
      final hash = await accumulator.finish();

      // 复制前后 stat 不一致 → 源文件变化。
      final after = await _statOrNull(candidate.sourcePath);
      if (after == null) {
        return const ImportItemResult.failed(ImportFailureCode.notFound);
      }
      if (after.size != before.size ||
          after.modified != before.modified) {
        await storage.deleteQuietly(temp);
        return const ImportItemResult.failed(ImportFailureCode.sourceChanged);
      }

      // 魔数嗅探：白名单外的内容计入 unsupportedFormat。
      final signature = sniffImageHeader(_asHeader(header));
      if (signature == null) {
        await storage.deleteQuietly(temp);
        return const ImportItemResult.failed(
          ImportFailureCode.unsupportedFormat,
        );
      }
      final format = signature.format;

      // 查重：内容哈希已在库中 → 跳过并返回既有记录（D-OS-14）。
      final existing = await dao.findByHash(hash);
      if (existing != null) {
        await storage.deleteQuietly(temp);
        return ImportItemResult.skipped(meme: existing);
      }

      // 解码探测：失败 / 超限不入库（isAnimated 以探测为准）。
      final ImageProbeResult probeResult;
      try {
        final probed = await probe(temp);
        if (probed == null) {
          await storage.deleteQuietly(temp);
          return const ImportItemResult.failed(ImportFailureCode.corruptedFile);
        }
        probeResult = probed;
      } on ImageTooLargeException {
        await storage.deleteQuietly(temp);
        return const ImportItemResult.failed(ImportFailureCode.tooLarge);
      }

      cancel.throwIfCanceled();

      // 移动入库（tmp 与 memes 同卷，rename 不跨盘）。
      final code = newMemeCode(now: now());
      final relativePath = await storage.moveIntoLibrary(
        temp,
        code,
        fileExtensionFor(format),
      );

      // 入库；唯一键冲突（并发导入同一文件）按重复处理并清理刚落盘文件。
      try {
        final id = await dao.insertMeme(
          MemesCompanion.insert(
            fileName: relativePath,
            contentHash: hash,
            format: fileExtensionFor(format),
            isAnimated: Value(probeResult.isAnimated),
            width: probeResult.width,
            height: probeResult.height,
            byteSize: after.size,
            importedAt: now().millisecondsSinceEpoch,
          ),
        );
        final importedMeme = Meme(
          id: id,
          fileName: relativePath,
          thumbName: null,
          contentHash: hash,
          format: fileExtensionFor(format),
          isAnimated: probeResult.isAnimated,
          width: probeResult.width,
          height: probeResult.height,
          byteSize: after.size,
          importedAt: now().millisecondsSinceEpoch,
          favoritedAt: null,
        );
        await _notifyImported(onImported, importedMeme);
        return ImportItemResult.succeeded(meme: importedMeme);
      } on SqliteException catch (error) {
        if (error.extendedResultCode == _sqliteConstraintUnique) {
          await storage.deleteQuietly(storage.paths.memeFile(relativePath));
          final existing = await dao.findByHash(hash);
          return ImportItemResult.skipped(meme: existing);
        }
        rethrow;
      }
    } on ImportCanceledException {
      await storage.deleteQuietly(temp);
      rethrow;
    } on FileSystemException catch (error) {
      await storage.deleteQuietly(temp);
      return ImportItemResult.failed(failureCodeFor(error));
    } on ImageTooLargeException {
      await storage.deleteQuietly(temp);
      return const ImportItemResult.failed(ImportFailureCode.tooLarge);
    } on SqliteException catch (_) {
      await storage.deleteQuietly(temp);
      return const ImportItemResult.failed(ImportFailureCode.dbError);
    } catch (_) {
      await storage.deleteQuietly(temp);
      return const ImportItemResult.failed(ImportFailureCode.unknown);
    }
  }

  Future<void> _notifyImported(
    Future<void> Function(Meme meme)? onImported,
    Meme meme,
  ) async {
    if (onImported == null) {
      return;
    }
    try {
      await onImported(meme);
    } catch (_) {
      // 缩略图入队失败不影响导入结果。
    }
  }

  Future<FileStat?> _statOrNull(String path) async {
    try {
      final stat = await File(path).stat();
      // 某些挂载盘（如 drvfs）对不存在的路径返回 size=-1 而不是抛错。
      if (stat.type == FileSystemEntityType.notFound) {
        return null;
      }
      return stat;
    } on FileSystemException {
      return null;
    }
  }

  Uint8List _asHeader(List<int> header) => Uint8List.fromList(header);
}

/// 把底层异常映射为错误码（设计 §6.4）；公开以便单元测试。
ImportFailureCode failureCodeFor(Object error) {
  if (error is FileSystemException) {
    final osCode = error.osError?.errorCode;
    if (osCode == null) {
      return ImportFailureCode.unknown;
    }
    final isWindows = Platform.isWindows;
    // 权限：Linux EACCES(13) / EPERM(1)；Windows ERROR_ACCESS_DENIED(5)。
    if ((!isWindows && (osCode == 13 || osCode == 1)) ||
        (isWindows && osCode == 5)) {
      return ImportFailureCode.permissionDenied;
    }
    // 文件不存在：两平台同为 2。
    if (osCode == 2) {
      return ImportFailureCode.notFound;
    }
    // 磁盘满：Linux ENOSPC(28)；Windows ERROR_DISK_FULL(112)/HANDLE(39)。
    if ((!isWindows && osCode == 28) ||
        (isWindows && (osCode == 112 || osCode == 39))) {
      return ImportFailureCode.diskFull;
    }
  }
  if (error is SqliteException) {
    return ImportFailureCode.dbError;
  }
  return ImportFailureCode.unknown;
}
