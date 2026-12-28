import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/features/backup/domain/backup_models.dart';

void main() {
  BackupManifest sampleManifest() => BackupManifest(
    formatVersion: BackupManifest.supportedFormatVersion,
    schemaVersion: 2,
    appVersion: '0.1.2',
    createdAt: 1700000000000,
    tags: const [
      BackupTagEntry(name: '猫', color: 0xFF123456, createdAt: 100),
    ],
    memes: const [
      BackupMemeEntry(
        fileName: 'a1/b2/test.gif',
        contentHash: 'abc123',
        format: 'gif',
        isAnimated: true,
        width: 128,
        height: 128,
        byteSize: 1024,
        importedAt: 200,
        favoritedAt: 300,
        tagNames: ['猫'],
      ),
    ],
  );

  group('BackupManifest 序列化', () {
    test('JSON 往返保持字段一致', () {
      final manifest = sampleManifest();
      final restored = BackupManifest.fromJsonString(manifest.toJson());

      expect(restored.formatVersion, BackupManifest.supportedFormatVersion);
      expect(restored.schemaVersion, 2);
      expect(restored.appVersion, '0.1.2');
      expect(restored.createdAt, 1700000000000);
      expect(restored.tags.single.name, '猫');
      expect(restored.tags.single.color, 0xFF123456);
      expect(restored.memes.single.contentHash, 'abc123');
      expect(restored.memes.single.isAnimated, isTrue);
      expect(restored.memes.single.favoritedAt, 300);
      expect(restored.memes.single.tagNames, ['猫']);
    });

    test('isSupportedFormatVersion 识别当前版本', () {
      expect(sampleManifest().isSupportedFormatVersion, isTrue);
      expect(
        BackupManifest(
          formatVersion: 99,
          schemaVersion: 2,
          appVersion: 'x',
          createdAt: 0,
          tags: const [],
          memes: const [],
        ).isSupportedFormatVersion,
        isFalse,
      );
    });
  });

  group('BackupManifest 解析校验', () {
    test('非本应用备份文件（format 不匹配）抛 FormatException', () {
      final json = jsonEncode({
        'format': 'something-else',
        'formatVersion': 1,
        'schemaVersion': 2,
        'appVersion': 'x',
        'createdAt': 0,
        'tags': [],
        'memes': [],
      });
      expect(
        () => BackupManifest.fromJsonString(json),
        throwsFormatException,
      );
    });

    test('非法 JSON 抛 FormatException', () {
      expect(
        () => BackupManifest.fromJsonString('not json'),
        throwsFormatException,
      );
    });

    test('顶层不是对象抛 FormatException', () {
      expect(
        () => BackupManifest.fromJsonString('[]'),
        throwsFormatException,
      );
    });

    test('缺少 formatVersion 抛 FormatException', () {
      final json = jsonEncode({
        'format': 'littlememe-backup',
        'schemaVersion': 2,
        'createdAt': 0,
        'tags': [],
        'memes': [],
      });
      expect(
        () => BackupManifest.fromJsonString(json),
        throwsFormatException,
      );
    });
  });

  group('BackupMemeEntry 解析校验', () {
    test('缺少必要字段抛 FormatException', () {
      final json = jsonEncode({
        'format': 'littlememe-backup',
        'formatVersion': 1,
        'schemaVersion': 2,
        'createdAt': 0,
        'tags': [],
        'memes': [
          {'fileName': 'a/b/c.gif'}, // 缺 contentHash 等
        ],
      });
      expect(
        () => BackupManifest.fromJsonString(json),
        throwsFormatException,
      );
    });
  });
}
