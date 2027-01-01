import 'dart:async';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../../app/l10n/generated/app_localizations.dart';
import '../../../core/logging/app_logger.dart';
import '../../../core/storage/storage_providers.dart';
import '../../../platform/platform_services.dart';
import '../../common/widgets/banner_feedback.dart';
import '../../import/domain/import_models.dart';
import '../../library/application/meme_playback_controller.dart';
import '../../library/presentation/grid_visibility.dart';
import '../../settings/application/settings_controller.dart';
import '../../settings/domain/app_settings.dart' show AnimationPolicy;
import '../../takeout/application/share_service.dart';
import '../application/online_search_controller.dart';
import '../application/search_image_cache.dart';
import '../application/search_import_service.dart';
import '../domain/meme_market.dart';

/// 在线搜索结果瓦片（FR-OS-04 / FR-OS-06 / FR-OS-07 / D-OS-01 / D-OS-09 /
/// D-OS-10 / D-OS-15 / D-OS-17）。
///
/// 复用本地图片框视觉（斜线底、棋盘格、描边、GIF 角标），但不提供勾选框、
/// 长按多选、Ctrl/Shift 多选、收藏按钮与右键菜单。单击先隐性导入再执行复制 / 分享。
class SearchResultTile extends ConsumerStatefulWidget {
  const SearchResultTile({
    super.key,
    required this.entry,
    required this.outlineColor,
    required this.tileExtent,
    required this.isInViewport,
  });

  final OnlineSearchEntry entry;
  final Color outlineColor;
  final double tileExtent;
  final bool isInViewport;

  @override
  ConsumerState<SearchResultTile> createState() => _SearchResultTileState();
}

class _SearchResultTileState extends ConsumerState<SearchResultTile> {
  bool _hovered = false;
  bool _importing = false;
  bool _loadedOnce = false;
  bool _previewLoadFailed = false;
  bool _isLazy = false;
  bool _lazyAnimated = false;
  bool _lastRequestedPlayAnimated = false;
  SearchImageDisplayResult? _displayResult;

  bool get _isDesktopInput => isDesktopInputPlatform();

  @override
  void initState() {
    super.initState();
    _maybeScheduleLoad();
  }

  @override
  void didUpdateWidget(SearchResultTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.entry.localId != widget.entry.localId ||
        oldWidget.entry.item != widget.entry.item) {
      _loadedOnce = false;
      _previewLoadFailed = false;
      _isLazy = false;
      _lazyAnimated = false;
      _displayResult = null;
      _lastRequestedPlayAnimated = false;
    }
    _maybeScheduleLoad();
  }

  void _maybeScheduleLoad() {
    if (!widget.isInViewport) {
      return;
    }
    final playing = _isPlayingInCurrentState();
    if (!_loadedOnce || _lastRequestedPlayAnimated != playing) {
      unawaited(_loadDisplay(playAnimated: playing));
    }
  }

  bool _isPlayingInCurrentState() {
    final policy = ref.read(
      settingsControllerProvider.select((settings) => settings.animationPolicy),
    );
    final slot = ref.read(
      memePlaybackControllerProvider.select(
        (visible) => MemePlaybackController.slotOf(visible, widget.entry.localId),
      ),
    );
    final isAnimated =
        _displayResult?.isAnimated ??
        _lazyAnimated ||
        (widget.entry.item.isAnimated ?? false);
    return switch ((isAnimated, policy)) {
      (false, _) => false,
      (true, AnimationPolicy.staticOnly) => false,
      (true, AnimationPolicy.hover) => _isDesktopInput && _hovered,
      (true, AnimationPolicy.autoplay) =>
        slot >= 0 && slot < MemePlaybackController.maxConcurrent,
    };
  }

  Future<void> _loadDisplay({required bool playAnimated}) async {
    // 严格受当前播放槽位 / 悬停策略约束（D-OS-10：最多 8 槽并发播放）。
    final requestPlay = playAnimated && _isPlayingInCurrentState();
    _loadedOnce = true;
    _lastRequestedPlayAnimated = requestPlay;
    try {
      final cache = ref.read(searchImageCacheProvider);
      final result = await cache.loadForDisplay(
        widget.entry.item,
        playAnimated: requestPlay,
        cancel: cache.displaySessionToken,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _previewLoadFailed = false;
        _isLazy = result.isLazy;
        if (result.isLazy) {
          _lazyAnimated = result.isAnimated;
          if (_displayResult?.staticBytes == null) {
            _displayResult = result;
          }
        } else {
          _lazyAnimated = false;
          _displayResult = result;
        }
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _previewLoadFailed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final item = widget.entry.item;
    final policy = ref.watch(
      settingsControllerProvider.select((settings) => settings.animationPolicy),
    );
    final slot = ref.watch(
      memePlaybackControllerProvider.select(
        (visible) => MemePlaybackController.slotOf(visible, widget.entry.localId),
      ),
    );
    final isAnimated =
        _displayResult?.isAnimated ??
        _lazyAnimated ||
        (item.isAnimated ?? false);
    final playing = switch ((isAnimated, policy)) {
      (false, _) => false,
      (true, AnimationPolicy.staticOnly) => false,
      (true, AnimationPolicy.hover) => _isDesktopInput && _hovered,
      (true, AnimationPolicy.autoplay) =>
        slot >= 0 && slot < MemePlaybackController.maxConcurrent,
    };

    // 槽位 / 悬停 / 策略变化时在视口内按需切换静态首帧与原图播放（D-OS-10）。
    if (widget.isInViewport &&
        _loadedOnce &&
        !_previewLoadFailed &&
        _lastRequestedPlayAnimated != playing) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            widget.isInViewport &&
            !_previewLoadFailed &&
            _lastRequestedPlayAnimated != playing) {
          unawaited(_loadDisplay(playAnimated: playing));
        }
      });
    }

    final label = (item.title != null && item.title!.trim().isNotEmpty)
        ? item.title!.trim()
        : item.id;

    Widget content = Semantics(
      image: true,
      label: label,
      hint: _isDesktopInput ? l10n.copySemanticsHint : l10n.shareSemanticsHint,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _handleTap,
        // 搜索结果不可多选（D-OS-09 / FR-OS-07）：不挂长按多选、不响应 Ctrl/Shift 多选。
        child: GridTileFrame(
          outlineColor: widget.outlineColor,
          width: item.width?.toDouble(),
          height: item.height?.toDouble(),
          showAnimatedBadge: isAnimated,
          animatedBadgeSemanticsLabel: l10n.memeBadgeAnimated,
          overlays: [
            if (_isLazy) _buildLazyOverlay(l10n),
            if (_previewLoadFailed && !_importing)
              _buildPreviewRetryButton(context, l10n),
            if (_importing) _buildImportingOverlay(),
          ],
          child: _buildImage(context, playing),
        ),
      ),
    );

    content = MouseRegion(
      onEnter: (_) {
        if (!_hovered) {
          setState(() => _hovered = true);
        }
      },
      onExit: (_) {
        if (_hovered) {
          setState(() => _hovered = false);
        }
      },
      child: content,
    );

    return content;
  }

  Widget _buildImage(BuildContext context, bool playing) {
    if (!widget.isInViewport && _displayResult == null) {
      return const GridTilePlaceholder();
    }
    if (_previewLoadFailed && _displayResult == null) {
      return const GridTilePlaceholder();
    }

    final result = _displayResult;
    if (result == null) {
      return const GridTilePlaceholder();
    }

    final decodeCap = gridDecodeCap(context, widget.tileExtent);

    if (playing && result.file != null) {
      final fallbackBytes = result.staticBytes;
      return Image.file(
        result.file!,
        fit: BoxFit.contain,
        cacheWidth: decodeCap,
        cacheHeight: decodeCap,
        gaplessPlayback: true,
        errorBuilder: (context, error, stackTrace) {
          AppLogger.warning('在线搜索动图原图加载失败：${widget.entry.item.id}，$error');
          if (fallbackBytes != null) {
            return Image.memory(fallbackBytes, fit: BoxFit.contain);
          }
          return const GridTilePlaceholder();
        },
      );
    }

    // 库内命中、非播放态：静态用缩略图、动图仅用缩略图（不回落原图），
    // 与本地瓦片 `MemeGrid._buildImage` 口径一致（I49 / D-I49-08）。
    if (result.fromLibrary && !playing) {
      final libraryThumb = result.libraryThumbFile;
      if (libraryThumb == null) {
        // 无缩略图的动图：渲染占位，避免误播放；静态图无缩略图时由构造器
        // 回落原图，file 必不为空。
        return result.file != null
            ? Image.file(
                result.file!,
                fit: BoxFit.contain,
                cacheWidth: decodeCap,
                cacheHeight: decodeCap,
                gaplessPlayback: true,
                errorBuilder: (context, error, stackTrace) =>
                    const GridTilePlaceholder(),
              )
            : const GridTilePlaceholder();
      }
      return Image.file(
        libraryThumb,
        fit: BoxFit.contain,
        gaplessPlayback: true,
        errorBuilder: (context, error, stackTrace) =>
            const GridTilePlaceholder(),
      );
    }

    if (result.staticBytes != null) {
      return Image.memory(
        result.staticBytes!,
        fit: BoxFit.contain,
        gaplessPlayback: true,
        errorBuilder: (context, error, stackTrace) =>
            const GridTilePlaceholder(),
      );
    }

    if (result.file != null) {
      return Image.file(
        result.file!,
        fit: BoxFit.contain,
        cacheWidth: decodeCap,
        cacheHeight: decodeCap,
        gaplessPlayback: true,
        errorBuilder: (context, error, stackTrace) =>
            const GridTilePlaceholder(),
      );
    }

    return const GridTilePlaceholder();
  }

  Widget _buildLazyOverlay(AppLocalizations l10n) {
    return Center(
      child: Container(
        key: ValueKey('online_search_lazy_${widget.entry.localId}'),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0x99000000),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          l10n.onlineSearchImageLazyHint,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 11,
            color: Color(0xFFFFFFFF),
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _buildPreviewRetryButton(BuildContext context, AppLocalizations l10n) {
    return Center(
      child: Semantics(
        button: true,
        label: l10n.onlineSearchImageLoadFailed,
        child: GestureDetector(
          key: ValueKey('online_search_preview_retry_${widget.entry.localId}'),
          behavior: HitTestBehavior.opaque,
          onTap: () {
            final playing = _isPlayingInCurrentState();
            unawaited(_loadDisplay(playAnimated: playing));
          },
          child: Container(
            width: 32,
            height: 32,
            decoration: const BoxDecoration(
              color: Color(0x99000000),
              shape: BoxShape.circle,
            ),
            child: const Center(
              child: GlyphIcon(
                Glyphs.arrowBack,
                size: 16,
                color: Color(0xFFFFFFFF),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildImportingOverlay() {
    return Container(
      color: const Color(0x66000000),
      child: Center(
        child: ActivityIndicator(
          key: ValueKey('online_search_tile_busy_${widget.entry.localId}'),
        ),
      ),
    );
  }

  /// 单击 / 点按：先隐性导入本地库，成功后再执行桌面复制 / 移动分享（FR-OS-06 /
  /// D-OS-02 / D-OS-09 / AC-OS-08 / AC-OS-09 / R-OS-02）。
  Future<void> _handleTap() async {
    final importService = ref.read(searchImportServiceProvider);
    final item = widget.entry.item;
    if (_importing || importService.isImporting(item.id)) {
      return;
    }

    setState(() => _importing = true);
    SearchImportResult? importResult;
    try {
      importResult = await importService.importItem(item);
    } catch (_) {
      if (mounted) {
        showAppBanner(
          context,
          AppLocalizations.of(context).onlineSearchDownloadFailed,
          BannerLevel.error,
        );
      }
      return;
    } finally {
      if (mounted) {
        setState(() => _importing = false);
      }
    }

    if (!mounted || importResult == null) {
      return;
    }

    if (!importResult.isSuccess) {
      final l10n = AppLocalizations.of(context);
      showAppBanner(
        context,
        _importFailureMessage(l10n, importResult),
        BannerLevel.error,
      );
      return;
    }

    final meme = importResult.meme!;
    if (_isDesktopInput) {
      final originalPath = ref
          .read(appPathsProvider)
          .memeFile(meme.fileName)
          .path;
      await showCopyFeedback(context, () async {
        await ref.read(platformServicesProvider).copyImage(originalPath);
        return true;
      });
    } else {
      ShareOutcome? outcome;
      final shared = await showShareFeedback(context, () async {
        outcome = await ref.read(shareServiceProvider).share(meme);
      });
      final result = outcome;
      if (!shared || result == null || !mounted) {
        return;
      }
      showShareOutcomeFeedback(context, result);
    }
  }

  String _importFailureMessage(
    AppLocalizations l10n,
    SearchImportResult result,
  ) {
    if (result.marketFailureCode != null) {
      return switch (result.marketFailureCode!) {
        MarketErrorCode.network || MarketErrorCode.timeout =>
          l10n.onlineSearchDownloadFailed,
        MarketErrorCode.tooLarge => l10n.importErrorTooLarge,
        _ => l10n.onlineSearchErrorUnknown,
      };
    }
    final reason = switch (result.importFailureCode) {
      ImportFailureCode.unsupportedFormat => l10n.importErrorUnsupportedFormat,
      ImportFailureCode.corruptedFile => l10n.importErrorCorruptedFile,
      ImportFailureCode.tooLarge => l10n.importErrorTooLarge,
      ImportFailureCode.permissionDenied => l10n.importErrorPermissionDenied,
      ImportFailureCode.notFound => l10n.importErrorNotFound,
      ImportFailureCode.sourceChanged => l10n.importErrorSourceChanged,
      ImportFailureCode.diskFull => l10n.importErrorDiskFull,
      ImportFailureCode.dbError => l10n.importErrorDbError,
      ImportFailureCode.unknown || null => l10n.importErrorUnknown,
    };
    return l10n.onlineSearchImportFailed(reason);
  }
}

/// 工具比较：避免无谓重建的条目 id 列表相等判定。
bool searchEntryIdsEqual(List<int> a, List<int> b) => listEquals(a, b);
