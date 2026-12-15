import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/database_providers.dart';
import '../../../core/logging/app_logger.dart';
import '../../library/application/library_filter_controller.dart';

/// 标签名校验失败原因（UI 映射 inline 文案）。
enum TagNameError { empty, tooLong, duplicate }

/// 标签名校验失败（trim 后 1–64 字符、精确匹配查重，A-M3-05）。
class TagNameException implements Exception {
    TagNameException(this.error);

    final TagNameError error;

    @override
    String toString() => 'TagNameException(${error.name})';
}

/// 标签管理动作（T-M3-10）：新建 / 改色 / 重命名 / 合并 / 删除，
/// 与库页筛选状态联动（A-M3-07）。
abstract interface class TagManagement {
    /// 新建标签（默认无颜色）；失败抛 [TagNameException]。
    Future<int> createTag(String name, {int? color});

    /// 改色；`null` = 无颜色（D-M3-07）。
    Future<void> setTagColor(int id, int? color);

    /// 重命名；同名冲突由 UI 确认后改调 [mergeTags]（D-M3-11）。
    Future<void> renameTag(int id, String name);

    /// 合并：源标签关联搬到目标后删除源标签，返回合并前源关联数。
    Future<int> mergeTags(int sourceId, int targetId);

    /// 删除标签（仅解关联，不动表情），并从筛选选中集移除。
    Future<void> deleteTag(int id);
}

final tagManagementProvider = Provider<TagManagement>(
    (ref) => DbTagManagement(ref),
);

/// 基于 DAO 的实现；失败记日志后抛出，由 UI 提示。
class DbTagManagement implements TagManagement {
    DbTagManagement(this._ref);

    final Ref _ref;

    @override
    Future<int> createTag(String name, {int? color}) async {
        final trimmed = name.trim();
        final error = _validate(trimmed);
        if (error != null) {
            throw TagNameException(error);
        }
        final tagDao = _ref.read(tagDaoProvider);
        // 重名直接返回错误（A-M3-05 精确匹配）；调用方可先命中已有标签。
        if (await tagDao.findByName(trimmed) != null) {
            throw TagNameException(TagNameError.duplicate);
        }
        try {
            return await tagDao.createTag(name: trimmed, color: color);
        } catch (error, stackTrace) {
            AppLogger.error('新建标签失败', error, stackTrace);
            rethrow;
        }
    }

    @override
    Future<void> setTagColor(int id, int? color) async {
        try {
            await _ref.read(tagDaoProvider).setTagColor(id, color);
        } catch (error, stackTrace) {
            AppLogger.error('标签改色失败', error, stackTrace);
            rethrow;
        }
    }

    @override
    Future<void> renameTag(int id, String name) async {
        final trimmed = name.trim();
        if (trimmed.isEmpty) {
            throw TagNameException(TagNameError.empty);
        }
        if (trimmed.length > 64) {
            throw TagNameException(TagNameError.tooLong);
        }
        try {
            await _ref.read(tagDaoProvider).renameTag(id, trimmed);
        } catch (error, stackTrace) {
            AppLogger.error('标签重命名失败', error, stackTrace);
            rethrow;
        }
    }

    @override
    Future<int> mergeTags(int sourceId, int targetId) async {
        try {
            final moved = await _ref
                .read(tagDaoProvider)
                .mergeTags(sourceId, targetId);
            _ref
                .read(libraryFilterControllerProvider.notifier)
                .replaceTag(sourceId, targetId);
            return moved;
        } catch (error, stackTrace) {
            AppLogger.error('标签合并失败', error, stackTrace);
            rethrow;
        }
    }

    @override
    Future<void> deleteTag(int id) async {
        try {
            await _ref.read(tagDaoProvider).deleteTag(id);
            _ref.read(libraryFilterControllerProvider.notifier).removeTag(id);
        } catch (error, stackTrace) {
            AppLogger.error('删除标签失败', error, stackTrace);
            rethrow;
        }
    }

    /// 名称 trim 后 1–64 字符；重名由调用方先查 [TagNameError.duplicate]。
    TagNameError? _validate(String trimmed) {
        if (trimmed.isEmpty) {
            return TagNameError.empty;
        }
        if (trimmed.length > 64) {
            return TagNameError.tooLong;
        }
        return null;
    }
}

/// 标签名精确匹配查重入口（A-M3-05），供 UI 在创建前预检。
Future<bool> tagNameExists(Ref ref, String name) async {
    final found = await ref.read(tagDaoProvider).findByName(name.trim());
    return found != null;
}
