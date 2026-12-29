import 'dart:io';

import 'package:path/path.dart' as p;

import '../domain/cancel_token.dart';
import '../domain/import_models.dart';
import '../domain/import_source.dart';

/// 支持的扩展名白名单（大小写不敏感；内容仍以魔数为准）。
const Set<String> _supportedExtensions = {
  'png',
  'jpg',
  'jpeg',
  'webp',
  'gif',
  'apng',
};

/// 每扫描多少个条目检查一次取消（设计 §7.1）。
const int _cancelCheckInterval = 512;

/// 扫描进度回调的最小间隔（毫秒，FR-PDG-03：界面实时展示已扫描条目数）。
const int _progressThrottleMs = 100;

/// 数据根目录下需要排除的自有子目录（防止把库内文件再次导入）。
const Set<String> _reservedRootDirectories = {'memes', 'thumbs', 'tmp'};

/// 目录扫描器（设计 §7.1）。
///
/// 只做 stat 与路径遍历，不读图片内容，保证确认页快速出现。
class ImportScanner {
  const ImportScanner();

  /// 扫描来源并返回候选列表；[onProgress] 每 512 个条目回调一次。
  ///
  /// 根目录不可读时抛出 [FileSystemException]（由控制器转为 scanError）；
  /// 子目录不可读只记 [ScanWarning]。
  Future<ImportScanResult> scan(
    ImportSource source,
    ImportOptions options,
    CancelToken cancel, {
    void Function(ScanProgress progress)? onProgress,
  }) {
    return switch (source) {
      DirectoryImportSource(:final path) => _scanDirectory(
        path,
        recursive: options.includeSubdirectories,
        cancel: cancel,
        onProgress: onProgress,
      ),
      FilesImportSource(:final paths) => _scanFiles(
        paths,
        cancel: cancel,
        onProgress: onProgress,
      ),
    };
  }

  Future<ImportScanResult> _scanDirectory(
    String rootPath, {
    required bool recursive,
    required CancelToken cancel,
    required void Function(ScanProgress)? onProgress,
  }) async {
    cancel.throwIfCanceled();
    final candidates = <ImportCandidate>[];
    final warnings = <ScanWarning>[];
    var scannedCount = 0;
    var lastReportAt = 0;
    final stopwatch = Stopwatch()..start();

    void reportProgress(String? currentName) {
      scannedCount++;
      if (scannedCount % _cancelCheckInterval == 0) {
        cancel.throwIfCanceled();
      }
      final elapsed = stopwatch.elapsedMilliseconds;
      if (onProgress != null && elapsed - lastReportAt >= _progressThrottleMs) {
        lastReportAt = elapsed;
        onProgress(
          ScanProgress(scannedCount: scannedCount, currentName: currentName),
        );
      }
    }

    // 栈式遍历；目录符号链接不跟随（followLinks: false）。
    final pendingDirs = <String>[rootPath];
    while (pendingDirs.isNotEmpty) {
      cancel.throwIfCanceled();
      final dirPath = pendingDirs.removeLast();
      List<FileSystemEntity> entities;
      try {
        entities = await Directory(dirPath)
            .list(followLinks: false)
            .toList();
      } on FileSystemException {
        if (dirPath == rootPath) {
          rethrow;
        }
        warnings.add(ScanWarning('无法读取目录: $dirPath'));
        continue;
      }

      for (final entity in entities) {
        reportProgress(entity.path);
        final type = await FileSystemEntity.type(
          entity.path,
          followLinks: false,
        );
        final name = p.basename(entity.path);
        if (type == FileSystemEntityType.directory) {
          if (recursive && !_isExcludedDirectory(name, isRoot: dirPath == rootPath)) {
            pendingDirs.add(entity.path);
          }
        } else if (type == FileSystemEntityType.file &&
            !name.startsWith('.') &&
            _isSupportedName(name)) {
          final stat = await _statOrNull(entity.path);
          if (stat == null) {
            continue;
          }
          candidates.add(
            ImportCandidate(
              sourcePath: entity.path,
              displayName: name,
              byteSize: stat.size,
            ),
          );
        }
      }
    }
    return ImportScanResult(candidates: candidates, warnings: warnings);
  }

  Future<ImportScanResult> _scanFiles(
    List<String> filePaths, {
    required CancelToken cancel,
    required void Function(ScanProgress)? onProgress,
  }) async {
    cancel.throwIfCanceled();
    final candidates = <ImportCandidate>[];
    final warnings = <ScanWarning>[];
    var lastReportAt = 0;
    final stopwatch = Stopwatch()..start();

    for (final filePath in filePaths) {
      cancel.throwIfCanceled();
      final name = p.basename(filePath);
      // 白名单外的文件不计入总数也不计失败（设计 §7.1）。
      if (!_isSupportedName(name)) {
        continue;
      }
      final stat = await _statOrNull(filePath);
      if (stat == null) {
        warnings.add(ScanWarning('文件不存在或无法访问: $filePath'));
        continue;
      }
      candidates.add(
        ImportCandidate(
          sourcePath: filePath,
          displayName: name,
          byteSize: stat.size,
        ),
      );
      final elapsed = stopwatch.elapsedMilliseconds;
      if (onProgress != null && elapsed - lastReportAt >= _progressThrottleMs) {
        lastReportAt = elapsed;
        onProgress(
          ScanProgress(
            scannedCount: candidates.length,
            currentName: name,
          ),
        );
      }
    }
    return ImportScanResult(candidates: candidates, warnings: warnings);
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

  bool _isSupportedName(String name) {
    final dot = name.lastIndexOf('.');
    if (dot <= 0 || dot == name.length - 1) {
      return false;
    }
    return _supportedExtensions.contains(name.substring(dot + 1).toLowerCase());
  }

  bool _isExcludedDirectory(String name, {required bool isRoot}) {
    if (name.startsWith('.')) {
      return true;
    }
    if (name == r'$RECYCLE.BIN' || name == 'System Volume Information') {
      return true;
    }
    return isRoot && _reservedRootDirectories.contains(name);
  }
}
