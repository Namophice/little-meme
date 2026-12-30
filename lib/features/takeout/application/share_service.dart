import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../../core/db/app_database.dart' show Meme;
import '../../../core/image/share_normalizer.dart';
import '../../../core/image/share_policy.dart';
import '../../../core/logging/app_logger.dart';
import '../../../core/storage/app_paths.dart';
import '../../../core/storage/storage_providers.dart';
import '../../../platform/platform_services.dart';

/// 分享结果（take-out §4.4）：用于决定是否提示“已分享原图，聊天软件可能显示为静图”。
enum ShareOutcome {
  /// 原图已满足规格，直接分享原图。
  original,

  /// 已规格化并分享临时副本。
  normalized,

  /// 规格化失败（或文件超出处理上限），回退分享原图，需提示。
  originalFallback,
}

/// 规格化函数签名（默认后台 isolate，测试注入用）。
typedef ShareNormalizer =
    Future<ShareNormalized> Function(Uint8List source, {required MemeShape shape});

/// 文件存在性检查（默认真实文件系统；widget 测试注入以避免 FakeAsync 挂起）。
typedef ShareFileExists = Future<bool> Function(File file);

/// 临时副本写入（默认写 `<root>/tmp/share/<code>.<ext>`；widget 测试注入）。
typedef ShareTempCopyWriter =
    Future<File> Function(File original, Meme meme, ShareNormalized normalized);

/// 原图字节读取（默认真实文件读取；widget 测试注入以避免 FakeAsync 挂起）。
typedef ShareBytesReader = Future<Uint8List> Function(File file);

/// 分享前准备：判定 → 必要时在 `tmp/share/` 生成规格化副本 → 调起系统分享 →
/// 清理临时副本（Issue #40 / #41）。
///
/// **原图永不改动**；临时副本绝不放在 `cache/share_plus`（share_plus 会把源文件
/// 复制进自己的缓存目录，源文件已位于该目录时会抛 IOException）。
class ShareService {
  ShareService({
    required this.paths,
    required this.platformServices,
    ShareNormalizer? normalizer,
    ShareFileExists? fileExists,
    ShareBytesReader? readBytes,
    ShareTempCopyWriter? writeTempCopy,
    Future<void> Function(File file)? deleteQuietly,
  }) : normalizer = normalizer ?? normalizeForShare,
       _fileExists = fileExists ?? _defaultFileExists,
       _readBytes = readBytes ?? _defaultReadBytes,
       _deleteQuietly = deleteQuietly ?? _defaultDeleteQuietly {
    _writeTempCopy = writeTempCopy ?? _defaultWriteTempCopy;
  }

  final AppPaths paths;
  final PlatformServices platformServices;

  /// 规格化函数（默认走后台 isolate；测试可注入）。
  final ShareNormalizer normalizer;

  final ShareFileExists _fileExists;
  final ShareBytesReader _readBytes;
  final Future<void> Function(File file) _deleteQuietly;
  late final ShareTempCopyWriter _writeTempCopy;

  /// 临时副本子目录名：`<root>/tmp/share/`。
  static const String shareTempDirName = 'share';

  /// 分享目录里单个副本的保留时长：超过即视为上次分享留下的残留。
  static const Duration staleShareTempAge = Duration(hours: 1);

  static Future<bool> _defaultFileExists(File file) => file.exists();

  static Future<Uint8List> _defaultReadBytes(File file) => file.readAsBytes();

  /// 准备并分享 [meme]，返回结果分类；系统分享失败时异常原样抛出。
  Future<ShareOutcome> share(Meme meme) async {
    final original = paths.memeFile(meme.fileName);
    if (!await _fileExists(original)) {
      throw FileSystemException('分享文件不存在', original.path);
    }

    final needs = SharePolicy.needsNormalization(
      format: meme.format,
      isAnimated: meme.isAnimated,
      width: meme.width,
      height: meme.height,
      byteSize: meme.byteSize,
    );
    if (!needs) {
      // 原图已在规格内：零拷贝直发。
      await platformServices.shareImage(original.path);
      return ShareOutcome.original;
    }

    final ShareNormalized normalized;
    try {
      normalized = await _normalize(original, meme);
    } on FileSystemException {
      rethrow;
    } catch (error) {
      // 规格化本身失败不影响分享：回退原图并提示。
      AppLogger.warning('分享规格化失败，回退原图：${meme.fileName}，$error');
      await platformServices.shareImage(original.path);
      return ShareOutcome.originalFallback;
    }

    if (normalized.isFailed) {
      AppLogger.warning('分享规格化未达标，回退原图：${meme.fileName}，${normalized.reason}');
      await platformServices.shareImage(original.path);
      return ShareOutcome.originalFallback;
    }

    if (!normalized.isConverted) {
      // 解码后发现原图本就达标（例如帧数 / 时长已在范围内）。
      await platformServices.shareImage(original.path);
      return ShareOutcome.original;
    }

    final File temp;
    try {
      temp = await _writeTempCopy(original, meme, normalized);
    } catch (error) {
      AppLogger.warning('分享副本写入失败，回退原图：${meme.fileName}，$error');
      await platformServices.shareImage(original.path);
      return ShareOutcome.originalFallback;
    }

    try {
      await platformServices.shareImage(temp.path);
    } finally {
      // 分享面板拉起后清理副本；失败仅记日志，`tmp/` 另有兜底清理。
      await _deleteQuietly(temp);
    }
    return ShareOutcome.normalized;
  }

  Future<ShareNormalized> _normalize(File original, Meme meme) async {
    final bytes = await _readBytes(original);
    return normalizer(
      bytes,
      shape: MemeShape(
        format: meme.format,
        isAnimated: meme.isAnimated,
        width: meme.width,
        height: meme.height,
        byteSize: meme.byteSize,
      ),
    );
  }

  /// 写临时副本：保留 `<code>.<ext>` 文件名与扩展名，落在 `<root>/tmp/share/`。
  Future<File> _defaultWriteTempCopy(
    File original,
    Meme meme,
    ShareNormalized normalized,
  ) async {
    final directory = await _shareTempDirectory();
    final code = p.basenameWithoutExtension(original.path);
    final extension =
        normalized.extension ?? p.extension(original.path).replaceFirst('.', '');
    final target = File(p.join(directory.path, '$code.$extension'));
    final bytes = normalized.bytes;
    if (bytes == null) {
      throw StateError('规格化结果缺少字节');
    }
    await target.writeAsBytes(bytes, flush: true);
    return target;
  }

  Future<Directory> _shareTempDirectory() async {
    final directory = Directory(p.join(paths.tmp.path, shareTempDirName));
    await directory.create(recursive: true);
    await _removeStaleCopies(directory);
    return directory;
  }

  /// 清掉上次分享遗留的副本（超过 [staleShareTempAge]）；失败不影响本次分享。
  Future<void> _removeStaleCopies(Directory directory) async {
    final cutoff = DateTime.now().subtract(staleShareTempAge);
    try {
      await for (final entity in directory.list(followLinks: false)) {
        if (entity is! File) {
          continue;
        }
        final stat = await entity.stat();
        if (stat.modified.isBefore(cutoff)) {
          await _deleteQuietly(entity);
        }
      }
    } on FileSystemException catch (error) {
      AppLogger.warning('分享临时目录清理失败：$error');
    }
  }

  static Future<void> _defaultDeleteQuietly(File file) async {
    try {
      if (await file.exists()) {
        await file.delete();
      }
    } on FileSystemException catch (error) {
      AppLogger.warning('分享临时副本删除失败，留待下次清理：${file.path}，$error');
    }
  }
}

final shareServiceProvider = Provider<ShareService>(
  (ref) => ShareService(
    paths: ref.watch(appPathsProvider),
    platformServices: ref.watch(platformServicesProvider),
  ),
);
