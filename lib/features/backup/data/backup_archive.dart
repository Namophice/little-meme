import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:path/path.dart' as p;

import '../domain/backup_error_code.dart';
import '../domain/backup_models.dart';
import 'archive_stream_extractor.dart';
import 'backup_file_integrity.dart';

/// 备份归档的写入 / 读取与校验（cloud-sync S-SYNC-02 / FR-SYNC-06）。
///
/// 归档为 ZIP：根目录 `manifest.json` + `memes/<相对路径>`。原图以 Store
/// （不压缩）写入以减少 CPU，`manifest.json` 使用默认 deflate。
class BackupArchive {
  const BackupArchive._();

  static const String manifestName = 'manifest.json';
  static const String memesPrefix = 'memes/';

  /// 把 [manifest] 与 `memesDir` 下的原图打包写入 [target]。
  ///
  /// [onProgress] 以「已写字节 / 总字节」回传（仅统计原图字节，manifest 忽略）。
  /// 引用的原图缺失时抛 [BackupException]（missingSourceFile），不产出半成品。
  static Future<void> writeArchive({
    required File target,
    required BackupManifest manifest,
    required Directory memesDir,
    void Function(int written, int total)? onProgress,
    bool Function()? isCancelled,
  }) async {
    final totalBytes = manifest.memes.fold<int>(
      0,
      (sum, meme) => sum + meme.byteSize,
    );

    final encoder = ZipFileEncoder();
    var written = 0;
    try {
      encoder.create(target.path);
      encoder.addArchiveFile(
        ArchiveFile.string(manifestName, manifest.toJson()),
      );
      for (final meme in manifest.memes) {
        if (isCancelled?.call() ?? false) {
          throw const BackupException(BackupErrorCode.cancelled, '已取消');
        }
        final file = File(p.join(memesDir.path, meme.fileName));
        if (!await file.exists()) {
          throw BackupException(
            BackupErrorCode.missingSourceFile,
            '原图缺失：${meme.fileName}',
          );
        }
        // 打包前以磁盘实际内容校验大小与哈希（issue #30：坏原图不得进入新备份）。
        final before = await readBackupFileIntegrity(file);
        if (before.byteSize != meme.byteSize ||
            before.contentHash != meme.contentHash) {
          throw BackupException(
            BackupErrorCode.sourceFileCorrupted,
            '原图内容与记录不一致：${meme.fileName}',
          );
        }
        await encoder.addFile(
          file,
          '$memesPrefix${meme.fileName}',
          ZipFileEncoder.store,
        );
        // 打包期间文件状态未变化，避免把写到一半的新内容打进备份。
        final after = await readBackupFileIntegrity(file);
        if (after.byteSize != before.byteSize ||
            after.contentHash != before.contentHash) {
          throw BackupException(
            BackupErrorCode.sourceFileCorrupted,
            '原图在备份期间被修改：${meme.fileName}',
          );
        }
        written += meme.byteSize;
        onProgress?.call(written, totalBytes);
      }
      await encoder.close();
    } catch (error) {
      // 失败时关闭编码器并删除未完成的归档，避免留下半成品。
      try {
        await encoder.close();
      } catch (_) {}
      await _deleteQuietly(target);
      if (error is BackupException) {
        rethrow;
      }
      rethrow;
    }
  }

  /// 读取并校验 [archiveFile]，把原图解压到 [stageDir]/memes 下。
  ///
  /// 校验项：ZIP CRC、`manifest.json` 合法性、format / formatVersion /
  /// schemaVersion 兼容、路径安全（拒绝绝对路径与 `..`）、记录唯一性、逐张原图
  /// SHA-256 与 manifest 一致。任一项失败抛 [BackupException]，不写入目标目录。
  ///
  /// I49：[entryFilter] 非 null 时只解压并校验通过谓词的条目（恢复时只导入
  /// 收藏部分，旧包内未收藏图片静默忽略、不报错，D-I49-10）；返回的
  /// [BackupManifest] 的 `memes` 即该子集，与已解压的原图一一对应。
  static Future<BackupManifest> readAndExtract({
    required File archiveFile,
    required Directory stageDir,
    required int currentSchemaVersion,
    bool Function(BackupMemeEntry entry)? entryFilter,
    void Function(int processed, int total)? onProgress,
    bool Function()? isCancelled,
  }) async {
    final Archive archive;
    InputFileStream? input;
    try {
      input = InputFileStream(archiveFile.path);
      archive = ZipDecoder().decodeStream(
        input,
        verify: true,
        throwOnError: true,
      );
    } on Exception {
      throw const BackupException(
        BackupErrorCode.invalidArchive,
        '归档损坏或不是合法 ZIP',
      );
    } finally {
      // 关闭输入句柄，避免 Windows 上残留文件句柄导致后续覆盖 / 删除失败。
      input?.closeSync();
    }

    BackupManifest? manifest;
    final entriesByPath = <String, ArchiveFile>{};
    for (final file in archive.files) {
      if (!file.isFile) {
        continue;
      }
      final name = file.name.replaceAll(r'\', '/');
      if (name == manifestName) {
        manifest = _parseManifest(file);
      } else if (name.startsWith(memesPrefix)) {
        entriesByPath[name] = file;
      } else {
        throw BackupException(
          BackupErrorCode.invalidArchive,
          '未知归档项：$name',
        );
      }
    }

    if (manifest == null) {
      throw const BackupException(
        BackupErrorCode.invalidArchive,
        '缺少 manifest.json',
      );
    }
    _validateCompatibility(manifest, currentSchemaVersion);
    _validateUniqueness(manifest);
    _validateEntryNames(manifest);

    // I49：只处理需要导入的条目子集（旧包内未收藏图片静默忽略）。
    final selected = entryFilter == null
        ? manifest.memes
        : [
            for (final meme in manifest.memes)
              if (entryFilter(meme)) meme,
          ];

    // 待导入条目中的每张原图都必须在归档中存在。
    for (final meme in selected) {
      if (!entriesByPath.containsKey('$memesPrefix${meme.fileName}')) {
        throw BackupException(
          BackupErrorCode.invalidArchive,
          '归档缺少原图：${meme.fileName}',
        );
      }
    }

    final total = selected.length;
    var processed = 0;
    for (final meme in selected) {
      if (isCancelled?.call() ?? false) {
        throw const BackupException(BackupErrorCode.cancelled, '已取消');
      }
      final entry = entriesByPath['$memesPrefix${meme.fileName}']!;
      final target = File(p.join(stageDir.path, memesPrefix, meme.fileName));
      await target.parent.create(recursive: true);
      await _streamExtract(entry, target);
      // 以磁盘实际内容复核（issue #30）：仅靠流式哈希不足以发现落盘损坏。
      final integrity = await readBackupFileIntegrity(target);
      if (integrity.byteSize != meme.byteSize) {
        throw BackupException(
          BackupErrorCode.invalidArchive,
          '原图大小不一致：${meme.fileName}',
        );
      }
      if (integrity.contentHash != meme.contentHash) {
        throw BackupException(
          BackupErrorCode.hashMismatch,
          '原图哈希不一致：${meme.fileName}',
        );
      }
      processed += 1;
      onProgress?.call(processed, total);
    }

    return entryFilter == null ? manifest : manifest.withMemes(selected);
  }

  static BackupManifest _parseManifest(ArchiveFile file) {
    final bytes = file.readBytes();
    if (bytes == null || bytes.isEmpty) {
      throw const BackupException(
        BackupErrorCode.invalidArchive,
        'manifest.json 为空',
      );
    }
    final String source;
    try {
      source = utf8.decode(bytes);
    } on Exception {
      throw const BackupException(
        BackupErrorCode.invalidArchive,
        'manifest.json 无法解码',
      );
    }
    try {
      return BackupManifest.fromJsonString(source);
    } on FormatException catch (error) {
      throw BackupException(
        BackupErrorCode.invalidArchive,
        'manifest.json 不合法：${error.message}',
      );
    }
  }

  static void _validateCompatibility(
    BackupManifest manifest,
    int currentSchemaVersion,
  ) {
    if (!manifest.isSupportedFormatVersion) {
      throw const BackupException(
        BackupErrorCode.unsupportedFormat,
        '备份文件格式版本不受支持',
      );
    }
    if (manifest.schemaVersion > currentSchemaVersion) {
      throw BackupException(
        BackupErrorCode.schemaTooNew,
        '备份由更新版本创建，当前应用无法恢复',
      );
    }
  }

  static void _validateUniqueness(BackupManifest manifest) {
    final hashes = <String>{};
    final files = <String>{};
    final tagNames = <String>{};
    for (final meme in manifest.memes) {
      if (!hashes.add(meme.contentHash)) {
        throw const BackupException(
          BackupErrorCode.duplicateEntry,
          'contentHash 重复',
        );
      }
      if (!files.add(meme.fileName)) {
        throw const BackupException(
          BackupErrorCode.duplicateEntry,
          'fileName 重复',
        );
      }
      final seenTags = <String>{};
      for (final name in meme.tagNames) {
        if (!seenTags.add(name)) {
          throw const BackupException(
            BackupErrorCode.duplicateEntry,
            '表情标签重复',
          );
        }
      }
    }
    for (final tag in manifest.tags) {
      if (!tagNames.add(tag.name)) {
        throw const BackupException(
          BackupErrorCode.duplicateEntry,
          '标签名重复',
        );
      }
    }
    // 表情引用的标签必须在标签列表中存在。
    final knownTags = tagNames;
    for (final meme in manifest.memes) {
      for (final name in meme.tagNames) {
        if (!knownTags.contains(name)) {
          throw BackupException(
            BackupErrorCode.invalidArchive,
            '表情 ${meme.fileName} 引用了未知标签 $name',
          );
        }
      }
    }
  }

  static void _validateEntryNames(BackupManifest manifest) {
    for (final meme in manifest.memes) {
      _requireSafeRelative(meme.fileName);
    }
  }

  /// 相对 `memes/` 的路径必须安全：非空、POSIX 相对、无 `..` 段、无绝对前缀。
  static void _requireSafeRelative(String path) {
    if (path.isEmpty || path.startsWith('/') || path.startsWith(r'\')) {
      throw BackupException(
        BackupErrorCode.pathTraversal,
        '非法路径：$path',
      );
    }
    final segments = path.replaceAll(r'\', '/').split('/');
    if (segments.any((segment) => segment == '..' || segment.isEmpty)) {
      throw BackupException(
        BackupErrorCode.pathTraversal,
        '非法路径：$path',
      );
    }
  }

  /// 把归档条目流式写入 [target]。
  static Future<void> _streamExtract(
    ArchiveFile entry,
    File target,
  ) async {
    final input = entry.getContent();
    if (input == null) {
      throw const BackupException(
        BackupErrorCode.invalidArchive,
        '归档条目内容不可读',
      );
    }
    final sink = target.openWrite();
    await extractArchiveStream(input, sink);
  }

  static Future<void> _deleteQuietly(File file) async {
    try {
      if (await file.exists()) {
        await file.delete();
      }
    } on FileSystemException {
      // 忽略，留待启动自检兜底。
    }
  }
}
