import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/db/database_providers.dart';
import '../core/logging/app_logger.dart';
import '../core/storage/storage_providers.dart';
import '../core/storage/storage_self_check.dart';
import '../features/import/application/thumbnail_queue.dart';

/// 启动任务抽象（测试注入 no-op）。
abstract interface class StartupTasks {
  Future<void> run();
}

/// 默认启动任务：存储自检 → 缩略图补跑。
///
/// 两个步骤独立兜底，一个失败不阻断另一个；异常不外抛（D-P04）。
class DefaultStartupTasks implements StartupTasks {
  DefaultStartupTasks({required this.selfCheck, required this.thumbnailQueue});

  final StorageSelfCheck selfCheck;
  final ThumbnailQueue thumbnailQueue;

  @override
  Future<void> run() async {
    try {
      final report = await selfCheck.run();
      if (!report.isClean) {
        AppLogger.warning(
          '启动自检：孤儿文件 ${report.orphansDeleted} / 缺失文件 ${report.missingFiles}',
        );
      }
    } catch (error, stackTrace) {
      AppLogger.error('启动自检失败', error, stackTrace);
    }
    try {
      await thumbnailQueue.backfillMissing();
    } catch (error, stackTrace) {
      AppLogger.error('缩略图补跑失败', error, stackTrace);
    }
  }
}

final startupTasksProvider = Provider<StartupTasks>((ref) {
  return DefaultStartupTasks(
    selfCheck: StorageSelfCheck(
      paths: ref.watch(appPathsProvider),
      dao: ref.watch(memeDaoProvider),
    ),
    thumbnailQueue: ref.watch(thumbnailQueueProvider),
  );
});
