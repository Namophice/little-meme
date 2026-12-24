import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/features/import/application/import_controller.dart';
import 'package:little_meme/features/import/domain/import_models.dart';
import 'package:little_meme/features/import/domain/import_source.dart';
import 'package:little_meme/features/import/presentation/import_progress_view.dart';
import 'package:little_meme/features/import/presentation/import_wizard.dart';
import 'package:little_meme/platform/file_picker_service.dart';
import 'package:prism_ui/prism_ui.dart' show FilledButton, OutlinedButton, PrismScaffold;

import '../support/pump_prism_app.dart';

/// 预设状态 + 记录调用的假控制器（无任何文件 I/O）。
class FakeImportController extends ImportController {
  FakeImportController(this.initial);

  final ImportState initial;
  bool startCalled = false;
  bool cancelCalled = false;
  bool dismissCalled = false;
  bool chooseFolderCalled = false;
  bool chooseFilesCalled = false;

  static final ImportResult _defaultResult = ImportResult(
    status: ImportStatus.completed,
    total: 2,
    succeeded: 1,
    skipped: 1,
    failures: const [],
  );

  @override
  ImportState build() => initial;

  @override
  Future<void> start() async {
    startCalled = true;
    state = state.copyWith(
      phase: ImportPhase.finished,
      result: _defaultResult,
      progress: null,
    );
  }

  @override
  void cancel() {
    cancelCalled = true;
  }

  @override
  void dismiss() {
    dismissCalled = true;
    state = const ImportState.idle();
  }

  @override
  Future<bool> chooseFolder() async {
    chooseFolderCalled = true;
    return false;
  }

  @override
  Future<bool> chooseFiles() async {
    chooseFilesCalled = true;
    return false;
  }
}

const _scan = ImportScanResult(
  candidates: [
    ImportCandidate(
      sourcePath: '/src/a.png',
      displayName: 'a.png',
      byteSize: 2048,
    ),
  ],
);

Future<FakeImportController> pumpWithState(
  WidgetTester tester,
  ImportState state, {
  bool settle = true,
}) async {
  final fake = FakeImportController(state);
  await pumpPrismApp(
    tester,
    viewSize: const Size(1400, 1000), // FormSheet 高 720，默认 600 视口装不下。
    extraOverrides: [
      importControllerProvider.overrideWith(() => fake),
      filePickerServiceProvider.overrideWithValue(_NullPicker()),
    ],
    settle: settle,
  );
  return fake;
}

/// 取 ViewScope 之下的 context（LittleMemeApp 层级在 ViewScope 之上）。
BuildContext _viewContext(WidgetTester tester) =>
    tester.element(find.byType(PrismScaffold).first);

void main() {
  testWidgets('确认页展示扫描结果，点开始自动关闭向导（D-UX13）', (tester) async {
    await pumpWithState(
      tester,
      const ImportState(
        phase: ImportPhase.confirming,
        source: DirectoryImportSource('/pics'),
        scan: _scan,
      ),
    );
    ImportWizardResult? captured;
    showImportWizard(_viewContext(tester)).then((result) => captured = result);
    await tester.pumpAndSettle();

    expect(find.text('已选 1 个文件'), findsOneWidget);
    expect(find.text('总大小 2.0 KB'), findsOneWidget);
    expect(find.text('包含子目录'), findsOneWidget);
    expect(find.text('开始导入'), findsOneWidget);

    await tester.tap(find.text('开始导入'));
    await tester.pumpAndSettle();
    // 导入结束不再渲染结果页，弹层自动关闭并返回 done。
    expect(captured, ImportWizardResult.done);
    expect(find.byType(ImportWizardView), findsNothing);
  });

  testWidgets('「重新选择」目录流程重新打开目录选择器（D-UX10）', (tester) async {
    final fake = await pumpWithState(
      tester,
      const ImportState(
        phase: ImportPhase.confirming,
        source: DirectoryImportSource('/pics'),
        scan: _scan,
      ),
    );
    showImportWizard(_viewContext(tester));
    await tester.pumpAndSettle();

    await tester.tap(find.text('重新选择'));
    await tester.pumpAndSettle();

    expect(fake.chooseFolderCalled, isTrue);
    expect(fake.chooseFilesCalled, isFalse);
  });

  testWidgets('「重新选择」文件流程重新打开多选文件选择器（D-UX10）', (tester) async {
    final fake = await pumpWithState(
      tester,
      const ImportState(
        phase: ImportPhase.confirming,
        source: FilesImportSource(['/a.png']),
        scan: _scan,
      ),
    );
    showImportWizard(_viewContext(tester));
    await tester.pumpAndSettle();

    await tester.tap(find.text('重新选择'));
    await tester.pumpAndSettle();

    expect(fake.chooseFilesCalled, isTrue);
    expect(fake.chooseFolderCalled, isFalse);
  });

  testWidgets('导入中显示进度；取消需确认；后台继续最小化', (tester) async {
    const state = ImportState(
      phase: ImportPhase.importing,
      progress: ImportProgress(
        processed: 2,
        total: 10,
        succeeded: 1,
        skipped: 1,
        failed: 0,
        currentName: 'a.png',
      ),
    );
    final fake = await pumpWithState(tester, state);
    showImportWizard(_viewContext(tester));
    await tester.pumpAndSettle();

    expect(find.byType(ImportProgressView), findsOneWidget);
    expect(find.text('2 / 10'), findsOneWidget);

    // 取消需二次确认：确认框出现，未确认不取消。
    await tester.tap(find.widgetWithText(OutlinedButton, '取消导入'));
    await tester.pumpAndSettle();
    expect(find.text('取消导入？'), findsOneWidget);
    expect(fake.cancelCalled, isFalse);

    await tester.tap(find.widgetWithText(FilledButton, '取消导入'));
    await tester.pumpAndSettle();
    expect(fake.cancelCalled, isTrue);
  });

  testWidgets('后台继续关闭弹层但不取消任务', (tester) async {
    const state = ImportState(
      phase: ImportPhase.importing,
      progress: ImportProgress(
        processed: 2,
        total: 10,
        succeeded: 1,
        skipped: 1,
        failed: 0,
      ),
    );
    final fake = await pumpWithState(tester, state);
    showImportWizard(_viewContext(tester));
    await tester.pumpAndSettle();

    await tester.tap(find.text('后台继续'));
    await tester.pumpAndSettle();
    expect(find.byType(ImportProgressView), findsNothing);
    expect(fake.cancelCalled, isFalse);
  });

  testWidgets('扫描失败展示错误与关闭按钮', (tester) async {
    const state = ImportState(phase: ImportPhase.idle, scanError: '扫描失败：目录不存在');
    await pumpWithState(tester, state);
    showImportWizard(_viewContext(tester));
    await tester.pumpAndSettle();

    expect(find.text('扫描失败'), findsOneWidget);
    expect(find.textContaining('目录不存在'), findsOneWidget);
    await tester.tap(find.text('关闭'));
    await tester.pumpAndSettle();
  });
}

class _NullPicker implements FilePickerService {
  @override
  Future<String?> pickDirectory() async => null;

  @override
  Future<List<String>> pickFiles() async => const [];
}
