import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/fonts/font_catalog.dart';
import '../../core/fonts/font_family_info.dart';
import '../../core/fonts/font_preference.dart';
import '../../core/fonts/font_providers.dart';
import '../../core/fonts/font_resolver.dart';
import '../../core/logging/app_logger.dart';
import '../../features/settings/application/settings_controller.dart';
import '../../platform/font_service.dart';
import '../app_config.dart';

/// 合并后的字体清单：开发者字体 + 通用字体族（FR-F03）。
///
/// 依赖两个异步数据源；未就绪时返回空清单（`bundledFontsProvider` /
/// `fontConfigProvider` 的异步状态用于区分“加载中”与“就绪”）。
final fontCatalogProvider = Provider<FontCatalog>((ref) {
  final configAsync = ref.watch(fontConfigProvider);
  final bundledAsync = ref.watch(bundledFontsProvider);
  if (!configAsync.hasValue || !bundledAsync.hasValue) {
    return FontCatalog.empty;
  }
  final service = ref.watch(systemFontServiceProvider);
  return FontCatalog.build(
    bundled: bundledAsync.requireValue,
    generic: service.genericFamilies(),
    bundledDefault: configAsync.requireValue.defaultFont,
    configuredDefault: AppConfig.effectiveDefaultFont(),
  );
});

/// 全局生效的字体状态：生效字体族 + 回退链 + 可选的回退提示。
@immutable
class ActiveFontState {
  const ActiveFontState({
    required this.preference,
    required this.fallbackFamilies,
    this.notice,
  });

  final FontPreference preference;

  /// 缺字时的回退字体族（注入 ThemeData.fontFamilyFallback）。
  final List<String> fallbackFamilies;

  /// 自动回退提示（l10n key）；null 表示无提示。
  final String? notice;

  static const _unset = Object();

  ActiveFontState copyWith({Object? notice = _unset}) => ActiveFontState(
    preference: preference,
    fallbackFamilies: fallbackFamilies,
    notice: identical(notice, _unset) ? this.notice : notice as String?,
  );
}

/// 解析并维护全局生效字体（用户选择 > 配置默认 > 平台默认）。
///
/// 职责：
/// - 已选字体缺失 / 损坏，或切换语言后缺字时，自动切回默认字体并
///   同步更新持久化（D-F16 / FR-F09）；
/// - 活动字体为内置字体时懒加载注册（FR-F05）。
final activeFontControllerProvider =
    NotifierProvider<ActiveFontController, ActiveFontState>(
      ActiveFontController.new,
    );

class ActiveFontController extends Notifier<ActiveFontState> {
  @override
  ActiveFontState build() {
    final settings = ref.watch(settingsControllerProvider);
    final catalog = ref.watch(fontCatalogProvider);
    final bundledAsync = ref.watch(bundledFontsProvider);
    final configAsync = ref.watch(fontConfigProvider);
    final catalogReady = bundledAsync.hasValue && configAsync.hasValue;
    final service = ref.watch(systemFontServiceProvider);
    final platformDefault = FontPreference(
      source: FontSource.system,
      family: service.platformDefaultFamily,
    );

    final resolution = FontResolver.resolve(
      saved: settings.fontPreference,
      savedLanguage: settings.fontLanguage,
      catalog: catalog,
      configuredDefault: AppConfig.effectiveDefaultFont(),
      platformDefault: platformDefault,
      languageCode: settings.locale,
      catalogReady: catalogReady,
    );

    // 活动字体为内置且非默认字体时懒加载注册（启动时只注册默认字体）。
    final preference = resolution.preference;
    if (catalogReady &&
        preference.source == FontSource.bundled &&
        preference.family != AppConfig.defaultFont.family) {
      final item = catalog.findBy(
        source: preference.source,
        family: preference.family,
      );
      if (item != null) {
        Future.microtask(() {
          if (ref.mounted) {
            unawaited(_register(item));
          }
        });
      }
    }

    return ActiveFontState(
      preference: preference,
      fallbackFamilies: _fallbackFamilies(preference, service),
      notice: resolution.notice,
    );
  }

  List<String> _fallbackFamilies(
    FontPreference preference,
    SystemFontService service,
  ) {
    final families = <String>[];
    final defaultFamily = AppConfig.defaultFont.family;
    if (preference.family != defaultFamily) {
      families.add(defaultFamily);
    }
    families.addAll(
      preference.fallbackFamilies.where((family) => family != defaultFamily),
    );
    families.add(service.platformDefaultFamily);
    return families.where((family) => family.isNotEmpty).toList();
  }

  /// 应用字体选择：持久化并懒加载注册（设置页 / 引导确认）。
  Future<void> applyFont(FontFamilyInfo info) async {
    ref
        .read(settingsControllerProvider.notifier)
        .setFontPreference(
          FontPreference(source: info.source, family: info.family),
        );
    await preloadFont(info);
  }

  /// 懒加载注册字体（选中时加载，让预览立即生效）。
  Future<void> preloadFont(FontFamilyInfo info) async {
    if (info.source != FontSource.bundled) {
      return;
    }
    await _register(info);
  }

  Future<void> _register(FontFamilyInfo info) async {
    final assetPath = info.assetPath;
    if (assetPath == null) {
      return;
    }
    try {
      final assets = await ref.read(bundledFontsProvider.future);
      var found = false;
      for (final asset in assets) {
        if (asset.assetPath == assetPath) {
          found = true;
          break;
        }
      }
      if (found) {
        await ref
            .read(bundledFontLoaderProvider)
            .register(assetPath: assetPath, family: info.family);
      }
    } on Exception catch (error, stackTrace) {
      AppLogger.error('注册字体 ${info.family} 失败。', error, stackTrace);
    }
  }

  /// 清除回退提示，并同步更新持久化选择（D-F16），
  /// 避免下次启动重复触发同一异常。
  ///
  /// 由 UI 在展示回退提示后调用；持久化在提示消费时执行，
  /// 保证提示不会被紧随其后的状态重建吞掉。
  void clearNotice() {
    final notice = state.notice;
    if (notice == null) {
      return;
    }
    state = state.copyWith(notice: null);
    final settings = ref.read(settingsControllerProvider);
    if (settings.fontPreference != null) {
      AppLogger.warning(
        '自动切回默认字体：${settings.fontPreference} → ${state.preference}。',
      );
      ref
          .read(settingsControllerProvider.notifier)
          .setFontPreference(state.preference);
    }
  }
}
