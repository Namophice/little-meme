import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../../app/l10n/generated/app_localizations.dart';
import '../../../app/shell/empty_scaffold_bar.dart';
import '../../../core/logging/app_logger.dart';
import '../../common/widgets/progress_dialog_guard.dart';
import '../application/import_controller.dart';
import '../domain/import_models.dart';
import '../domain/import_source.dart';
import 'import_confirm_view.dart';
import 'import_progress_view.dart';

/// 向导关闭方式（Issue #31 / PDG 系列）。
enum ImportWizardResult {
  /// 导入终态结果态点击「关闭」。
  done,

  /// 扫描取消 / 扫描失败后点击「关闭」。
  closed,
}

/// 完整导入流程：直连系统多选文件选择器 → 控制器扫描 → 向导。
///
/// 来源选择弹层已下线（interaction-refine §2.1）；任务进行中直接恢复
/// 当前进度（D-I07），不打开选择器、不新建任务。选定来源后立即打开向导进入
/// 「正在扫描…」模态弹框（D-PDG-04）。
Future<ImportWizardResult?> pickSourceAndShowWizard(
  BuildContext context,
  WidgetRef ref,
) async {
  final controller = ref.read(importControllerProvider.notifier);
  if (controller.isBusy) {
    return showImportWizard(context);
  }
  final picked = await controller.pickFilesAndStartScan();
  if (!picked || !context.mounted) {
    return null;
  }
  final result = await showImportWizard(context);
  // 用户在确认态主动关闭确认弹窗（返回 null）→ 复位控制器，避免残留确认态。
  if (result == null && context.mounted) {
    controller.dismiss();
  }
  return result;
}

/// 目录导入流程（桌面空库空态 / 首启引导）：直连系统目录选择器 → 扫描 → 向导。
Future<ImportWizardResult?> pickFolderAndShowWizard(
  BuildContext context,
  WidgetRef ref,
) async {
  final controller = ref.read(importControllerProvider.notifier);
  if (controller.isBusy) {
    return showImportWizard(context);
  }
  final picked = await controller.pickFolderAndStartScan();
  if (!picked || !context.mounted) {
    return null;
  }
  final result = await showImportWizard(context);
  if (result == null && context.mounted) {
    controller.dismiss();
  }
  return result;
}

/// 导入终态结果态的展示文案（D-PDG-03：结果原地展示，不再发 Toast）。
///
/// 返回 null 表示无可提示内容（成功 / 跳过 / 失败均为 0，理论上不会发生）。
String? importResultText(AppLocalizations l10n, ImportResult? result) {
  if (result == null) {
    return null;
  }
  if (result.status == ImportStatus.canceled) {
    return l10n.importToastCanceled;
  }
  final succeeded = result.succeeded;
  final skipped = result.skipped;
  final failed = result.failed;
  if (succeeded == 0 && failed > 0) {
    return l10n.importToastFailed(failed);
  }
  if (succeeded == 0 && skipped > 0) {
    return l10n.importToastAllSkipped;
  }
  if (succeeded == 0) {
    return null;
  }
  if (skipped == 0 && failed == 0) {
    return l10n.importToastImported(succeeded);
  }
  if (skipped > 0 && failed == 0) {
    return l10n.importToastImportedSkipped(succeeded, skipped);
  }
  if (skipped == 0) {
    return l10n.importToastImportedFailed(succeeded, failed);
  }
  return l10n.importToastImportedSkippedFailed(succeeded, skipped, failed);
}

/// 打开导入向导弹层：桌面居中卡片（FormSheet，宽度固定 440）；Android 贴底
/// 悬浮卡片（D-UX44）。平台判定用 [defaultTargetPlatform]，非宽度断点。
Future<ImportWizardResult?> showImportWizard(BuildContext context) {
  if (defaultTargetPlatform == TargetPlatform.android) {
    return _showMobileImportWizard(context);
  }
  return showFormSheet<ImportWizardResult>(
    context: context,
    builder: (sheetContext) => const ImportWizardView(),
  );
}

/// Android 贴底悬浮卡片（D-UX44）：保留左右边距与 440 上限、水平居中、垂直贴
/// 屏底（系统安全区 + 16 dp）。不再走 prism_ui 通栏 SnapSheet，因此顶部不渲染
/// 拖拽指示条（D-UX45），也无需全局改动其他业务弹层。
///
/// 遮罩 / Android 返回键 / ESC 的关闭由 [ImportWizardView] 内的
/// [DialogCloseGuard]（`PopScope(canPop: !locked)`）统一经 `maybePop` 拦截。
Future<ImportWizardResult?> _showMobileImportWizard(BuildContext context) {
  return showGeneralDialog<ImportWizardResult>(
    context: context,
    barrierDismissible: true,
    barrierLabel: AppLocalizations.of(context).commonClose,
    barrierColor: Theme.of(context).colorScheme.modalScrim,
    transitionDuration: const Duration(milliseconds: 250),
    pageBuilder: (context, animation, secondaryAnimation) =>
        const _MobileImportSheet(child: ImportWizardView()),
    transitionBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      return SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.15),
          end: Offset.zero,
        ).animate(curved),
        child: FadeTransition(opacity: curved, child: child),
      );
    },
  );
}

/// Android 贴底悬浮卡片容器：水平居中、垂直贴屏底，左右各留 16 边距、上限 440。
/// 用 [SheetProvider] 以 `formSheet` 类型包裹内容，使内部 [PrismScaffold] 走紧凑
/// 布局且不渲染拖拽指示条（`hasDragHandle` 仅对 `bottomSheet` 为真）。
class _MobileImportSheet extends StatelessWidget {
  const _MobileImportSheet({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Align(
      alignment: Alignment.bottomCenter,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Surface(
              key: const ValueKey('import_wizard_card'),
              color: SurfaceLevel.page.colorOf(scheme),
              shape: formSheetShape,
              clipBehavior: Clip.antiAlias,
              child: SheetProvider(
                type: SheetType.formSheet,
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 按控制器 phase 切换视图的向导容器。
///
/// 非确认态（scanning / importing / finished / scanCanceled / idle(scanError)）
/// 均视为锁定态：由 [DialogCloseGuard] 阻断遮罩点击、ESC、Android 返回键，并加
/// 全局进度锁（D-PDG-01 / D-PDG-04）。
class ImportWizardView extends ConsumerWidget {
  const ImportWizardView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(importControllerProvider);
    final controller = ref.read(importControllerProvider.notifier);
    final isCompact = ScaffoldSurface.of(context).isCompact;

    final isLocked = state.phase != ImportPhase.confirming;
    final isConfirming = state.phase == ImportPhase.confirming;
    final title = switch (state.phase) {
      ImportPhase.idle => l10n.importScanFailedTitle,
      ImportPhase.scanning => l10n.importScanning,
      ImportPhase.confirming => l10n.importTitle,
      ImportPhase.importing => l10n.importProgressTitle,
      ImportPhase.finished => l10n.importResultTitle,
      ImportPhase.scanCanceled => l10n.importScanCanceledTitle,
    };

    return DialogCloseGuard(
      locked: isLocked,
      lockKey: 'import',
      child: PrismScaffold(
        // 确认步去 title（D-UX08）：零高度顶栏，内容区从顶部开始；其余步保留标题。
        bar: isConfirming
            ? const EmptyScaffoldBar()
            : ScaffoldBar(
                isCompact: isCompact,
                listenable: kAlwaysDismissedAnimation,
                loading: const AlwaysStoppedAnimation<bool>(false),
                builder: (context) => AppBar(title: Text(title)),
              ),
        body: switch (state.phase) {
          ImportPhase.idle => _ScanFailedView(
            error: state.scanError,
            onClose: () => _close(
              context,
              controller,
              ImportWizardResult.closed,
              null,
            ),
          ),
          ImportPhase.scanning => _ScanningView(
            scanProgress: state.scanProgress,
            onCancel: controller.cancel,
          ),
          ImportPhase.confirming => _buildConfirm(
            context,
            l10n,
            state,
            controller,
          ),
          ImportPhase.importing => ImportProgressView(
            progress: state.progress,
            onCancel: controller.cancel,
          ),
          ImportPhase.finished => _ImportResultView(
            result: state.result,
            onClose: () => _close(
              context,
              controller,
              ImportWizardResult.done,
              state.result,
            ),
          ),
          ImportPhase.scanCanceled => _ScanCanceledView(
            onClose: () => _close(
              context,
              controller,
              ImportWizardResult.closed,
              null,
            ),
          ),
        },
      ),
    );
  }

  /// 终态关闭：写失败明细日志 → 复位控制器 → 关闭弹层并回传结果。
  void _close(
    BuildContext context,
    ImportController controller,
    ImportWizardResult result,
    ImportResult? importResult,
  ) {
    if (result == ImportWizardResult.done) {
      for (final failure
          in importResult?.failures ?? const <ImportFailure>[]) {
        AppLogger.warning(
          '导入失败：${failure.displayName}（${failure.code.name}）',
        );
      }
    }
    controller.dismiss();
    Navigator.of(context).pop(result);
  }

  Widget _buildConfirm(
    BuildContext context,
    AppLocalizations l10n,
    ImportState state,
    ImportController controller,
  ) {
    final scan = state.scan!;
    final source = state.source;
    final isDirectory = source is DirectoryImportSource;

    return ImportConfirmView(
      scan: scan,
      isDirectory: isDirectory,
      includeSubdirectories: state.options.includeSubdirectories,
      onStart: () => controller.start(),
      onReselect: () => _reselect(controller, source),
      onIncludeSubdirectoriesChanged: (value) =>
          controller.setIncludeSubdirectories(value),
    );
  }

  /// 重新选择（D-UX10）：重新打开系统选择器（文件 → 多选文件 / 目录 → 目录
  /// 选择），选完替换原选择并重扫刷新；取消则原样返回（选择与开关不变）。
  Future<void> _reselect(
    ImportController controller,
    ImportSource? source,
  ) async {
    if (source is DirectoryImportSource) {
      await controller.chooseFolder();
    } else {
      await controller.chooseFiles();
    }
  }
}

/// 扫描中视图：不确定进度条 + 已扫描计数 + 取消（须二次确认）。
class _ScanningView extends StatelessWidget {
  const _ScanningView({required this.scanProgress, required this.onCancel});

  final ScanProgress? scanProgress;
  final VoidCallback onCancel;

  Future<void> _confirmCancel(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showFloatingDialog<bool>(
      context: context,
      child: AlertDialog(
        title: l10n.importScanCancelConfirmTitle,
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.importScanCancelConfirmContinue),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.importScanCancelConfirmAction),
          ),
        ],
        child: Text(l10n.importScanCancelConfirmBody),
      ),
    );
    if (confirmed == true) {
      onCancel();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final count = scanProgress?.scannedCount;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const LinearProgressIndicator(),
          const SizedBox(height: 16),
          if (count != null)
            Text(
              l10n.importScanCount(count),
              style: AppTextStyle.body.of(context),
            ),
          const SizedBox(height: 8),
          Text(
            l10n.progressLockedHint,
            style: AppTextStyle.footnote.of(context),
          ),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              OutlinedButton(
                onPressed: () => _confirmCancel(context),
                child: Text(l10n.commonCancel),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 扫描失败视图：展示错误信息 + 可用「关闭」按钮（锁定态仅按钮可关）。
class _ScanFailedView extends StatelessWidget {
  const _ScanFailedView({required this.error, required this.onClose});

  final String? error;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            error ?? l10n.commonLoadError,
            style: AppTextStyle.body.of(context),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              FilledButton(
                onPressed: onClose,
                child: Text(l10n.commonClose),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 扫描取消视图：原地展示「已取消扫描」+ 可用「关闭」按钮。
class _ScanCanceledView extends StatelessWidget {
  const _ScanCanceledView({required this.onClose});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.importScanCanceledBody,
            style: AppTextStyle.body.of(context),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              FilledButton(
                onPressed: onClose,
                child: Text(l10n.commonClose),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 导入终态结果视图（D-PDG-03）：原地展示结果计数 + 单一可用「关闭」按钮，
/// 不自动关闭。
class _ImportResultView extends StatelessWidget {
  const _ImportResultView({required this.result, required this.onClose});

  final ImportResult? result;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = importResultText(l10n, result);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (text != null)
            Text(text, style: AppTextStyle.body.of(context)),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              FilledButton(
                onPressed: onClose,
                child: Text(l10n.commonClose),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
