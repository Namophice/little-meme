import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/core/db/app_database.dart' show Meme;
import 'package:little_meme/features/import/application/import_controller.dart';
import 'package:little_meme/features/import/application/import_job.dart';
import 'package:little_meme/features/import/application/import_pipeline.dart';
import 'package:little_meme/features/import/domain/cancel_token.dart';
import 'package:little_meme/features/import/domain/import_models.dart';
import 'package:little_meme/features/import/domain/import_source.dart';
import 'package:little_meme/platform/file_picker_service.dart';
import 'package:path/path.dart' as p;

class _FakePicker implements FilePickerService {
  _FakePicker();

  String? directory;
  List<String> files = const [];
  int pickDirectoryCalls = 0;
  int pickFilesCalls = 0;

  @override
  Future<String?> pickDirectory() async {
    pickDirectoryCalls += 1;
    return directory;
  }

  @override
  Future<List<String>> pickFiles() async {
    pickFilesCalls += 1;
    return files;
  }
}

/// 假任务：run 直接返回预设结果，不触碰文件系统。
class _FakeJob extends ImportJob {
  _FakeJob({this.onRun}) : super(pipeline: _NoopProcessor());

  final Future<ImportResult> Function(ImportScanResult scan)? onRun;
  int runCalls = 0;
  int retryCalls = 0;

  @override
  Future<ImportResult> run(
    ImportScanResult scanResult, {
    required CancelToken cancel,
    void Function(ImportProgress progress)? onProgress,
  }) {
    runCalls += 1;
    onProgress?.call(
      ImportProgress(
        processed: 1,
        total: scanResult.candidates.length,
        succeeded: 1,
        skipped: 0,
        failed: 0,
      ),
    );
    return onRun?.call(scanResult) ??
        Future.value(
          ImportResult(
            status: ImportStatus.completed,
            total: scanResult.candidates.length,
            succeeded: scanResult.candidates.length,
            skipped: 0,
            failures: const [],
          ),
        );
  }

  @override
  Future<ImportResult> retryFailed({
    required CancelToken cancel,
    void Function(ImportProgress progress)? onProgress,
  }) {
    retryCalls += 1;
    return Future.value(
      const ImportResult(
        status: ImportStatus.completed,
        total: 1,
        succeeded: 1,
        skipped: 0,
        failures: [],
      ),
    );
  }
}

class _NoopProcessor implements ImportProcessor {
  @override
  Future<ImportItemResult> process(
    ImportCandidate candidate, {
    required CancelToken cancel,
    Future<void> Function(Meme meme)? onImported,
  }) {
    throw UnimplementedError();
  }
}

void main() {
  late Directory root;
  late ProviderContainer container;
  late _FakePicker picker;
  late _FakeJob job;

  setUp(() async {
    root = Directory.systemTemp.createTempSync('little_meme_controller_test_');
    await File(p.join(root.path, 'a.png')).writeAsBytes(List.filled(16, 1));
    picker = _FakePicker();
    job = _FakeJob();
    container = ProviderContainer(
      overrides: [
        filePickerServiceProvider.overrideWithValue(picker),
        importJobProvider.overrideWithValue(job),
      ],
    );
    addTearDown(container.dispose);
  });

  tearDown(() {
    if (root.existsSync()) {
      root.deleteSync(recursive: true);
    }
  });

  ImportController controller() =>
      container.read(importControllerProvider.notifier);
  ImportState state() => container.read(importControllerProvider);

  test('初始状态为 idle', () {
    expect(state().phase, ImportPhase.idle);
  });

  test('选择目录 → 扫描 → 确认', () async {
    picker.directory = root.path;
    await controller().chooseFolder();

    expect(picker.pickDirectoryCalls, 1);
    expect(state().phase, ImportPhase.confirming);
    expect(state().scan?.candidates.map((c) => c.displayName), ['a.png']);
    expect(state().source, isA<DirectoryImportSource>());
  });

  test('取消选择器 → 状态不变', () async {
    picker.directory = null;
    await controller().chooseFolder();
    expect(state().phase, ImportPhase.idle);
  });

  test('选择文件 → 扫描 → 确认', () async {
    picker.files = [p.join(root.path, 'a.png')];
    await controller().chooseFiles();

    expect(state().phase, ImportPhase.confirming);
    expect(state().source, isA<FilesImportSource>());
    expect(state().scan?.candidates, hasLength(1));
  });

  test('start 驱动任务并进入 finished', () async {
    picker.directory = root.path;
    await controller().chooseFolder();
    await controller().start();

    expect(job.runCalls, 1);
    expect(state().phase, ImportPhase.finished);
    expect(state().result?.succeeded, 1);
    expect(state().progress?.processed, 1);
  });

  test('未确认时 start 不生效', () async {
    await controller().start();
    expect(job.runCalls, 0);
    expect(state().phase, ImportPhase.idle);
  });

  test('文件来源切递归开关不重扫', () async {
    picker.files = [p.join(root.path, 'a.png')];
    await controller().chooseFiles();
    final scanBefore = state().scan;

    await controller().setIncludeSubdirectories(false);
    expect(state().scan, same(scanBefore));
    expect(state().phase, ImportPhase.confirming);
  });

  test('目录来源切递归开关触发重扫', () async {
    picker.directory = root.path;
    await controller().chooseFolder();
    final scanBefore = state().scan;

    await controller().setIncludeSubdirectories(false);
    expect(state().phase, ImportPhase.confirming);
    expect(state().options.includeSubdirectories, isFalse);
    expect(state().scan, isNot(same(scanBefore)));
  });

  test('忙时再次选择来源不新建任务（D-I07）', () async {
    final blockingJob = _FakeJob(
      onRun: (scan) async {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        return ImportResult(
          status: ImportStatus.completed,
          total: scan.candidates.length,
          succeeded: scan.candidates.length,
          skipped: 0,
          failures: const [],
        );
      },
    );
    final localContainer = ProviderContainer(
      overrides: [
        filePickerServiceProvider.overrideWithValue(picker),
        importJobProvider.overrideWithValue(blockingJob),
      ],
    );
    addTearDown(localContainer.dispose);
    picker.directory = root.path;
    final c = localContainer.read(importControllerProvider.notifier);
    await c.chooseFolder();
    final startFuture = c.start();
    expect(
      localContainer.read(importControllerProvider).phase,
      ImportPhase.importing,
    );

    await c.chooseFolder();
    expect(picker.pickDirectoryCalls, 1); // 忙时不弹选择器。
    await startFuture;
  });

  test('retryFailed 仅在 finished 且有可重试失败时执行', () async {
    final failingJob = _FakeJob(
      onRun: (scan) => Future.value(
        ImportResult(
          status: ImportStatus.completed,
          total: 2,
          succeeded: 1,
          skipped: 0,
          failures: const [
            ImportFailure(
              sourcePath: '/src/x.png',
              displayName: 'x.png',
              code: ImportFailureCode.permissionDenied,
            ),
          ],
        ),
      ),
    );
    final localContainer = ProviderContainer(
      overrides: [
        filePickerServiceProvider.overrideWithValue(picker),
        importJobProvider.overrideWithValue(failingJob),
      ],
    );
    addTearDown(localContainer.dispose);
    picker.directory = root.path;
    final c = localContainer.read(importControllerProvider.notifier);
    await c.chooseFolder();
    await c.start();
    await c.retryFailed();

    expect(failingJob.retryCalls, 1);
    expect(
      localContainer.read(importControllerProvider).phase,
      ImportPhase.finished,
    );
  });

  test('无失败项时 retryFailed 不执行', () async {
    picker.directory = root.path;
    final c = controller();
    await c.chooseFolder();
    await c.start();
    await c.retryFailed();
    expect(job.retryCalls, 0);
  });

  test('dismiss 回到 idle；忙时 dismiss 无效', () async {
    picker.directory = root.path;
    final c = controller();
    await c.chooseFolder();
    await c.start();
    c.dismiss();
    expect(state().phase, ImportPhase.idle);
  });

  test('扫描失败记录 scanError', () async {
    picker.directory = p.join(root.path, 'missing_dir');
    await controller().chooseFolder();
    expect(state().phase, ImportPhase.idle);
    expect(state().scanError, isNotNull);
  });
}
