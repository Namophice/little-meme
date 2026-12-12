import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:prism_ui/prism_ui.dart';

import '../core/fonts/font_resolver.dart';
import '../features/onboarding/presentation/onboarding_page.dart';
import '../features/settings/application/settings_controller.dart';
import 'app_info.dart';
import 'app_shell.dart';
import 'fonts/font_app_providers.dart';
import 'l10n/generated/app_localizations.dart';
import 'l10n/ui_localizations.dart';
import 'theme/app_theme.dart';
import 'theme/theme_preset.dart';

class LittleMemeApp extends ConsumerWidget {
  const LittleMemeApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsControllerProvider);
    final activeFont = ref.watch(activeFontControllerProvider);

    final preset = ThemePreset.byId(settings.themeColorId);

    return PrismApp(
      title: AppInfo.name,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(
        preset: preset,
        fontFamily: activeFont.preference.family,
        fontFamilyFallback: activeFont.fallbackFamilies,
      ),
      darkTheme: AppTheme.dark(
        preset: preset,
        fontFamily: activeFont.preference.family,
        fontFamilyFallback: activeFont.fallbackFamilies,
      ),
      themeMode: settings.themeMode.prismThemeMode,
      locale: Locale(settings.locale),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: [
        AppLocalizations.delegate,
        AppUiLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      liquidGlass: LiquidGlassQuality.standard,
      stackedBanners: true,
      builder: (context, child) {
        // BannerHost 位于 PrismApp 的 builder 之上，首帧后再读取并清除提示。
        if (activeFont.notice != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!context.mounted) {
              return;
            }
            final current = ref.read(activeFontControllerProvider);
            if (current.notice == null) {
              return;
            }
            _showFontFallbackNotice(context, ref, current.notice!);
          });
        }
        final size = MediaQuery.sizeOf(context);
        return ViewScope(
          size: size,
          isMobile: size.width < 840,
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: settings.onboardingCompleted
          ? const AppShell()
          : const OnboardingPage(),
    );
  }
}

void _showFontFallbackNotice(
  BuildContext context,
  WidgetRef ref,
  String noticeKey,
) {
  final bannerHost = BannerHost.maybeOf(context);
  if (bannerHost == null) {
    return;
  }
  final l10n = AppLocalizations.of(context);
  final message = switch (noticeKey) {
    FontResolver.noticeLanguage => l10n.fontFallbackNoticeLanguage,
    _ => l10n.fontFallbackNoticeMissing,
  };
  bannerHost.show(message, level: BannerLevel.warning);
  ref.read(activeFontControllerProvider.notifier).clearNotice();
}
