import 'package:flutter/foundation.dart'
    show debugDefaultTargetPlatformOverride, TargetPlatform;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_meme/features/import/application/import_controller.dart';
import 'package:little_meme/features/import/domain/import_models.dart';
import 'package:little_meme/features/import/domain/import_source.dart';
import 'package:little_meme/features/import/presentation/import_progress_view.dart';
import 'package:little_meme/features/import/presentation/import_wizard.dart';
import 'package:little_meme/platform/file_picker_service.dart';
import 'package:prism_ui/prism_ui.dart'
    show FilledButton, OutlinedButton, PrismScaffold, SheetDragHandle;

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
  Size viewSize = const Size(1400, 1000), // FormSheet 高 720，默认 600 视口装不下。
  TargetPlatform? platform,
}) async {
  if (platform != null) {
    debugDefaultTargetPlatformOverride = platform;
  }
  addTearDown(() => debugDefaultTargetPlatformOverride = null);
  final fake = FakeImportController(state);
  await pumpPrismApp(
    tester,
    viewSize: viewSize,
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
  testWidgets('确认页展示扫描结果，点开始进入结果态，点关闭返回 done（D-PDG-03）', (tester) async {
    final fake = await pumpWithState(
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

    // 导入结束不自动关闭：原地转入结果态，展示结果与可用「关闭」按钮。
    expect(captured, isNull);
    expect(find.byType(ImportWizardView), findsOneWidget);
    expect(find.text('已导入 1 张，跳过 1 张重复'), findsOneWidget);

    await tester.tap(find.text('关闭'));
    await tester.pumpAndSettle();

    expect(captured, ImportWizardResult.done);
    expect(fake.dismissCalled, isTrue);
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

  testWidgets('导入中显示进度；取消需二次确认；无「后台继续」按钮（D-PDG-01）', (tester) async {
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
    // 「后台继续 / 最小化」已移除（D-PDG-01）。
    expect(find.text('后台继续'), findsNothing);

    // 取消需二次确认：确认框出现，未确认不取消。
    await tester.tap(find.widgetWithText(OutlinedButton, '取消导入'));
    await tester.pumpAndSettle();
    expect(find.text('取消导入？'), findsOneWidget);
    expect(fake.cancelCalled, isFalse);

    await tester.tap(find.widgetWithText(FilledButton, '取消导入'));
    await tester.pumpAndSettle();
    expect(fake.cancelCalled, isTrue);
  });

  testWidgets('扫描中展示计数与取消按钮（须二次确认）', (tester) async {
    final fake = await pumpWithState(
      tester,
      const ImportState(
        phase: ImportPhase.scanning,
        source: DirectoryImportSource('/pics'),
        scanProgress: ScanProgress(scannedCount: 42),
      ),
    );
    // 扫描视图含不确定进度条持续动画，用显式 pump 代替 pumpAndSettle。
    showImportWizard(_viewContext(tester));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('已扫描 42 个文件'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, '取消'), findsOneWidget);

    await tester.tap(find.widgetWithText(OutlinedButton, '取消'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('取消扫描？'), findsOneWidget);
    expect(fake.cancelCalled, isFalse);

    await tester.tap(find.widgetWithText(FilledButton, '取消扫描'));
    await tester.pump();
    expect(fake.cancelCalled, isTrue);
  });

  testWidgets('扫描取消原地展示结果态，点关闭返回 closed', (tester) async {
    final fake = await pumpWithState(
      tester,
      const ImportState(
        phase: ImportPhase.scanCanceled,
        source: DirectoryImportSource('/pics'),
      ),
    );
    ImportWizardResult? captured;
    showImportWizard(_viewContext(tester)).then((result) => captured = result);
    await tester.pumpAndSettle();

    expect(find.text('未导入任何文件。'), findsOneWidget);

    await tester.tap(find.text('关闭'));
    await tester.pumpAndSettle();

    expect(captured, ImportWizardResult.closed);
    expect(fake.dismissCalled, isTrue);
  });

  testWidgets('扫描失败展示错误与关闭按钮', (tester) async {
    final fake = await pumpWithState(
      tester,
      const ImportState(
        phase: ImportPhase.idle,
        scanError: '扫描失败：目录不存在',
      ),
    );
    ImportWizardResult? captured;
    showImportWizard(_viewContext(tester)).then((result) => captured = result);
    await tester.pumpAndSettle();

    expect(find.text('扫描失败'), findsOneWidget);
    expect(find.textContaining('目录不存在'), findsOneWidget);
    await tester.tap(find.text('关闭'));
    await tester.pumpAndSettle();

    expect(captured, ImportWizardResult.closed);
    expect(fake.dismissCalled, isTrue);
  });

  testWidgets('Android 确认弹框为贴底悬浮卡片且无拖拽指示条（AC-UX44 / AC-UX45）', (tester) async {
    // 模拟底部手势条（安全区）24 dp。
    tester.view.padding = const FakeViewPadding(bottom: 24);
    addTearDown(tester.view.reset);
    await pumpWithState(
      tester,
      const ImportState(
        phase: ImportPhase.confirming,
        source: DirectoryImportSource('/pics'),
        scan: _scan,
      ),
      viewSize: const Size(400, 800),
      platform: TargetPlatform.android,
    );
    showImportWizard(_viewContext(tester));
    await tester.pumpAndSettle();

    final card = find.byKey(const ValueKey('import_wizard_card'));
    expect(card, findsOneWidget);
    final cardRect = tester.getRect(card);

    // 水平居中。
    expect(cardRect.center.dx, moreOrLessEquals(200, epsilon: 0.01));
    // 底部距屏底 = 安全区(24) + 16 = 40。
    expect(cardRect.bottom, moreOrLessEquals(800 - 40, epsilon: 0.01));
    // 宽度不铺满：左右各 16 边距，400 - 32 = 368。
    expect(cardRect.width, moreOrLessEquals(368, epsilon: 0.01));
    // 无拖拽指示条（D-UX45）。
    expect(find.byType(SheetDragHandle), findsNothing);
  });

  testWidgets('Android 小屏确认弹框按钮仍可见且无溢出（AC-UX44）', (tester) async {
    await pumpWithState(
      tester,
      const ImportState(
        phase: ImportPhase.confirming,
        source: DirectoryImportSource('/pics'),
        scan: _scan,
      ),
      viewSize: const Size(360, 480),
      platform: TargetPlatform.android,
    );
    showImportWizard(_viewContext(tester));
    await tester.pumpAndSettle();

    // 双排按钮固定可见（内容区滚动不挤压按钮）。
    expect(find.text('重新选择'), findsOneWidget);
    expect(find.text('开始导入'), findsOneWidget);
    expect(find.byType(SingleChildScrollView), findsWidgets);
    expect(find.byType(SheetDragHandle), findsNothing);
  });

  testWidgets('Windows 确认弹框仍为居中卡片，宽度 440（AC-UX44）', (tester) async {
    await pumpWithState(
      tester,
      const ImportState(
        phase: ImportPhase.confirming,
        source: FilesImportSource(['/a.png']),
        scan: _scan,
      ),
      viewSize: const Size(1400, 1000),
      platform: TargetPlatform.windows,
    );
    showImportWizard(_viewContext(tester));
    await tester.pumpAndSettle();

    // 非 Android 不渲染贴底卡片，仍走 FormSheet 居中。
    expect(find.byKey(const ValueKey('import_wizard_card')), findsNothing);
    expect(find.byType(SheetDragHandle), findsNothing);

    final wizardRect = tester.getRect(find.byType(ImportWizardView));
    expect(wizardRect.width, moreOrLessEquals(440, epsilon: 0.01));
    expect(wizardRect.center.dx, moreOrLessEquals(700, epsilon: 0.01));
  });
}

class _NullPicker implements FilePickerService {
  @override
  Future<String?> pickDirectory() async => null;

  @override
  Future<List<String>> pickFiles() async => const [];
}
