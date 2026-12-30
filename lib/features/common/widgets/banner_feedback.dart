import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../../app/l10n/generated/app_localizations.dart';
import '../../../core/logging/app_logger.dart';
import '../../../features/takeout/application/share_service.dart';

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
/// 返回 true = 复制成功（快捷面板据此复制并关闭，FR-M4-03）。
///
/// 瓦片点击、悬停快捷条、右键菜单、操作条、`Ctrl+C`、随机一张共用。
Future<bool> showCopyFeedback(
    BuildContext context,
    Future<bool> Function() copy,
) async {
    final l10n = AppLocalizations.of(context);
    try {
        final copied = await copy();
        if (!copied || !context.mounted) {
            return false;
        }
        showAppBanner(context, l10n.copySuccess, BannerLevel.success);
        return true;
    } on UnsupportedError {
        if (context.mounted) {
            showAppBanner(context, l10n.copyUnsupported, BannerLevel.warning);
        }
        return false;
    } on FileSystemException catch (error) {
        AppLogger.warning('复制图片失败，文件不可读：$error');
        if (context.mounted) {
            showAppBanner(context, l10n.copyFileUnreadable, BannerLevel.error);
        }
        return false;
    } catch (error, stackTrace) {
        AppLogger.error('复制图片失败', error, stackTrace);
        if (context.mounted) {
            showAppBanner(context, l10n.copyFailed, BannerLevel.error);
        }
        return false;
    }
}

/// 分享动作的统一反馈（take-out §4.4）：成功不提示（系统分享面板即反馈）；
/// 失败按不支持 / 文件不可读 / 其他三类分色提示。返回 true = 分享已发起。
Future<bool> showShareFeedback(
    BuildContext context,
    Future<void> Function() share,
) async {
    final l10n = AppLocalizations.of(context);
    try {
        await share();
        return true;
    } on UnsupportedError {
        if (context.mounted) {
            showAppBanner(context, l10n.shareUnsupported, BannerLevel.warning);
        }
        return false;
    } on FileSystemException catch (error) {
        AppLogger.warning('分享图片失败，文件不可读：$error');
        if (context.mounted) {
            showAppBanner(context, l10n.shareFileUnreadable, BannerLevel.error);
        }
        return false;
    } catch (error, stackTrace) {
        AppLogger.error('分享图片失败', error, stackTrace);
        if (context.mounted) {
            showAppBanner(context, l10n.shareFailed, BannerLevel.error);
        }
        return false;
    }
}

/// 分享准备结果反馈（Issue #40 / #41）：规格化失败回退原图时给一条警告，
/// 说明聊天软件可能显示为静图；其余成功路径不提示（系统分享面板即反馈）。
void showShareOutcomeFeedback(BuildContext context, ShareOutcome outcome) {
    if (outcome != ShareOutcome.originalFallback || !context.mounted) {
        return;
    }
    showAppBanner(
        context,
        AppLocalizations.of(context).shareNormalizedFailed,
        BannerLevel.warning,
    );
}
