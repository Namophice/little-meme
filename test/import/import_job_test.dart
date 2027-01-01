import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:little_meme/core/db/app_database.dart';
import 'package:little_meme/core/storage/app_paths.dart';
import 'package:little_meme/core/storage/meme_storage.dart';
import 'package:little_meme/features/import/application/import_job.dart';
import 'package:little_meme/features/import/application/import_pipeline.dart';
import 'package:little_meme/features/import/domain/cancel_token.dart';
import 'package:little_meme/features/import/domain/import_models.dart';
import 'package:path/path.dart' as p;

Uint8List _png({int red = 200}) {
  final image = img.Image(width: 16, height: 8);
  img.fill(image, color: img.ColorRgb8(red, 100, 50));
  return img.encodePng(image);
}

Future<File> _writePng(Directory dir, String name, {int red = 200}) {
  return File(p.join(dir.path, name)).writeAsBytes(_png(red: red));
}

/// 可编程的假处理器：按调用次序返回预设结果，也可挂起等待释放。
class _FakeProcessor implements ImportProcessor {
  _FakeProcessor(this.handler);

  final Future<ImportItemResult> Function(
    ImportCandidate candidate,
    int callIndex,
  ) handler;

  int calls = 0;

  @override
  Future<ImportItemResult> process(
    ImportCandidate candidate, {
    required CancelToken cancel,
    Future<void> Function(Meme meme)? onImported,
    ImportCacheMark? cacheMark,
  }) {
    final index = calls;
    calls += 1;
    return handler(candidate, index);
  }
}

ImportScanResult _scanOf(int count) {
  return ImportScanResult(
    candidates: List.generate(
      count,
      (i) => ImportCandidate(
        sourcePath: '/src/$i.png',
        displayName: '$i.png',
        byteSize: 100,
      ),
    ),
  );
}

void main() {
  group('ImportJob + 真实流水线', () {
    late Directory root;
    late AppPaths paths;
    late AppDatabase database;
    late ImportJob job;

    setUp(() async {
      root = Directory.systemTemp.createTempSync('little_meme_job_test_');
      paths = AppPaths(
        root: root,
        memes: Directory(p.join(root.path, 'memes')),
        thumbs: Directory(p.join(root.path, 'thumbs')),
        tmp: Directory(p.join(root.path, 'tmp')),
        logs: Directory(p.join(root.path, 'logs')),
      );
      await paths.ensureLayout();
      database = AppDatabase(NativeDatabase.memory());
      final pipeline = ImportPipeline(
        dao: database.memeDao,
        storage: MemeStorage(paths),
        now: DateTime.now,
      );
      job = ImportJob(pipeline: pipeline);
    });

    tearDown(() async {
      await database.close();
      if (root.existsSync()) {
        root.deleteSync(recursive: true);
      }
    });

    test('混合批次：成功 / 伪装 / 损坏计数正确', () async {
      final good1 = await _writePng(root, 'good1.png', red: 200);
      final good2 = await _writePng(root, 'good2.png', red: 60);
      final fake = await File(p.join(root.path, 'fake.png'))
          .writeAsString('not an image');
      final broken = await File(p.join(root.path, 'broken.png')).writeAsBytes(
        const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 0],
      );

      final scan = ImportScanResult(
        candidates: [
          for (final f in [good1, good2, fake, broken])
            ImportCandidate(
              sourcePath: f.path,
              displayName: p.basename(f.path),
              byteSize: f.lengthSync(),
            ),
        ],
      );
      final result = await job.run(scan, cancel: CancelToken());

      expect(result.status, ImportStatus.completed);
      expect(result.total, 4);
      expect(result.succeeded, 2);
      expect(result.skipped, 0);
      expect(result.failed, 2);
      final codes = result.failures.map((f) => f.code).toSet();
      expect(codes, {
        ImportFailureCode.unsupportedFormat,
        ImportFailureCode.corruptedFile,
      });
      expect(await database.memeDao.all(), hasLength(2));
    });

    test('批内重复内容：第一份入库，后续跳过', () async {
      final first = await _writePng(root, 'a.png');
      final second = await _writePng(root, 'b.png');

      final scan = ImportScanResult(
        candidates: [
          for (final f in [first, second])
            ImportCandidate(
              sourcePath: f.path,
              displayName: p.basename(f.path),
              byteSize: f.lengthSync(),
            ),
        ],
      );
      final result = await job.run(scan, cancel: CancelToken());

      expect(result.succeeded, 1);
      expect(result.skipped, 1);
      expect(await database.memeDao.all(), hasLength(1));
    });

    test('开始前取消：状态 canceled 且零处理', () async {
      final file = await _writePng(root, 'a.png');
      final scan = ImportScanResult(
        candidates: [
          ImportCandidate(
            sourcePath: file.path,
            displayName: 'a.png',
            byteSize: file.lengthSync(),
          ),
        ],
      );
      final cancel = CancelToken()..cancel();
      final result = await job.run(scan, cancel: cancel);

      expect(result.status, ImportStatus.canceled);
      expect(result.succeeded + result.skipped + result.failed, 0);
      expect(await database.memeDao.all(), isEmpty);
    });
  });

  group('ImportJob + 假处理器', () {
    test('取消：已完成项保留，在途项不计入', () async {
      final started = Completer<void>();
      final release = Completer<void>();
      late final CancelToken cancel;
      final processor = _FakeProcessor((candidate, index) async {
        if (index == 0) {
          return const ImportItemResult.succeeded();
        }
        started.complete(); // 第二项开始（挂起中）
        await release.future;
        if (cancel.isCanceled) {
          throw const ImportCanceledException();
        }
        return const ImportItemResult.succeeded();
      });
      final job = ImportJob(pipeline: processor, workerCount: 1);
      cancel = CancelToken();

      final future = job.run(_scanOf(3), cancel: cancel);
      await started.future;
      cancel.cancel();
      release.complete();
      final result = await future;

      expect(result.status, ImportStatus.canceled);
      expect(result.succeeded, 1);
      expect(result.failed, 0);
      expect(result.succeeded + result.skipped + result.failed, 1);
    });

    test('重试：仅重试可重试失败项，计数就地更新', () async {
      var attemptsOfFirst = 0;
      final processor = _FakeProcessor((candidate, index) async {
        if (index == 0) {
          // 第一次失败（可重试），重试轮次成功。
          attemptsOfFirst += 1;
          return attemptsOfFirst >= 2
              ? const ImportItemResult.succeeded()
              : const ImportItemResult.failed(ImportFailureCode.permissionDenied);
        }
        if (index == 1) {
          // 不可重试的失败，重试轮次不再处理。
          return const ImportItemResult.failed(ImportFailureCode.unsupportedFormat);
        }
        return const ImportItemResult.succeeded();
      });
      final job = ImportJob(pipeline: processor, workerCount: 1);

      final first = await job.run(_scanOf(3), cancel: CancelToken());
      expect(first.status, ImportStatus.completed);
      expect(first.succeeded, 1);
      expect(first.failed, 2);
      expect(first.retryableCount, 1);

      final retried = await job.retryFailed(cancel: CancelToken());
      expect(retried.status, ImportStatus.completed);
      expect(retried.total, 3);
      expect(retried.succeeded, 2);
      expect(retried.failed, 1);
      expect(retried.failures.single.code, ImportFailureCode.unsupportedFormat);
    });

    test('diskFull 连续 3 次中止，保留已完成项', () async {
      final processor = _FakeProcessor((candidate, index) async {
        if (index == 0) {
          return const ImportItemResult.succeeded();
        }
        return const ImportItemResult.failed(ImportFailureCode.diskFull);
      });
      final job = ImportJob(pipeline: processor, workerCount: 1);

      final result = await job.run(_scanOf(5), cancel: CancelToken());
      expect(result.status, ImportStatus.aborted);
      expect(result.succeeded, 1);
      expect(result.failed, 3); // 连续 3 个 diskFull 后中止。
      expect(result.succeeded + result.failed, 4); // 第 5 项未处理。
    });

    test('dbError 立即中止', () async {
      final processor = _FakeProcessor((candidate, index) async {
        if (index == 1) {
          return const ImportItemResult.failed(ImportFailureCode.dbError);
        }
        return const ImportItemResult.succeeded();
      });
      final job = ImportJob(pipeline: processor, workerCount: 1);

      final result = await job.run(_scanOf(4), cancel: CancelToken());
      expect(result.status, ImportStatus.aborted);
      expect(result.succeeded, 1);
      expect(result.failed, 1);
    });
  });
}
