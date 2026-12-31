import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

import '../core/logging/app_logger.dart';
import '../features/import/application/import_controller.dart';
import '../features/import/domain/import_models.dart';
import '../features/import/presentation/import_wizard.dart';
import '../features/library/application/library_selection_controller.dart';
import '../features/library/application/meme_playback_controller.dart';
import '../features/library/presentation/library_page.dart';
import '../features/online_search/application/online_search_controller.dart';
import '../features/online_search/application/search_image_cache.dart';
import '../features/settings/presentation/settings_page.dart';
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
    // 应用非前台时清空动图播放槽（§2.7）；回到前台时请求网格按几何位置
    // 重算可见集（Issue #43：原先只清不建，导致回到主界面后动图不播放）。
    _lifecycleListener = AppLifecycleListener(
      onStateChange: (state) {
        if (state != AppLifecycleState.resumed) {
          ref.read(memePlaybackControllerProvider.notifier).clear();
          return;
        }
        ref.read(memePlaybackResyncProvider.notifier).bump();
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
    final searchActive = ref.watch(
      onlineSearchControllerProvider.select((state) => state.isActive),
    );

    return PopScope(
      canPop: !isMobile ||
          (section == AppSection.library && !multiSelectActive && !searchActive),
      onPopInvokedWithResult: (didPop, result) {
        if (didPop || !isMobile) {
          return;
        }
        // 返回键顺序（§2.11 / D-OS-04）：退出多选 → 退出搜索态 → 回到「库」→ 退出应用。
        if (multiSelectActive) {
          ref.read(librarySelectionControllerProvider.notifier).clear();
          return;
        }
        if (searchActive) {
          _exitSearch();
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

  void _exitSearch() {
    ref.read(searchImageCacheProvider).cancelDisplayDownloads();
    ref.read(onlineSearchControllerProvider.notifier).exit();
  }

  void _handleDestination(AppNavigationItem item) {
    final section = item.section;
    if (section == null) {
      unawaited(_handleImport());
      return;
    }
    final current = ref.read(navigationControllerProvider);
    if (section != current) {
      // 离开库页退出多选（A-M3-03）；筛选与滚动位置保持。
      ref.read(librarySelectionControllerProvider.notifier).clear();
      ref.read(navigationControllerProvider.notifier).select(section);
      if (section == AppSection.library) {
        // 切回库页后重新计算可见动图集（A-M3-03：可见集几何重算）。
        ref.read(memePlaybackResyncProvider.notifier).bump();
      }
    }
  }

  Future<void> _handleImport() async {
    // 导入结束后的切库 / 排序由 AppRoot 统一处理（D-UX13）。
    await pickSourceAndShowWizard(context, ref);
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
