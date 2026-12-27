import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../../app/l10n/generated/app_localizations.dart';
import '../../../app/shell/empty_scaffold_bar.dart';
import '../application/import_controller.dart';
import '../domain/import_models.dart';
import '../domain/import_source.dart';
import 'import_confirm_view.dart';
import 'import_progress_view.dart';

/// 向导关闭方式：导入结束自动关闭（D-UX13），不再产出结果页。
enum ImportWizardResult { done }

/// 完整导入流程：直连系统多选文件选择器 → 控制器扫描 → 向导。
///
/// 来源选择弹层已下线（interaction-refine §2.1）；任务进行中直接恢复
/// 当前进度（D-I07），不打开选择器、不新建任务。
Future<ImportWizardResult?> pickSourceAndShowWizard(
  BuildContext context,
  WidgetRef ref,
) async {
  final controller = ref.read(importControllerProvider.notifier);
  if (controller.isBusy) {
    return showImportWizard(context);
  }
  final picked = await controller.chooseFiles();
  if (!picked || !context.mounted) {
    return null;
  }
  return showImportWizard(context);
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
  final picked = await controller.chooseFolder();
  if (!picked || !context.mounted) {
    return null;
  }
  return showImportWizard(context);
}

/// 导入结束的 Toast 文案与级别（D-UX13）：导入结束不再弹结果页，只发一条
/// 顶部居中 Toast；失败明细只进日志，不提供界面入口。
///
/// 返回 null 表示无可提示内容（成功 / 跳过 / 失败均为 0，理论上不会发生）。
({String text, BannerLevel level})? importResultToast(
  AppLocalizations l10n,
  ImportResult? result,
) {
  if (result == null) {
    return null;
  }
  if (result.status == ImportStatus.canceled) {
    return (text: l10n.importToastCanceled, level: BannerLevel.info);
  }
  final succeeded = result.succeeded;
  final skipped = result.skipped;
  final failed = result.failed;
  if (succeeded == 0 && failed > 0) {
    // 全部失败 / 中止（成功 0 且失败 > 0）。
    return (text: l10n.importToastFailed(failed), level: BannerLevel.error);
  }
  if (succeeded == 0 && skipped > 0) {
    // 全部跳过（成功 0）。
    return (text: l10n.importToastAllSkipped, level: BannerLevel.info);
  }
  if (succeeded == 0) {
    return null;
  }
  if (skipped == 0 && failed == 0) {
    return (
      text: l10n.importToastImported(succeeded),
      level: BannerLevel.success,
    );
  }
  if (skipped > 0 && failed == 0) {
    return (
      text: l10n.importToastImportedSkipped(succeeded, skipped),
      level: BannerLevel.info,
    );
  }
  if (skipped == 0) {
    return (
      text: l10n.importToastImportedFailed(succeeded, failed),
      level: BannerLevel.warning,
    );
  }
  return (
    text: l10n.importToastImportedSkippedFailed(succeeded, skipped, failed),
    level: BannerLevel.warning,
  );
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
class ImportWizardView extends ConsumerWidget {
  const ImportWizardView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(importControllerProvider);
    final controller = ref.read(importControllerProvider.notifier);
    final isCompact = ScaffoldSurface.of(context).isCompact;

    // 导入结束自动关闭弹层（D-UX13）：不再渲染结果页、无需用户点击。
    ref.listen(importControllerProvider, (previous, next) {
      if (next.phase == ImportPhase.finished) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (context.mounted) {
            Navigator.of(context).pop(ImportWizardResult.done);
          }
        });
      }
    });

    final isConfirming = state.phase == ImportPhase.confirming;
    final title = switch (state.phase) {
      ImportPhase.idle => l10n.importScanFailedTitle,
      ImportPhase.scanning => l10n.importScanning,
      ImportPhase.confirming => l10n.importTitle,
      ImportPhase.importing => l10n.importProgressTitle,
      // finished 由上方 ref.listen 自动关闭；此处不会实际展示。
      ImportPhase.finished => l10n.importProgressTitle,
    };

    return PrismScaffold(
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
        ImportPhase.idle => _ScanFailedView(error: state.scanError),
        ImportPhase.scanning => const _ScanningView(),
        ImportPhase.confirming => _buildConfirm(context, l10n, state, controller),
        ImportPhase.importing => ImportProgressView(
          progress: state.progress,
          onCancel: controller.cancel,
          onMinimize: () => Navigator.of(context).maybePop(),
        ),
        // finished 已由上方 ref.listen 自动关闭；空占位避免闪屏。
        ImportPhase.finished => const SizedBox.shrink(),
      },
    );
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

class _ScanningView extends StatelessWidget {
  const _ScanningView();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const LinearProgressIndicator(),
          const SizedBox(height: 16),
          Text(l10n.importScanning, style: AppTextStyle.body.of(context)),
        ],
      ),
    );
  }
}

class _ScanFailedView extends StatelessWidget {
  const _ScanFailedView({required this.error});

  final String? error;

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
                onPressed: () => Navigator.of(context).maybePop(),
                child: Text(l10n.commonClose),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
