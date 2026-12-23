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
import 'import_result_view.dart';

/// 向导关闭方式（设计 D-P03：关闭 = 最小化，不取消）。
enum ImportWizardResult { done, viewLibrary }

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

/// 打开导入向导弹层（FormSheet，宽度固定 440）。
Future<ImportWizardResult?> showImportWizard(BuildContext context) {
  return showFormSheet<ImportWizardResult>(
    context: context,
    builder: (sheetContext) => const ImportWizardView(),
  );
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

    final isConfirming = state.phase == ImportPhase.confirming;
    final title = switch (state.phase) {
      ImportPhase.idle => l10n.importScanFailedTitle,
      ImportPhase.scanning => l10n.importScanning,
      ImportPhase.confirming => l10n.importTitle,
      ImportPhase.importing => l10n.importProgressTitle,
      ImportPhase.finished => l10n.importResultTitle,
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
        ImportPhase.finished => _buildResult(context, l10n, state, controller),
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

  Widget _buildResult(
    BuildContext context,
    AppLocalizations l10n,
    ImportState state,
    ImportController controller,
  ) {
    return ImportResultView(
      result: state.result!,
      onRetry: () => controller.retryFailed(),
      onViewLibrary: () =>
          Navigator.of(context).pop(ImportWizardResult.viewLibrary),
      onDone: () {
        controller.dismiss();
        Navigator.of(context).pop(ImportWizardResult.done);
      },
    );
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
