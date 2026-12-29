import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive_io.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/core/hashing/sha256_stream.dart';
import 'package:little_meme/features/backup/data/backup_archive.dart';
import 'package:little_meme/features/backup/domain/backup_error_code.dart';
import 'package:little_meme/features/backup/domain/backup_models.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('backup_archive_test');
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  BackupMemeEntry meme({
    required String fileName,
    required String contentHash,
    int byteSize = 4,
    List<String> tagNames = const [],
  }) {
    return BackupMemeEntry(
      fileName: fileName,
      contentHash: contentHash,
      format: 'gif',
      isAnimated: true,
      width: 1,
      height: 1,
      byteSize: byteSize,
      importedAt: 0,
      favoritedAt: null,
      tagNames: tagNames,
    );
  }

  BackupManifest manifest({
    int formatVersion = 1,
    int schemaVersion = 2,
    List<BackupMemeEntry> memes = const [],
  }) {
    return BackupManifest(
      formatVersion: formatVersion,
      schemaVersion: schemaVersion,
      appVersion: '0.1.2',
      createdAt: 0,
      tags: const [],
      memes: memes,
    );
  }

  /// 仅写入 `manifest.json`（不写原图），用于前置校验分支。
  Future<File> writeManifestOnlyZip(BackupManifest manifest) async {
    final zip = File(p.join(tempDir.path, 'manifest-only.zip'));
    final encoder = ZipFileEncoder();
    encoder.create(zip.path);
    encoder.addArchiveFile(ArchiveFile.string('manifest.json', manifest.toJson()));
    await encoder.close();
    return zip;
  }

  Future<void> expectArchiveError(
    BackupManifest manifest,
    BackupErrorCode code,
  ) async {
    final zip = await writeManifestOnlyZip(manifest);
    await expectLater(
      BackupArchive.readAndExtract(
        archiveFile: zip,
        stageDir: Directory(p.join(tempDir.path, 'stage')),
        currentSchemaVersion: 2,
      ),
      throwsA(
        isA<BackupException>().having((e) => e.code, 'code', code),
      ),
    );
  }

  group('BackupArchive 校验', () {
    test('schema 版本过新拒绝', () {
      return expectArchiveError(
        manifest(schemaVersion: 99),
        BackupErrorCode.schemaTooNew,
      );
    });

    test('formatVersion 不支持拒绝', () {
      return expectArchiveError(
        manifest(formatVersion: 99),
        BackupErrorCode.unsupportedFormat,
      );
    });

    test('路径穿越拒绝', () {
      return expectArchiveError(
        manifest(memes: [
          meme(fileName: '../evil.gif', contentHash: 'a'),
        ]),
        BackupErrorCode.pathTraversal,
      );
    });

    test('重复 contentHash 拒绝', () {
      return expectArchiveError(
        manifest(memes: [
          meme(fileName: 'a/1.gif', contentHash: 'same'),
          meme(fileName: 'a/2.gif', contentHash: 'same'),
        ]),
        BackupErrorCode.duplicateEntry,
      );
    });

    test('引用未知标签拒绝', () {
      return expectArchiveError(
        manifest(memes: [
          meme(fileName: 'a/1.gif', contentHash: 'x', tagNames: ['幽灵标签']),
        ]),
        BackupErrorCode.invalidArchive,
      );
    });
  });

  /// 直接构造 ZIP：`manifest.json` + 指定原图字节，绕过 [BackupArchive.writeArchive]
  /// 的源校验，用于测试 [BackupArchive.readAndExtract] 的复核分支。
  Future<File> writeRawZip(
    BackupManifest manifest,
    Map<String, List<int>> memeContents,
  ) async {
    final zip = File(p.join(tempDir.path, 'raw.zip'));
    final encoder = ZipFileEncoder();
    encoder.create(zip.path);
    encoder.addArchiveFile(
      ArchiveFile.string('manifest.json', manifest.toJson()),
    );
    for (final entry in memeContents.entries) {
      encoder.addArchiveFile(
        ArchiveFile.bytes('memes/${entry.key}', entry.value),
      );
    }
    await encoder.close();
    return zip;
  }

  group('BackupArchive 写读往返', () {
    test('解压出的原图与 manifest 哈希一致', () async {
      final memesDir = Directory(p.join(tempDir.path, 'memes'));
      final file = File(p.join(memesDir.path, 'a1', 'b2', 'test.gif'));
      await file.parent.create(recursive: true);
      final bytes = Uint8List.fromList(List.generate(2048, (i) => i % 256));
      await file.writeAsBytes(bytes);
      final hash = sha256OfBytes(bytes);

      final fixture = manifest(memes: [
        meme(
          fileName: 'a1/b2/test.gif',
          contentHash: hash,
          byteSize: bytes.length,
        ),
      ]);
      final zip = File(p.join(tempDir.path, 'backup.zip'));
      await BackupArchive.writeArchive(
        target: zip,
        manifest: fixture,
        memesDir: memesDir,
      );

      final stage = Directory(p.join(tempDir.path, 'stage'));
      final restored = await BackupArchive.readAndExtract(
        archiveFile: zip,
        stageDir: stage,
        currentSchemaVersion: 2,
      );
      expect(restored.memes.single.contentHash, hash);

      final extracted = File(p.join(stage.path, 'memes', 'a1/b2/test.gif'));
      expect(await extracted.exists(), isTrue);
      expect(
        await sha256OfStream(extracted.openRead()),
        hash,
      );
    });

    test('大于 64 KiB 的非周期数据往返后逐字节一致', () async {
      final memesDir = Directory(p.join(tempDir.path, 'memes'));
      final file = File(p.join(memesDir.path, 'a1', 'b2', 'big.png'));
      await file.parent.create(recursive: true);
      // 非周期、跨多个 64 KiB 块的数据，确保逐字节一致不被周期重复掩盖。
      final bytes = Uint8List.fromList(
        List.generate(200 * 1024, (i) => ((i * 73) + (i >> 3)) & 0xff),
      );
      await file.writeAsBytes(bytes);
      final hash = sha256OfBytes(bytes);

      final fixture = manifest(memes: [
        meme(
          fileName: 'a1/b2/big.png',
          contentHash: hash,
          byteSize: bytes.length,
        ),
      ]);
      final zip = File(p.join(tempDir.path, 'backup.zip'));
      await BackupArchive.writeArchive(
        target: zip,
        manifest: fixture,
        memesDir: memesDir,
      );

      final stage = Directory(p.join(tempDir.path, 'stage'));
      await BackupArchive.readAndExtract(
        archiveFile: zip,
        stageDir: stage,
        currentSchemaVersion: 2,
      );

      final extracted = File(p.join(stage.path, 'memes', 'a1/b2/big.png'));
      final actual = await extracted.readAsBytes();
      expect(actual, bytes);
    });

    test('哈希不一致拒绝（不覆盖）', () async {
      final bytes = [1, 2, 3, 4];
      // 手动构造一个 manifest 记录哈希与归档内原图字节不一致的 ZIP。
      final fixture = manifest(memes: [
        meme(
          fileName: 'a1/b2/test.gif',
          contentHash: 'deadbeef',
          byteSize: bytes.length,
        ),
      ]);
      final zip = await writeRawZip(fixture, {'a1/b2/test.gif': bytes});

      await expectLater(
        BackupArchive.readAndExtract(
          archiveFile: zip,
          stageDir: Directory(p.join(tempDir.path, 'stage')),
          currentSchemaVersion: 2,
        ),
        throwsA(
          isA<BackupException>().having(
            (e) => e.code,
            'code',
            BackupErrorCode.hashMismatch,
          ),
        ),
      );
    });

    test('大小不一致拒绝（invalidArchive）', () async {
      final bytes = [1, 2, 3, 4];
      final fixture = manifest(memes: [
        meme(
          fileName: 'a1/b2/test.gif',
          contentHash: sha256OfBytes(bytes),
          byteSize: 9999,
        ),
      ]);
      final zip = await writeRawZip(fixture, {'a1/b2/test.gif': bytes});

      await expectLater(
        BackupArchive.readAndExtract(
          archiveFile: zip,
          stageDir: Directory(p.join(tempDir.path, 'stage')),
          currentSchemaVersion: 2,
        ),
        throwsA(
          isA<BackupException>().having(
            (e) => e.code,
            'code',
            BackupErrorCode.invalidArchive,
          ),
        ),
      );
    });
  });

  group('BackupArchive 坏源不得生成新备份', () {
    test('原图缺失抛 missingSourceFile 且不产出 ZIP', () async {
      final memesDir = Directory(p.join(tempDir.path, 'memes'));
      await memesDir.create(recursive: true);
      final fixture = manifest(memes: [
        meme(
          fileName: 'a1/b2/missing.gif',
          contentHash: 'deadbeef',
          byteSize: 4,
        ),
      ]);
      final zip = File(p.join(tempDir.path, 'backup.zip'));

      await expectLater(
        BackupArchive.writeArchive(
          target: zip,
          manifest: fixture,
          memesDir: memesDir,
        ),
        throwsA(
          isA<BackupException>().having(
            (e) => e.code,
            'code',
            BackupErrorCode.missingSourceFile,
          ),
        ),
      );
      expect(await zip.exists(), isFalse);
    });

    test('原图大小不符抛 sourceFileCorrupted 且不产出 ZIP', () async {
      final memesDir = Directory(p.join(tempDir.path, 'memes'));
      final file = File(p.join(memesDir.path, 'a1', 'b2', 'test.gif'));
      await file.parent.create(recursive: true);
      final bytes = [1, 2, 3, 4];
      await file.writeAsBytes(bytes);
      final fixture = manifest(memes: [
        meme(
          fileName: 'a1/b2/test.gif',
          contentHash: sha256OfBytes(bytes),
          byteSize: 100,
        ),
      ]);
      final zip = File(p.join(tempDir.path, 'backup.zip'));

      await expectLater(
        BackupArchive.writeArchive(
          target: zip,
          manifest: fixture,
          memesDir: memesDir,
        ),
        throwsA(
          isA<BackupException>().having(
            (e) => e.code,
            'code',
            BackupErrorCode.sourceFileCorrupted,
          ),
        ),
      );
      expect(await zip.exists(), isFalse);
    });

    test('原图哈希不符抛 sourceFileCorrupted 且不产出 ZIP', () async {
      final memesDir = Directory(p.join(tempDir.path, 'memes'));
      final file = File(p.join(memesDir.path, 'a1', 'b2', 'test.gif'));
      await file.parent.create(recursive: true);
      final bytes = [1, 2, 3, 4];
      await file.writeAsBytes(bytes);
      final fixture = manifest(memes: [
        meme(
          fileName: 'a1/b2/test.gif',
          contentHash: 'deadbeef',
          byteSize: bytes.length,
        ),
      ]);
      final zip = File(p.join(tempDir.path, 'backup.zip'));

      await expectLater(
        BackupArchive.writeArchive(
          target: zip,
          manifest: fixture,
          memesDir: memesDir,
        ),
        throwsA(
          isA<BackupException>().having(
            (e) => e.code,
            'code',
            BackupErrorCode.sourceFileCorrupted,
          ),
        ),
      );
      expect(await zip.exists(), isFalse);
    });
  });
}
