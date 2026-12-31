import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../../app/l10n/generated/app_localizations.dart';
import '../../../features/common/widgets/empty_state.dart';
import '../domain/meme_market.dart';

/// 搜索首次加载视图（FR-OS-04 / AC-OS-04）。
class SearchLoadingView extends StatelessWidget {
  const SearchLoadingView({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      key: const ValueKey('online_search_loading'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const ActivityIndicator(),
          const SizedBox(height: 12),
          Text(
            AppLocalizations.of(context).onlineSearchLoading,
            style: AppTextStyle.subheadline.of(context),
          ),
        ],
      ),
    );
  }
}

/// 搜索无结果空态（FR-OS-09 / AC-OS-05）。
class SearchEmptyView extends StatelessWidget {
  const SearchEmptyView({super.key, required this.query, required this.onExit});

  final String query;
  final VoidCallback onExit;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return EmptyState(
      icon: Glyphs.search,
      title: l10n.onlineSearchEmptyTitle,
      message: l10n.onlineSearchEmptyBody(query),
      actionLabel: l10n.onlineSearchExit,
      actionIcon: Glyphs.arrowBack,
      onAction: onExit,
    );
  }
}

/// 搜索失败错误态与重试入口（FR-OS-09 / AC-OS-05）。
class SearchErrorView extends StatelessWidget {
  const SearchErrorView({
    super.key,
    required this.errorCode,
    required this.onRetry,
    required this.onExit,
  });

  final MarketErrorCode? errorCode;
  final VoidCallback onRetry;
  final VoidCallback onExit;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return EmptyState(
      icon: Glyphs.more,
      title: l10n.onlineSearchErrorTitle,
      message: marketErrorMessage(l10n, errorCode),
      actionLabel: l10n.commonRetry,
      actionIcon: Glyphs.arrowBack,
      onAction: onRetry,
      secondaryActionLabel: l10n.onlineSearchExit,
      onSecondaryAction: onExit,
    );
  }
}

/// 分页加载底部指示行（D-OS-03 / FR-OS-08，对齐本地 `_GridLoadingFooter`）。
class SearchLoadMoreLoadingFooter extends StatelessWidget {
  const SearchLoadMoreLoadingFooter({super.key});

  @override
  Widget build(BuildContext context) {
    return const Padding(
      key: ValueKey('online_search_load_more_loading'),
      padding: EdgeInsets.symmetric(vertical: 16),
      child: Center(child: ActivityIndicator()),
    );
  }
}

/// 分页加载失败底部重试行（D-OS-03 / AC-OS-11，保留已加载条目）。
class SearchLoadMoreRetryFooter extends StatelessWidget {
  const SearchLoadMoreRetryFooter({super.key, required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      key: const ValueKey('online_search_load_more_retry'),
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Center(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l10n.onlineSearchLoadMoreFailed,
              style: AppTextStyle.footnote.of(context),
            ),
            const SizedBox(width: 8),
            TextButton(onPressed: onRetry, child: Text(l10n.commonRetry)),
          ],
        ),
      ),
    );
  }
}

/// 把 [MarketErrorCode] 映射为本地化错误描述。
String marketErrorMessage(AppLocalizations l10n, MarketErrorCode? code) {
  return switch (code) {
    MarketErrorCode.network => l10n.onlineSearchErrorNetwork,
    MarketErrorCode.timeout => l10n.onlineSearchErrorTimeout,
    MarketErrorCode.parseFailed => l10n.onlineSearchErrorParseFailed,
    MarketErrorCode.notFound => l10n.onlineSearchErrorNotFound,
    MarketErrorCode.httpStatus ||
    MarketErrorCode.tooLarge ||
    MarketErrorCode.cancelled ||
    MarketErrorCode.unknown ||
    null => l10n.onlineSearchErrorUnknown,
  };
}
