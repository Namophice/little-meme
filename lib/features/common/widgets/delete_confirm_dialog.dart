import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../../app/l10n/generated/app_localizations.dart';

/// 删除二次确认（§2.5）：标题「删除 N 张表情？」，正文「将同时删除本地文件，
/// 不可恢复。」；确认按钮危险色。返回是否确认。
Future<bool> showDeleteConfirmDialog(
    BuildContext context, {
    required int count,
}) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showFloatingDialog<bool>(
        context: context,
        child: AlertDialog(
            title: l10n.deleteConfirmTitle(count),
            destructive: true,
            actions: [
                TextButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    child: Text(l10n.commonCancel),
                ),
                TextButton(
                    onPressed: () => Navigator.of(context).pop(true),
                    child: Text(l10n.deleteConfirmAction),
                ),
            ],
            child: Text(l10n.deleteConfirmBody),
        ),
    );
    return confirmed ?? false;
}
