import 'package:material_ui/material_ui.dart';

import '../../../app/l10n/generated/app_localizations.dart';
import '../../../core/fonts/font_family_info.dart';

/// 字体预览示例：中文 + 英文 + 数字 + 标点（FR-F01）。
const fontPreviewSample = '永 Aa 你好，世界。';
const fontPreviewSampleSmall = 'The quick brown fox 0123456789.,!?';

/// 字体项的本地化显示名（通用字体族按 kind 本地化）。
String fontDisplayName(BuildContext context, FontFamilyInfo item) {
  final l10n = AppLocalizations.of(context);
  return switch (item.genericKind) {
    GenericFontFamilyKind.sansSerif => l10n.fontFamilySansSerif,
    GenericFontFamilyKind.serif => l10n.fontFamilySerif,
    GenericFontFamilyKind.monospace => l10n.fontFamilyMonospace,
    null => item.displayName,
  };
}

/// 字体来源标记（开发者 / 系统）。
String fontSourceLabel(BuildContext context, FontFamilyInfo item) {
  final l10n = AppLocalizations.of(context);
  return item.isBundled ? l10n.fontSourceBundled : l10n.fontSourceSystem;
}

/// 界面语言选项的本地化显示名。
String localeDisplayName(BuildContext context, String languageCode) {
  final l10n = AppLocalizations.of(context);
  return languageCode == 'zh' ? l10n.languageZh : l10n.languageEn;
}
