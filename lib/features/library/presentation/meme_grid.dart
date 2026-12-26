import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:visibility_detector/visibility_detector.dart';

import '../../../app/l10n/generated/app_localizations.dart';
import '../../../app/theme/app_tokens.dart';
import '../../../app/widgets/app_glyphs.dart';
import '../../../core/db/app_database.dart' show Meme;
import '../../../core/logging/app_logger.dart';
import '../../../core/storage/storage_providers.dart';
import '../../../platform/platform_services.dart';
import '../../common/widgets/banner_feedback.dart';
import '../../common/widgets/checkerboard.dart';
import '../../common/widgets/delete_confirm_dialog.dart';
import '../../common/widgets/diagonal_stripes.dart';
import '../../common/widgets/outlined_shape.dart';
import '../../common/widgets/tag_picker_panel.dart';
import '../../settings/application/settings_controller.dart';
import '../../settings/domain/app_settings.dart' show AnimationPolicy;
import '../application/library_grid.dart';
import '../application/library_selection_controller.dart';
import '../application/meme_actions.dart';
import '../application/meme_playback_controller.dart';

/// 表情网格（D-P07 回退链 + M3 多选 / 角标 / 动图播放 / 分页 footer）。
class MemeGrid extends ConsumerWidget {
  const MemeGrid({
    super.key,
    required this.memes,
    this.scrollController,
    this.footer,
  });

  /// 瓦片圆角：与 `_MemeTile` 的裁剪和描边保持一致（D-L05）。
  static const double tileRadius = 12;

  static const double spacing = 12;

  /// 底部 48 = 计数行高 20 + 右下计数偏移 12–16 + 12 间距，保证计数不压瓦片。
  static const EdgeInsets padding = EdgeInsets.fromLTRB(24, 8, 24, 48);

  final List<Meme> memes;

  /// 页面持有的滚动控制器（筛选变化回顶与近底分页触发由页面监听）。
  final ScrollController? scrollController;

  /// 可选底部 footer：分页加载行 / 重试行。
  final Widget? footer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 描边令牌逐网格计算一次，避免逐瓦片重复派生（D-L05）。
    final outlineColor = AppTokens.tileOutline(Theme.of(context).colorScheme);
    // 预览图片框尺寸档位（FR-UX19 / D-UX19）：瓦片边长按档位取值。
    final tileExtent = ref.watch(
      settingsControllerProvider.select((settings) => settings.previewTileSize.extent),
    );
    // 表情包文件目录切换（FR-UX34）：memeDir 变化时重建网格，重新按新根目录
    // 解析原图 / 缩略图路径。
    ref.watch(settingsControllerProvider.select((settings) => settings.memeDir));
    return CustomScrollView(
      controller: scrollController,
      slivers: [
        SliverPadding(
          padding: padding,
          sliver: SliverGrid(
            gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: tileExtent,
              mainAxisSpacing: spacing,
              crossAxisSpacing: spacing,
            ),
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final meme = memes[index];
                return _MemeTile(
                  key: ValueKey('meme_tile_${meme.id}'),
                  meme: meme,
                  outlineColor: outlineColor,
                  tileExtent: tileExtent,
                );
              },
              childCount: memes.length,
            ),
          ),
        ),
        if (footer != null) SliverToBoxAdapter(child: footer),
      ],
    );
  }
}

class _MemeTile extends ConsumerStatefulWidget {
  const _MemeTile({
    super.key,
    required this.meme,
    required this.outlineColor,
    required this.tileExtent,
  });

  final Meme meme;

  /// 与画布可区分的低强调描边色，全网格统一（D-L05）。
  final Color outlineColor;

  /// 当前档位瓦片边长（逻辑 px），供动图原图解码上限计算（FR-UX19）。
  final double tileExtent;

  @override
  ConsumerState<_MemeTile> createState() => _MemeTileState();
}

class _MemeTileState extends ConsumerState<_MemeTile> {
  /// 复制进行中的守卫：快速连点不排队，直接忽略（click-copy.md §2.1）。
  bool _copying = false;

  /// 分享进行中的守卫：快速连点不排队（FR-UX15，沿用 shareImage 单次调用）。
  bool _sharing = false;

  /// 桌面悬停状态（悬停播放）。
  bool _hovered = false;

  Meme get meme => widget.meme;

  /// 桌面指针输入：悬停条 / 右键菜单仅桌面；移动悬停策略按静态（A-M3-04）。
  bool get _isDesktopInput {
    if (kIsWeb) {
      return false;
    }
    return switch (defaultTargetPlatform) {
      TargetPlatform.windows ||
      TargetPlatform.linux ||
      TargetPlatform.macOS => true,
      _ => false,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final selection = ref.watch(librarySelectionControllerProvider);
    final selected = selection.selectedIds.contains(meme.id);
    final multiSelectActive = selection.isActive;
    final policy = ref.watch(
      settingsControllerProvider.select((settings) => settings.animationPolicy),
    );
    final slot = ref.watch(
      memePlaybackControllerProvider.select(
        (visible) => MemePlaybackController.slotOf(visible, meme.id),
      ),
    );
    // 动图播放策略（§2.7）：staticOnly 不播；hover 仅桌面悬停；autoplay 按可见槽位。
    final playing = switch ((meme.isAnimated, policy)) {
      (false, _) => false,
      (true, AnimationPolicy.staticOnly) => false,
      (true, AnimationPolicy.hover) => _isDesktopInput && _hovered,
      (true, AnimationPolicy.autoplay) =>
        slot >= 0 && slot < MemePlaybackController.maxConcurrent,
    };

    Widget content = ClipRRect(
      borderRadius: BorderRadius.circular(MemeGrid.tileRadius),
      child: Semantics(
        image: true,
        label: meme.fileName,
        selected: selected,
        hint: multiSelectActive
            ? l10n.memeSelectedSemantics
            : _isDesktopInput
            ? l10n.copySemanticsHint
            : l10n.shareSemanticsHint,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _handleTap,
          onLongPress: _handleLongPress,
          // 描边盖在图片 / 回退 / 占位之上（D-L05）；选中态 primary + 2 px（§2.3）。
          child: OutlinedShape(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(MemeGrid.tileRadius),
            ),
            color: selected ? scheme.primary : widget.outlineColor,
            width: selected ? 2 : 1,
            child: Stack(
              fit: StackFit.expand,
              children: [
                // 斜线纹底（D-UX17）：整格图片框语义，垫在最底层；
                // 非正方形图 contain 后的留边露出斜线（D-UX31）。
                const DiagonalStripes(),
                // 棋盘格限定在图片显示矩形内（D-UX31）：contain 后的图片 rect，
                // 管 PNG 透明；留边不铺棋盘格。
                _buildCheckerboardLayer(),
                _buildImage(context, playing),
                // 右上角动图 `GIF` 角标（★ 收藏角标已由右下角按钮取代，D-UX16）。
                if (meme.isAnimated)
                  Positioned(
                    top: 6,
                    right: 6,
                    child: _buildBadges(l10n),
                  ),
                // 右下角五角星收藏按钮（D-UX16）：回显收藏态，独立热区不冒泡。
                Positioned(
                  right: 4,
                  bottom: 4,
                  child: _buildFavoriteButton(context, l10n),
                ),
                if (multiSelectActive || (_hovered && _isDesktopInput))
                  Positioned(
                    top: -8,
                    left: -8,
                    child: _buildCheckbox(context, selected),
                  ),
              ],
            ),
          ),
        ),
      ),
    );

    if (meme.isAnimated) {
      // 可见性只上报动图（静态图不占播放槽）。
      content = VisibilityDetector(
        key: ValueKey('meme_visibility_${meme.id}'),
        onVisibilityChanged: _handleVisibility,
        child: content,
      );
    }
    content = MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: content,
    );
    if (_isDesktopInput && !multiSelectActive) {
      // 多选模式下隐藏右键菜单（D-M3-09），统一由操作条承载。
      content = ContextMenuRegion(
        menuItems: _buildMenuItems(context, l10n),
        child: content,
      );
    }
    return content;
  }

  /// 棋盘格层：限定在图片 contain 显示矩形内（D-UX31）；宽高非法时回退整格。
  Widget _buildCheckerboardLayer() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final side = constraints.biggest.shortestSide;
        final rect = _containRect(side);
        return Align(
          alignment: Alignment.center,
          child: SizedBox(
            width: rect.width,
            height: rect.height,
            child: const Checkerboard(),
          ),
        );
      },
    );
  }

  /// 图片 contain 显示矩形（相对瓦片边长 [side]）；宽高非法（<= 0）回退正方形
  /// （整格，与现状一致）。横图左右贴边上下留边、竖图上下贴边左右留边。
  Size _containRect(double side) {
    final width = meme.width;
    final height = meme.height;
    if (width <= 0 || height <= 0) {
      return Size(side, side);
    }
    final aspect = width / height;
    if (aspect > 1) {
      return Size(side, side / aspect);
    }
    return Size(side * aspect, side);
  }

  /// 图层：动图播放时加载原图；非播放只加载缩略图；静态图保持既有回退链。
  /// 图片统一 `BoxFit.contain` 居中完整显示（FR-UX30 / D-UX30）。
  Widget _buildImage(BuildContext context, bool playing) {
    final paths = ref.watch(appPathsProvider);
    final thumbName = meme.thumbName;

    if (meme.isAnimated) {
      if (!playing) {
        // 动图缩略图缺失且不可播放时显示占位，不回落原图（避免误播放）。
        if (thumbName == null) {
          return const _MemePlaceholder();
        }
        return Image.file(
          paths.thumbFile(thumbName),
          fit: BoxFit.contain,
          errorBuilder: (context, error, stackTrace) =>
              const _MemePlaceholder(),
        );
      }
      final decodeCap = _decodeCap(context);
      return Image.file(
        paths.memeFile(meme.fileName),
        fit: BoxFit.contain,
        cacheWidth: decodeCap,
        cacheHeight: decodeCap,
        gaplessPlayback: true,
        errorBuilder: (context, error, stackTrace) {
          // 播放失败回退缩略图，再失败占位（§2.7）。
          AppLogger.warning('动图原图加载失败：${meme.fileName}，$error');
          if (thumbName == null) {
            return const _MemePlaceholder();
          }
          return Image.file(
            paths.thumbFile(thumbName),
            fit: BoxFit.contain,
            errorBuilder: (context, error, stackTrace) =>
                const _MemePlaceholder(),
          );
        },
      );
    }

    // 静态图：缩略图 → 原图 → 占位（D-P07）。
    return Image.file(
      thumbName != null
          ? paths.thumbFile(thumbName)
          : paths.memeFile(meme.fileName),
      fit: BoxFit.contain,
      errorBuilder: (context, error, stackTrace) {
        if (thumbName == null) {
          return const _MemePlaceholder();
        }
        return Image.file(
          paths.memeFile(meme.fileName),
          fit: BoxFit.contain,
          errorBuilder: (context, error, stackTrace) =>
              const _MemePlaceholder(),
        );
      },
    );
  }

  /// 动图原图解码上限：瓦片显示尺寸 × DPR，封顶 1024 px（§2.7）。
  int _decodeCap(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return (widget.tileExtent * dpr).round().clamp(64, 1024);
  }

  /// 角标：动图 `GIF` 胶囊，右上（§2.10；★ 收藏角标由右下角按钮取代，D-UX16）。
  Widget _buildBadges(AppLocalizations l10n) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          label: l10n.memeBadgeAnimated,
          child: ExcludeSemantics(
            child: _badgeCapsule(
              const Text(
                'GIF',
                style: TextStyle(
                  fontSize: 10,
                  height: 1.3,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFFFFFFFF),
                  letterSpacing: 0.5,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _badgeCapsule(Widget child) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0x8C000000),
        borderRadius: BorderRadius.circular(6),
      ),
      child: child,
    );
  }

  Widget _buildCheckbox(BuildContext context, bool selected) {
    return Checkbox(
      value: selected,
      isCircle: true,
      onChanged: (_) => _toggleSelection(),
    );
  }

  /// 右下角五角星收藏按钮（D-UX16）：回显收藏态（实心 + 主题色 / 空心描边），
  /// 独立热区（≥ 28 dp）吸收点击不触发瓦片复制 / 分享。
  Widget _buildFavoriteButton(BuildContext context, AppLocalizations l10n) {
    final scheme = Theme.of(context).colorScheme;
    final favorited = meme.favoritedAt != null;
    return Semantics(
      button: true,
      selected: favorited,
      label: favorited ? l10n.memeActionUnfavorite : l10n.memeActionFavorite,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => unawaited(_toggleFavorite()),
        child: Container(
          width: 28,
          height: 28,
          decoration: const BoxDecoration(
            color: Color(0x8C000000),
            shape: BoxShape.circle,
          ),
          child: Center(
            child: GlyphIcon(
              appStarGlyph,
              size: 16,
              fill: favorited ? 1 : 0,
              color: favorited ? scheme.primary : const Color(0xFFFFFFFF),
            ),
          ),
        ),
      ),
    );
  }

  /// 桌面右键菜单（§2.10）：复制 / 收藏切换 / 设标签 / 删除。
  List<PopupMenuItem> _buildMenuItems(
    BuildContext context,
    AppLocalizations l10n,
  ) {
    final favorited = meme.favoritedAt != null;
    return [
      PopupMenuItem(
        label: l10n.memeActionCopy,
        glyph: Glyphs.copy,
        onPressed: () => unawaited(_copyOriginalImage()),
      ),
      PopupMenuItem(
        label: favorited
            ? l10n.memeActionUnfavorite
            : l10n.memeActionFavorite,
        glyph: appStarGlyph,
        onPressed: () => unawaited(_toggleFavorite()),
      ),
      PopupMenuItem(
        label: l10n.memeActionTag,
        glyph: appTagGlyph,
        onPressed: () => unawaited(showTagPickerPanel(context, [meme.id])),
      ),
      PopupMenuItem(
        label: l10n.memeActionDelete,
        glyph: Glyphs.close,
        danger: true,
        onPressed: () => unawaited(_confirmDelete([meme.id])),
      ),
    ];
  }

  /// 单击分支（D-M3-01 / FR-UX15）：多选内切换选中；Ctrl 切换；Shift 范围选；
  /// 其余按平台分叉——桌面复制原图、移动唤起系统分享。
  void _handleTap() {
    final selection = ref.read(librarySelectionControllerProvider);
    final controller = ref.read(librarySelectionControllerProvider.notifier);
    if (selection.isActive) {
      controller.toggle(meme.id);
      return;
    }
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isControlPressed) {
      controller.toggle(meme.id);
      return;
    }
    if (keyboard.isShiftPressed) {
      controller.selectRange(meme.id, _loadedIds());
      return;
    }
    if (_isDesktopInput) {
      unawaited(_copyOriginalImage());
    } else {
      unawaited(_shareOriginalImage());
    }
  }

  /// 长按进入多选并选中该瓦片（§2.3）。
  void _handleLongPress() {
    unawaited(HapticFeedback.lightImpact());
    ref.read(librarySelectionControllerProvider.notifier).select(meme.id);
  }

  void _toggleSelection() {
    ref.read(librarySelectionControllerProvider.notifier).toggle(meme.id);
  }

  /// 当前已加载（可见分页内）的 id 顺序，供 Shift 范围选（A-M3-01）。
  List<int> _loadedIds() {
    final grid = ref.read(libraryGridProvider).value;
    if (grid == null) {
      return const [];
    }
    return [for (final meme in grid.memes) meme.id];
  }

  void _handleVisibility(VisibilityInfo info) {
    if (!mounted) {
      return;
    }
    final controller = ref.read(memePlaybackControllerProvider.notifier);
    if (info.visibleFraction > 0) {
      controller.markVisible(meme.id);
    } else {
      controller.markInvisible(meme.id);
    }
  }

  /// 点击即复制（D-C01 / D-C02）：复制**原图**，不复制缩略图。
  Future<void> _copyOriginalImage() {
    if (_copying) {
      return Future.value();
    }
    _copying = true;
    return showCopyFeedback(context, () async {
      try {
        final original = ref
            .read(appPathsProvider)
            .memeFile(meme.fileName)
            .path;
        await ref.read(platformServicesProvider).copyImage(original);
        return true;
      } finally {
        _copying = false;
      }
    });
  }

  /// 移动端点按分享（FR-UX15）：分享原图文件，不转码；进行中守卫防重。
  Future<void> _shareOriginalImage() {
    if (_sharing) {
      return Future.value();
    }
    _sharing = true;
    return showShareFeedback(context, () async {
      try {
        final original = ref
            .read(appPathsProvider)
            .memeFile(meme.fileName)
            .path;
        await ref.read(platformServicesProvider).shareImage(original);
      } finally {
        _sharing = false;
      }
    });
  }

  /// 单张收藏 / 取消收藏（右下角按钮与右键菜单共用，D-UX16）。
  Future<void> _toggleFavorite() async {
    final actions = ref.read(memeActionsProvider);
    try {
      if (meme.favoritedAt != null) {
        await actions.unfavorite([meme.id]);
      } else {
        await actions.favorite([meme.id]);
      }
    } catch (_) {
      if (!mounted) {
        return;
      }
      showAppBanner(
        context,
        AppLocalizations.of(context).commonErrorMessage,
        BannerLevel.error,
      );
    }
  }

  /// 删除确认后删除（§2.5）；失败保留现场并 Banner。
  Future<void> _confirmDelete(List<int> ids) async {
    final confirmed = await showDeleteConfirmDialog(
      context,
      count: ids.length,
    );
    if (!confirmed) {
      return;
    }
    try {
      await ref.read(memeActionsProvider).deleteMemes(ids);
    } catch (_) {
      if (!mounted) {
        return;
      }
      showAppBanner(
        context,
        AppLocalizations.of(context).commonErrorMessage,
        BannerLevel.error,
      );
    }
  }
}

class _MemePlaceholder extends StatelessWidget {
  const _MemePlaceholder();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
    );
  }
}
