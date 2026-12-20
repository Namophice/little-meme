import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show Material;
import 'package:prism_ui/prism_ui.dart';

import '../../../app/l10n/generated/app_localizations.dart';
import '../../../app/theme/app_tokens.dart';
import '../../../core/db/app_database.dart' show Meme;
import '../../../core/db/database_providers.dart';
import '../../../core/storage/storage_providers.dart';
import '../../../platform/platform_services.dart';
import '../../common/widgets/banner_feedback.dart';
import '../../common/widgets/outlined_shape.dart';
import '../../library/application/library_filter_controller.dart';
import '../../library/application/library_grid.dart';
import '../../library/presentation/meme_grid.dart';
import '../application/panel_controller.dart';
import '../application/window_mode_controller.dart';

/// 快捷面板（FR-M4-03 / FR-M4-04，take-out §4.2）。
///
/// 无边框置顶小面板内容：搜索 + 标签快速筛选 chips + 结果计数 + 网格；
/// 网格强制收藏优先（查询层排序，A-M4-04），筛选与库页共享
/// `libraryFilterControllerProvider`。键盘：↓ 进网格、方向键移动、Enter 复制、
/// Esc 隐藏；单击复制。复制成功后关闭面板（D-M4-01）。
class PanelPage extends ConsumerStatefulWidget {
  const PanelPage({super.key});

  @override
  ConsumerState<PanelPage> createState() => _PanelPageState();
}

class _PanelPageState extends ConsumerState<PanelPage> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  final ScrollController _scrollController = ScrollController();

  /// 搜索防抖（与库页 §2.1 同口径）：200 ms 后查询，清空立即生效。
  Timer? _searchDebounce;

  /// 网格键盘焦点索引；null = 焦点在搜索框（未进入网格）。
  int? _focusedIndex;

  /// 当前列数（布局时计算，键盘导航用）。
  int _columns = 1;

  /// 复制进行中守卫：快速连点 / 连按 Enter 不重复（click-copy §2.1）。
  bool _copying = false;

  @override
  void initState() {
    super.initState();
    _searchController.text =
        ref.read(libraryFilterControllerProvider).query;
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    _searchFocus.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _handleSearchChanged(String text) {
    _searchDebounce?.cancel();
    if (text.trim().isEmpty) {
      ref.read(libraryFilterControllerProvider.notifier).setQuery('');
      return;
    }
    _searchDebounce = Timer(const Duration(milliseconds: 200), () {
      if (!mounted) {
        return;
      }
      ref.read(libraryFilterControllerProvider.notifier).setQuery(text);
    });
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape) {
      if (event is KeyDownEvent) {
        unawaited(
          ref.read(windowModeControllerProvider.notifier).dismissPanel(),
        );
      }
      return KeyEventResult.handled;
    }
    if (_isEditingText() && key != LogicalKeyboardKey.arrowDown) {
      // 搜索框聚焦时除 ↓ 外放行给文本编辑。
      return KeyEventResult.ignored;
    }
    final grid = ref.read(panelGridProvider).value;
    final count = grid?.memes.length ?? 0;
    if (count == 0) {
      return KeyEventResult.ignored;
    }
    final current = _focusedIndex;
    switch (key) {
      case LogicalKeyboardKey.arrowDown:
        // null（搜索框）→ 0；网格内 → 下移一行。
        _setFocusedIndex((current ?? -_columns) + _columns, count);
        return KeyEventResult.handled;
      case LogicalKeyboardKey.arrowUp:
        if (current == null) {
          return KeyEventResult.handled;
        }
        final target = current - _columns;
        if (target < 0) {
          // 首行 ↑ 回搜索框。
          _setFocusedIndex(null, count);
          _searchFocus.requestFocus();
        } else {
          _setFocusedIndex(target, count);
        }
        return KeyEventResult.handled;
      case LogicalKeyboardKey.arrowLeft:
        if (current != null) {
          _setFocusedIndex(current - 1, count);
        }
        return KeyEventResult.handled;
      case LogicalKeyboardKey.arrowRight:
        if (current != null) {
          _setFocusedIndex(current + 1, count);
        }
        return KeyEventResult.handled;
      case LogicalKeyboardKey.enter:
      case LogicalKeyboardKey.numpadEnter:
        final index = current ?? 0;
        _setFocusedIndex(index, count);
        unawaited(_copyMeme(grid!.memes[index]));
        return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  bool _isEditingText() {
    final focusContext = FocusManager.instance.primaryFocus?.context;
    if (focusContext == null) {
      return false;
    }
    return focusContext.widget is EditableText ||
        focusContext.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  void _setFocusedIndex(int? index, int count) {
    final clamped = index == null
        ? null
        : math.max(0, math.min(index, count - 1));
    if (clamped == _focusedIndex) {
      return;
    }
    setState(() => _focusedIndex = clamped);
    if (clamped != null) {
      _scrollFocusedIntoView(clamped);
    }
  }

  /// 按行高滚动保证焦点瓦片可见（确定性几何，见 [_PanelGrid] 列数公式）。
  void _scrollFocusedIntoView(int index) {
    if (!_scrollController.hasClients) {
      return;
    }
    final tileWidth =
        (_scrollController.position.viewportDimension -
            MemeGrid.spacing * (_columns - 1)) /
        _columns;
    final pitch = tileWidth + MemeGrid.spacing;
    final row = index ~/ _columns;
    final target = math.max(
      0.0,
      row * pitch - (_scrollController.position.viewportDimension - pitch) / 2,
    );
    _scrollController.animateTo(
      target.clamp(0.0, _scrollController.position.maxScrollExtent),
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOut,
    );
  }

  /// 复制并关闭（D-M4-01 / AC-M4-03）：失败保留面板。
  Future<void> _copyMeme(Meme meme) async {
    if (_copying) {
      return;
    }
    _copying = true;
    try {
      final copied = await showCopyFeedback(context, () async {
        await ref
            .read(platformServicesProvider)
            .copyImage(ref.read(appPathsProvider).memeFile(meme.fileName).path);
        return true;
      });
      if (copied && mounted) {
        await ref.read(windowModeControllerProvider.notifier).dismissPanel();
      }
    } finally {
      _copying = false;
    }
  }

  /// 滚动近底自动加载下一页（与库页同口径，距底约 320 px）。
  void _onScroll() {
    if (!_scrollController.hasClients) {
      return;
    }
    final position = _scrollController.position;
    if (position.pixels < position.maxScrollExtent - 320) {
      return;
    }
    final grid = ref.read(panelGridProvider);
    final data = grid.value;
    final limit = ref.read(panelGridLimitProvider);
    if (data == null ||
        !data.hasMore ||
        grid.isLoading ||
        grid.hasError ||
        data.memes.length < limit ||
        !data.filter.isSameQueryAs(
          ref.read(libraryFilterControllerProvider).toMemeFilter(),
        )) {
      return;
    }
    ref.read(panelGridLimitProvider.notifier).loadMore();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final filters = ref.watch(libraryFilterControllerProvider);
    final grid = ref.watch(panelGridProvider);
    final resultCount = ref.watch(libraryResultCountProvider).value ?? 0;
    final data = grid.value;

    return Material(
      color: scheme.surface,
      child: Focus(
        autofocus: true,
        onKeyEvent: _handleKeyEvent,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: SearchField(
                key: const ValueKey('panel_search_field'),
                controller: _searchController,
                focusNode: _searchFocus,
                autofocus: true,
                hintText: l10n.librarySearchHint,
                onChanged: _handleSearchChanged,
              ),
            ),
            SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  _chip(
                    label: l10n.libraryAll,
                    selected: filters.isAllSelected,
                    onTap: () => ref
                        .read(libraryFilterControllerProvider.notifier)
                        .selectAll(),
                  ),
                  _chip(
                    label: l10n.libraryFavorites,
                    selected: filters.onlyFavorites,
                    onTap: () => ref
                        .read(libraryFilterControllerProvider.notifier)
                        .selectFavorites(),
                  ),
                  _chip(
                    label: l10n.libraryUntagged,
                    selected: filters.onlyUntagged,
                    onTap: () => ref
                        .read(libraryFilterControllerProvider.notifier)
                        .selectUntagged(),
                  ),
                  const SizedBox(width: 8),
                  for (final summary
                      in ref.watch(tagSummariesProvider).value ?? const [])
                    _chip(
                      label: summary.tag.name,
                      selected: filters.selectedTagIds.contains(summary.tag.id),
                      onTap: () => ref
                          .read(libraryFilterControllerProvider.notifier)
                          .toggleTag(summary.tag.id),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              child: Text(
                l10n.libraryCount(resultCount),
                style: AppTextStyle.footnote.of(context),
              ),
            ),
            Expanded(
              child: data == null || data.memes.isEmpty
                  ? Center(
                      child: Text(
                        l10n.panelEmpty,
                        style: AppTextStyle.footnote.of(context),
                      ),
                    )
                  : _PanelGrid(
                      memes: data.memes,
                      focusedIndex: _focusedIndex,
                      scrollController: _scrollController,
                      onScroll: _onScroll,
                      onColumnsChanged: (columns) => _columns = columns,
                      onTapMeme: (meme) => unawaited(_copyMeme(meme)),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  /// 标签快速筛选 chips（与库页共享筛选状态，A-M4-04）。
  Widget _chip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: PressRegion(
        onTap: onTap,
        overlay: PressRegion.pressOverlay,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: selected ? scheme.primaryContainer : null,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected ? scheme.primary : scheme.outlineVariant,
            ),
          ),
          child: Text(
            label,
            style: AppTextStyle.footnote.of(context).copyWith(
              color: selected ? scheme.onPrimaryContainer : null,
            ),
          ),
        ),
      ),
    );
  }
}

/// 面板网格：固定列数（与库页 `maxCrossAxisExtent` 同目标），确定性行高供
/// 键盘导航滚动；瓦片仅承载「单击复制」，不带多选 / 悬停条 / 右键菜单
/// （A-M4-03）。
class _PanelGrid extends StatelessWidget {
  const _PanelGrid({
    required this.memes,
    required this.focusedIndex,
    required this.scrollController,
    required this.onScroll,
    required this.onColumnsChanged,
    required this.onTapMeme,
  });

  final List<Meme> memes;
  final int? focusedIndex;
  final ScrollController scrollController;
  final VoidCallback onScroll;
  final ValueChanged<int> onColumnsChanged;
  final ValueChanged<Meme> onTapMeme;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const padding = EdgeInsets.fromLTRB(16, 8, 16, 16);
        final available = constraints.maxWidth - padding.horizontal;
        final columns = math.max(
          1,
          ((available + MemeGrid.spacing) /
                  (MemeGrid.maxCrossAxisExtent + MemeGrid.spacing))
              .ceil(),
        );
        onColumnsChanged(columns);
        return NotificationListener<ScrollNotification>(
          onNotification: (notification) {
            onScroll();
            return false;
          },
          child: GridView.builder(
            controller: scrollController,
            padding: padding,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              mainAxisSpacing: MemeGrid.spacing,
              crossAxisSpacing: MemeGrid.spacing,
              childAspectRatio: 1,
            ),
            itemCount: memes.length,
            itemBuilder: (context, index) {
              final meme = memes[index];
              return _PanelTile(
                key: ValueKey('panel_tile_${meme.id}'),
                meme: meme,
                focused: focusedIndex == index,
                onTap: () => onTapMeme(meme),
              );
            },
          ),
        );
      },
    );
  }
}

/// 面板瓦片：缩略图 → 原图 → 占位（同库页 D-P07 回退链），单击复制。
class _PanelTile extends ConsumerWidget {
  const _PanelTile({
    super.key,
    required this.meme,
    required this.focused,
    required this.onTap,
  });

  final Meme meme;
  final bool focused;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final outlineColor = AppTokens.tileOutline(scheme);
    return Semantics(
      image: true,
      label: meme.fileName,
      hint: l10n.copySemanticsHint,
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(MemeGrid.tileRadius),
          child: OutlinedShape(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(MemeGrid.tileRadius),
            ),
            color: focused ? scheme.primary : outlineColor,
            width: focused ? 2 : 1,
            child: _buildImage(context, ref),
          ),
        ),
      ),
    );
  }

  Widget _buildImage(BuildContext context, WidgetRef ref) {
    final paths = ref.watch(appPathsProvider);
    final thumbName = meme.thumbName;
    return Image.file(
      thumbName != null
          ? paths.thumbFile(thumbName)
          : paths.memeFile(meme.fileName),
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) {
        if (thumbName == null) {
          return const _PanelPlaceholder();
        }
        return Image.file(
          paths.memeFile(meme.fileName),
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) =>
              const _PanelPlaceholder(),
        );
      },
    );
  }
}

class _PanelPlaceholder extends StatelessWidget {
  const _PanelPlaceholder();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ColoredBox(color: scheme.surfaceContainerHighest);
  }
}
