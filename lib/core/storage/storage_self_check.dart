import 'dart:io';

import 'package:path/path.dart' as p;

import '../db/daos/meme_dao.dart';
import '../logging/app_logger.dart';
import 'app_paths.dart';

/// 自检报告。
class SelfCheckReport {
  const SelfCheckReport({this.orphansDeleted = 0, this.missingFiles = 0});

  /// 清理的孤儿文件数（修改时间超过 1 小时的未引用文件）。
  final int orphansDeleted;

  /// DB 有记录但磁盘上缺失的文件数（只计数与日志，不删记录）。
  final int missingFiles;

  bool get isClean => orphansDeleted == 0 && missingFiles == 0;
}

/// 存储自检（T-IM-09，data-model §6 兜底）。
///
/// - 孤儿文件仅在修改时间超过 1 小时后删除，避免与在途导入竞争。
/// - 缺失文件只记录日志与计数，不删除数据库记录。
class StorageSelfCheck {
  StorageSelfCheck({required this.paths, required this.dao});

  final AppPaths paths;
  final MemeDao dao;

  Future<SelfCheckReport> run() async {
    var missingFiles = 0;
    final referencedMemes = <String>{};
    final referencedThumbs = <String>{};

    for (final meme in await dao.all()) {
      if (!await paths.memeFile(meme.fileName).exists()) {
        missingFiles += 1;
        AppLogger.warning('库内文件缺失（DB 记录保留）: ${meme.fileName}');
        continue;
      }
      referencedMemes.add(meme.fileName);
      final thumbName = meme.thumbName;
      if (thumbName != null) {
        referencedThumbs.add(thumbName);
      }
    }

    final cutoff = DateTime.now().subtract(const Duration(hours: 1));
    final orphansDeleted = await _deleteOrphans(
          paths.memes,
          referencedMemes,
          cutoff,
        ) +
        await _deleteOrphans(paths.thumbs, referencedThumbs, cutoff);

    final report = SelfCheckReport(
      orphansDeleted: orphansDeleted,
      missingFiles: missingFiles,
    );
    if (!report.isClean) {
      AppLogger.info('存储自检：孤儿 $orphansDeleted / 缺失 $missingFiles');
    }
    return report;
  }

  /// 删除目录下未被引用且修改时间早于 [cutoff] 的文件，返回删除数量。
  Future<int> _deleteOrphans(
    Directory directory,
    Set<String> referenced,
    DateTime cutoff,
  ) async {
    if (!await directory.exists()) {
      return 0;
    }
    var deleted = 0;
    await for (final entity
        in directory.list(recursive: true, followLinks: false)) {
      if (entity is! File) {
        continue;
      }
      final relative = p.posix.relative(entity.path, from: directory.path);
      if (referenced.contains(relative)) {
        continue;
      }
      final stat = await _statOrNull(entity);
      // 修改时间过近的文件可能是正在写入的在途导入，跳过。
      if (stat == null || !stat.modified.isBefore(cutoff)) {
        continue;
      }
      try {
        await entity.delete();
        deleted += 1;
        AppLogger.warning('已清理孤儿文件: $relative');
      } on FileSystemException {
        // 删除失败不阻断自检。
      }
    }
    return deleted;
  }

  Future<FileStat?> _statOrNull(File file) async {
    try {
      return await file.stat();
    } on FileSystemException {
      return null;
    }
  }
}
