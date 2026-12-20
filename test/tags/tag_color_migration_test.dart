import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/core/db/app_database.dart';

/// 存量标签一次性全量重随机迁移（interaction-refine §2.2 / §10，
/// schemaVersion 1 → 2）：升级后全部标签获得非空新色，且幂等不重复随机。
void main() {
  test('v1 库打开触发全量重随机，二次打开不重复随机', () async {
    final dir = Directory.systemTemp.createTempSync('tag_color_migration');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/app.db');

    // 阶段 1：建库（表结构与 v1 一致）并种入旧预设色 / NULL 色标签，
    // 再把 user_version 退回 1，模拟 v1 存量库。
    final seeded = AppDatabase(NativeDatabase(file));
    await seeded.tagDao.createTag(name: '旧色', color: 0xFFFF7A45);
    await seeded.tagDao.createTag(name: '无色');
    final before = {
      for (final item in await seeded.tagDao.watchAllWithCounts().first)
        item.tag.name: item.tag.color,
    };
    expect(before['旧色'], 0xFFFF7A45);
    expect(before['无色'], isNull);
    await seeded.customStatement('PRAGMA user_version = 1');
    await seeded.close();

    // 阶段 2：重新打开触发 onUpgrade(1 → 2) 全量重随机。
    final upgraded = AppDatabase(NativeDatabase(file));
    final after = await upgraded.tagDao.watchAllWithCounts().first;
    expect(after, hasLength(2));
    for (final item in after) {
      expect(item.tag.color, isNotNull, reason: '${item.tag.name} 应获得随机色');
      expect(
        item.tag.color,
        isNot(before[item.tag.name]),
        reason: '${item.tag.name} 颜色应重随机',
      );
    }
    await upgraded.close();

    // 阶段 3：二次打开不重复随机（幂等）。
    final reopened = AppDatabase(NativeDatabase(file));
    final again = await reopened.tagDao.watchAllWithCounts().first;
    expect(
      {for (final item in again) item.tag.name: item.tag.color},
      {for (final item in after) item.tag.name: item.tag.color},
    );
    await reopened.close();
  });
}
