import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/app_database.dart';
import '../../../core/db/database_providers.dart';
import '../../../core/logging/app_logger.dart';
import '../../../core/storage/meme_storage.dart';
import '../../../core/storage/storage_providers.dart';
import '../../../platform/platform_services.dart';
import 'library_filter_controller.dart';
import 'library_selection_controller.dart';

/// 库页批量动作（T-M3-02 / T-M3-06）：收藏、删除、批量标签、随机抽取。
///
/// 通过 Provider 暴露接口，widget 测试可注入 fake。
abstract interface class MemeActions {
    /// 收藏：仅对未收藏项写入当前时间（D-M3-04）。
    Future<void> favorite(Iterable<int> ids);

    /// 取消收藏。
    Future<void> unfavorite(Iterable<int> ids);

    /// 删除表情：数据库事务（含空标签清理）→ 尽力删文件（D-M3-12）。
    Future<void> deleteMemes(Iterable<int> ids);

    /// 批量标签：单事务先追加后移除，末尾清理空标签（D-M3-13）。
    Future<void> applyTagChanges({
        required Iterable<int> memeIds,
        required Iterable<int> addTagIds,
        required Iterable<int> removeTagIds,
    });

    /// 随机抽一张：从当前筛选全量结果随机取 1 张复制原图（D-M3-03）。
    ///
    /// 返回是否实际复制；筛选无结果时返回 false，不触发复制。
    Future<bool> copyRandom();
}

final memeActionsProvider = Provider<MemeActions>((ref) => DbMemeActions(ref));

/// 基于数据库与平台服务的实现；失败记日志后抛出，由 UI 提示。
class DbMemeActions implements MemeActions {
    DbMemeActions(this._ref);

    final Ref _ref;

    AppDatabase get _db => _ref.read(appDatabaseProvider);

    MemeStorage get _storage => _ref.read(memeStorageProvider);

    @override
    Future<void> favorite(Iterable<int> ids) async {
        final idList = ids.toList(growable: false);
        if (idList.isEmpty) {
            return;
        }
        try {
            await _db.memeDao.favoriteByIds(
                idList,
                DateTime.now().toUtc().millisecondsSinceEpoch,
            );
        } catch (error, stackTrace) {
            AppLogger.error('收藏失败', error, stackTrace);
            rethrow;
        }
    }

    @override
    Future<void> unfavorite(Iterable<int> ids) async {
        final idList = ids.toList(growable: false);
        if (idList.isEmpty) {
            return;
        }
        try {
            await _db.memeDao.unfavoriteByIds(idList);
        } catch (error, stackTrace) {
            AppLogger.error('取消收藏失败', error, stackTrace);
            rethrow;
        }
        // 「仅收藏」视图取消收藏后条目不再符合筛选，移出选中集（§2.6）。
        if (_ref.read(libraryFilterControllerProvider).onlyFavorites) {
            _ref
                .read(librarySelectionControllerProvider.notifier)
                .removeIds(idList);
        }
    }

    @override
    Future<void> deleteMemes(Iterable<int> ids) async {
        final idList = ids.toList(growable: false);
        if (idList.isEmpty) {
            return;
        }
        // 先取文件名：删除记录后无从查询（D-M3-12）。
        final memes = await _db.memeDao.findByIds(idList);
        try {
            await _db.transaction(() async {
                await _db.memeDao.deleteByIds(idList);
                await _db.tagDao.purgeEmptyTags();
            });
        } catch (error, stackTrace) {
            // 事务失败：不删除任何文件，保留选中集（D-M3-12）。
            AppLogger.error('删除表情记录失败', error, stackTrace);
            rethrow;
        }
        // 事务提交后尽力删文件：缺失忽略、失败记日志，孤儿文件由启动自检兜底。
        final paths = _ref.read(appPathsProvider);
        for (final meme in memes) {
            await _storage.deleteQuietly(paths.memeFile(meme.fileName));
            final thumbName = meme.thumbName;
            if (thumbName != null) {
                await _storage.deleteQuietly(paths.thumbFile(thumbName));
            }
        }
        await _pruneDanglingFilterTags();
        _ref
            .read(librarySelectionControllerProvider.notifier)
            .removeIds(idList);
    }

    @override
    Future<void> applyTagChanges({
        required Iterable<int> memeIds,
        required Iterable<int> addTagIds,
        required Iterable<int> removeTagIds,
    }) async {
        final memeList = memeIds.toList(growable: false);
        final addList = addTagIds.toList(growable: false);
        final removeList = removeTagIds.toList(growable: false);
        if (memeList.isEmpty || (addList.isEmpty && removeList.isEmpty)) {
            return;
        }
        try {
            await _db.transaction(() async {
                // 先追加后移除（D-M3-13），末尾清理空标签。
                for (final tagId in addList) {
                    await _db.tagDao.attachToMemes(
                        memeIds: memeList,
                        tagId: tagId,
                    );
                }
                for (final tagId in removeList) {
                    await _db.tagDao.detachFromMemes(
                        memeIds: memeList,
                        tagId: tagId,
                    );
                }
                await _db.tagDao.purgeEmptyTags();
            });
        } catch (error, stackTrace) {
            AppLogger.error('批量标签提交失败', error, stackTrace);
            rethrow;
        }
        await _pruneDanglingFilterTags();
    }

    @override
    Future<bool> copyRandom() async {
        final filter =
            _ref.read(libraryFilterControllerProvider).toMemeFilter();
        final meme = await _db.memeDao.pickRandom(filter);
        if (meme == null) {
            return false;
        }
        final original = _ref
            .read(appPathsProvider)
            .memeFile(meme.fileName)
            .path;
        try {
            await _ref.read(platformServicesProvider).copyImage(original);
            return true;
        } catch (error, stackTrace) {
            AppLogger.error('随机复制失败', error, stackTrace);
            rethrow;
        }
    }

    /// 空标签清理后丢弃筛选选中集里的悬空标签 id（A-M3-07）。
    Future<void> _pruneDanglingFilterTags() async {
        final existingIds = (await _db.tagDao.allTagIds()).toSet();
        _ref
            .read(libraryFilterControllerProvider.notifier)
            .retainTags(existingIds);
    }
}
