import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

import '../core/db/sort.dart';
import '../core/logging/app_logger.dart';
import '../features/import/application/import_controller.dart';
import '../features/import/domain/import_models.dart';
import '../features/import/presentation/import_wizard.dart';
import '../features/library/application/library_filter_controller.dart';
import '../features/library/application/library_selection_controller.dart';
import '../features/library/application/meme_playback_controller.dart';
import '../features/library/presentation/library_page.dart';
import '../features/settings/presentation/settings_page.dart';
import '../features/tags/presentation/tags_page.dart';
import 'l10n/generated/app_localizations.dart';
import 'shell/app_dock.dart';
import 'shell/empty_scaffold_bar.dart';
import 'shell/grouped_sidebar.dart';
import 'shell/navigation_controller.dart';
import 'shell/navigation_destinations.dart';
import 'startup_tasks.dart';

class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  bool _startupStarted = false;
  AppLifecycleListener? _lifecycleListener;

  @override
  void initState() {
    super.initState();
    // 应用非前台时清空动图播放槽（§2.7）。
    _lifecycleListener = AppLifecycleListener(
      onStateChange: (state) {
        if (state != AppLifecycleState.resumed) {
          ref.read(memePlaybackControllerProvider.notifier).clear();
        }
      },
    );
    // 首帧后执行一次启动任务（D-P04）；重复挂载不重复执行。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_startupStarted) {
        return;
      }
      _startupStarted = true;
      unawaited(_runStartupTasks());
    });
  }

  @override
  void dispose() {
    _lifecycleListener?.dispose();
    super.dispose();
  }

  Future<void> _runStartupTasks() async {
    try {
      await ref.read(startupTasksProvider).run();
    } catch (error, stackTrace) {
      AppLogger.error('启动任务失败', error, stackTrace);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final isMobile = width < 840;
    final isGrouped = width >= 1080;
    final section = ref.watch(navigationControllerProvider);
    // 子页用 TickerMode 标记激活页：动图播放与快捷键据此判断（A-M3-03）。
    final body = IndexedStack(
      index: section.index,
      children: [
        TickerMode(
          enabled: section == AppSection.library,
          child: const LibraryPage(),
        ),
        TickerMode(
          enabled: section == AppSection.tags,
          child: const TagsPage(),
        ),
        TickerMode(
          enabled: section == AppSection.settings,
          child: const SettingsPage(),
        ),
      ],
    );
    final selectedIndex = desktopNavigationItems.indexWhere(
      (item) => item.section == section,
    );
    final multiSelectActive = ref.watch(
      librarySelectionControllerProvider.select((state) => state.isActive),
    );

    return PopScope(
      canPop: !isMobile ||
          (section == AppSection.library && !multiSelectActive),
      onPopInvokedWithResult: (didPop, result) {
        if (didPop || !isMobile) {
          return;
        }
        // 返回键顺序（§2.11）：先退出多选，再回「库」，最后才退出应用。
        if (multiSelectActive) {
          ref.read(librarySelectionControllerProvider.notifier).clear();
          return;
        }
        if (section != AppSection.library) {
          ref
              .read(navigationControllerProvider.notifier)
              .select(AppSection.library);
        }
      },
      child: PrismScaffold(
        bar: const EmptyScaffoldBar(),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildImportProgressBar(context),
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (isGrouped)
                    GroupedSidebar(
                      selectedSection: section,
                      onSelected: _handleDestination,
                    )
                  else if (!isMobile)
                    NavigationSidebar(
                      expanded: false,
                      selectedIndex: selectedIndex,
                      destinations: [
                        for (final item in desktopNavigationItems)
                          SidebarDestination(
                            glyph: item.glyph,
                            label: item.label(l10n),
                          ),
                      ],
                      onSelected: (index) =>
                          _handleDestination(desktopNavigationItems[index]),
                    ),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(
                        bottom: isMobile
                            ? NavigationDock.insetOf(context)
                            : 0,
                      ),
                      child: body,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        foot: isMobile
            ? AppDock(selectedSection: section, onSelected: _handleDestination)
            : null,
      ),
    );
  }

  void _handleDestination(AppNavigationItem item) {
    final section = item.section;
    if (section == null) {
      unawaited(_handleImport());
      return;
    }
    final current = ref.read(navigationControllerProvider);
    if (section != current) {
      // 离开库页退出多选（A-M3-03）；筛选 / 搜索 / 滚动位置保持。
      ref.read(librarySelectionControllerProvider.notifier).clear();
      ref.read(navigationControllerProvider.notifier).select(section);
    }
  }

  Future<void> _handleImport() async {
    final result = await pickSourceAndShowWizard(context, ref);
    if (!mounted || result != ImportWizardResult.viewLibrary) {
      return;
    }
    ref
        .read(navigationControllerProvider.notifier)
        .select(AppSection.library);
    // 最新导入优先，保证刚入库的内容立即可见（AC-IM-08）。
    ref
        .read(libraryFilterControllerProvider.notifier)
        .setSort(MemeSort.newest);
  }

  /// 导入进行中显示细进度条，点击恢复向导（AC-IM-07）。
  Widget _buildImportProgressBar(BuildContext context) {
    final state = ref.watch(importControllerProvider);
    if (state.phase != ImportPhase.importing) {
      return const SizedBox.shrink();
    }
    return GestureDetector(
      onTap: () => unawaited(showImportWizard(context)),
      child: LinearProgressIndicator(
        value: state.progress?.ratio,
        minHeight: 3,
      ),
    );
  }
}
