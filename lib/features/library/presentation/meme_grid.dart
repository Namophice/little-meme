import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../../app/l10n/generated/app_localizations.dart';
import '../../../core/db/app_database.dart' show Meme;
import '../../../core/logging/app_logger.dart';
import '../../../core/storage/storage_providers.dart';
import '../../../platform/platform_services.dart';

/// 只读表情网格（D-P07）：缩略图优先，缺失回退原图，再失败显示占位。
class MemeGrid extends StatelessWidget {
  const MemeGrid({super.key, required this.memes});

  final List<Meme> memes;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 160,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
      ),
      itemCount: memes.length,
      itemBuilder: (context, index) => _MemeTile(meme: memes[index]),
    );
  }
}

class _MemeTile extends ConsumerStatefulWidget {
  const _MemeTile({required this.meme});

  final Meme meme;

  @override
  ConsumerState<_MemeTile> createState() => _MemeTileState();
}

class _MemeTileState extends ConsumerState<_MemeTile> {
  /// 复制进行中的守卫：快速连点不排队，直接忽略（click-copy.md §2.1）。
  bool _copying = false;

  @override
  Widget build(BuildContext context) {
    final paths = ref.watch(appPathsProvider);
    final thumbName = widget.meme.thumbName;

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Semantics(
        image: true,
        label: widget.meme.fileName,
        hint: AppLocalizations.of(context).copySemanticsHint,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => unawaited(_copyOriginalImage()),
          child: Image.file(
            thumbName != null
                ? paths.thumbFile(thumbName)
                : paths.memeFile(widget.meme.fileName),
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) {
              if (thumbName == null) {
                return const _MemePlaceholder();
              }
              // 缩略图缺失 / 损坏：回退原图，再失败显示占位。
              return Image.file(
                paths.memeFile(widget.meme.fileName),
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) =>
                    const _MemePlaceholder(),
              );
            },
          ),
        ),
      ),
    );
  }

  /// 点击即复制（D-C01 / D-C02）：复制**原图**，不复制缩略图。
  Future<void> _copyOriginalImage() async {
    if (_copying) {
      return;
    }
    setState(() => _copying = true);
    final l10n = AppLocalizations.of(context);
    try {
      final original = ref
          .read(appPathsProvider)
          .memeFile(widget.meme.fileName)
          .path;
      await ref.read(platformServicesProvider).copyImage(original);
      if (!mounted) {
        return;
      }
      _showBanner(l10n.copySuccess, BannerLevel.success);
    } on UnsupportedError {
      if (!mounted) {
        return;
      }
      _showBanner(l10n.copyUnsupported, BannerLevel.warning);
    } on FileSystemException catch (error) {
      AppLogger.warning('复制图片失败，文件不可读：$error');
      if (!mounted) {
        return;
      }
      _showBanner(l10n.copyFileUnreadable, BannerLevel.error);
    } catch (error, stackTrace) {
      AppLogger.error('复制图片失败', error, stackTrace);
      if (!mounted) {
        return;
      }
      _showBanner(l10n.copyFailed, BannerLevel.error);
    } finally {
      if (mounted) {
        setState(() => _copying = false);
      }
    }
  }

  /// 轻提示（D-C03）；无 Banner 容器时静默降级，仅记日志。
  void _showBanner(String text, BannerLevel level) {
    final bannerHost = BannerHost.maybeOf(context);
    if (bannerHost == null) {
      AppLogger.info(text);
      return;
    }
    bannerHost.show(text, level: level);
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
