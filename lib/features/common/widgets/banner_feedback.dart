import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../../core/logging/app_logger.dart';
import '../../../app/l10n/generated/app_localizations.dart';

/// 轻提示（D-C03）：无 Banner 容器时静默降级，仅记日志。
void showAppBanner(BuildContext context, String text, BannerLevel level) {
    final bannerHost = BannerHost.maybeOf(context);
    if (bannerHost == null) {
        AppLogger.info(text);
        return;
    }
    bannerHost.show(text, level: level);
}

/// 复制动作的统一反馈（click-copy.md §2.2）：成功 / 不支持 / 文件不可读 /
/// 失败分色轻提示；`copy` 返回 false 表示没有可复制内容，不提示。
///
/// 瓦片点击、悬停快捷条、右键菜单、操作条、`Ctrl+C`、随机一张共用。
Future<void> showCopyFeedback(
    BuildContext context,
    Future<bool> Function() copy,
) async {
    final l10n = AppLocalizations.of(context);
    try {
        final copied = await copy();
        if (!copied || !context.mounted) {
            return;
        }
        showAppBanner(context, l10n.copySuccess, BannerLevel.success);
    } on UnsupportedError {
        if (!context.mounted) {
            return;
        }
        showAppBanner(context, l10n.copyUnsupported, BannerLevel.warning);
    } on FileSystemException catch (error) {
        AppLogger.warning('复制图片失败，文件不可读：$error');
        if (!context.mounted) {
            return;
        }
        showAppBanner(context, l10n.copyFileUnreadable, BannerLevel.error);
    } catch (error, stackTrace) {
        AppLogger.error('复制图片失败', error, stackTrace);
        if (!context.mounted) {
            return;
        }
        showAppBanner(context, l10n.copyFailed, BannerLevel.error);
    }
}
