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
    List<String> tagNames = const [],
  }) {
    return BackupMemeEntry(
      fileName: fileName,
      contentHash: contentHash,
      format: 'gif',
      isAnimated: true,
      width: 1,
      height: 1,
      byteSize: 4,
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

  group('BackupArchive 写读往返', () {
    test('解压出的原图与 manifest 哈希一致', () async {
      final memesDir = Directory(p.join(tempDir.path, 'memes'));
      final file = File(p.join(memesDir.path, 'a1', 'b2', 'test.gif'));
      await file.parent.create(recursive: true);
      final bytes = Uint8List.fromList(List.generate(2048, (i) => i % 256));
      await file.writeAsBytes(bytes);
      final hash = sha256OfBytes(bytes);

      final fixture = manifest(memes: [
        meme(fileName: 'a1/b2/test.gif', contentHash: hash),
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

    test('哈希不一致拒绝（不覆盖）', () async {
      final memesDir = Directory(p.join(tempDir.path, 'memes'));
      final file = File(p.join(memesDir.path, 'a1', 'b2', 'test.gif'));
      await file.parent.create(recursive: true);
      final bytes = Uint8List.fromList([1, 2, 3, 4]);
      await file.writeAsBytes(bytes);

      final fixture = manifest(memes: [
        meme(fileName: 'a1/b2/test.gif', contentHash: 'deadbeef'),
      ]);
      final zip = File(p.join(tempDir.path, 'backup.zip'));
      await BackupArchive.writeArchive(
        target: zip,
        manifest: fixture,
        memesDir: memesDir,
      );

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
  });
}
