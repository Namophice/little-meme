import 'package:flutter/foundation.dart';

import '../logging/app_logger.dart';
import 'font_catalog.dart';
import 'font_preference.dart';

/// 字体解析结果：生效字体 + 可选的回退提示（l10n key）。
@immutable
class FontResolution {
  const FontResolution({required this.preference, this.notice});

  final FontPreference preference;

  /// 回退原因（l10n key）；null 表示没有发生回退。
  final String? notice;
}

/// 字体取值链：用户已保存选择 > 配置默认字体 > 平台默认字体（FR-F06）。
///
/// 回退规则（D-F16 / FR-F09）：
/// - 已选字体缺失 / 损坏（不在清单中）→ 切回默认字体并提示；
/// - 切换语言后已选字体缺字 → 切回默认字体并提示；
/// - 用户在当前语言下主动选择缺字字体（“显示全部”）→ 尊重选择，不回退；
/// - 默认字体也不可用 → 静默回退到平台默认字体（记录日志）。
abstract final class FontResolver {
  static const noticeMissing = 'fontFallbackNoticeMissing';
  static const noticeLanguage = 'fontFallbackNoticeLanguage';

  static FontResolution resolve({
    required FontPreference? saved,
    required String? savedLanguage,
    required FontCatalog catalog,
    required FontPreference configuredDefault,
    required FontPreference platformDefault,
    required String languageCode,
    required bool catalogReady,
  }) {
    if (saved != null) {
      final item = catalog.findBy(source: saved.source, family: saved.family);
      if (item != null) {
        final languageChanged =
            savedLanguage != null && savedLanguage != languageCode;
        if (languageChanged && !item.supportsLanguage(languageCode)) {
          AppLogger.warning(
            '已选字体 ${saved.family} 缺少 $languageCode 字形，回退到默认字体。',
          );
          return FontResolution(
            preference: _defaultOr(configuredDefault, catalog, platformDefault),
            notice: noticeLanguage,
          );
        }
        return FontResolution(preference: saved);
      }
      if (!catalogReady) {
        // 目录尚未就绪：先按默认字体渲染，不落盘、不提示。
        return FontResolution(
          preference: _defaultOr(configuredDefault, catalog, platformDefault),
        );
      }
      AppLogger.warning('已选字体 ${saved.family} 不可用（已卸载或损坏），回退到默认字体。');
      return FontResolution(
        preference: _defaultOr(configuredDefault, catalog, platformDefault),
        notice: noticeMissing,
      );
    }
    // 未选择过字体：使用配置默认字体；缺失时静默回退平台默认。
    return FontResolution(
      preference: _defaultOr(configuredDefault, catalog, platformDefault),
    );
  }

  static FontPreference _defaultOr(
    FontPreference configuredDefault,
    FontCatalog catalog,
    FontPreference platformDefault,
  ) {
    if (configuredDefault.source == FontSource.system) {
      // 系统字体配置直接采用，不依赖清单。
      return configuredDefault;
    }
    final item = catalog.findBy(
      source: configuredDefault.source,
      family: configuredDefault.family,
    );
    if (item != null) {
      return configuredDefault;
    }
    AppLogger.warning('配置默认字体 ${configuredDefault.family} 不在清单中，回退到平台默认字体。');
    return platformDefault;
  }
}
