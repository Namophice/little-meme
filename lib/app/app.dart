import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/fonts/font_resolver.dart';
import 'app_info.dart';
import 'app_shell.dart';
import 'fonts/font_app_providers.dart';
import 'l10n/generated/app_localizations.dart';
import 'theme/app_theme.dart';
import '../features/onboarding/presentation/onboarding_page.dart';
import '../features/settings/application/settings_controller.dart';

final _scaffoldMessengerKey = GlobalKey<ScaffoldMessengerState>();

class LittleMemeApp extends ConsumerWidget {
  const LittleMemeApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsControllerProvider);
    final activeFont = ref.watch(activeFontControllerProvider);

    // 字体自动回退提示（D-F16）：首帧后展示一次 SnackBar 并清除提示。
    if (activeFont.notice != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) {
          return;
        }
        final current = ref.read(activeFontControllerProvider);
        if (current.notice == null) {
          return;
        }
        _showFontFallbackNotice(ref, current.notice!);
      });
    }

    return MaterialApp(
      title: AppInfo.name,
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: _scaffoldMessengerKey,
      theme: AppTheme.light(
        fontFamily: activeFont.preference.family,
        fontFamilyFallback: activeFont.fallbackFamilies,
      ),
      darkTheme: AppTheme.dark(
        fontFamily: activeFont.preference.family,
        fontFamilyFallback: activeFont.fallbackFamilies,
      ),
      themeMode: settings.themeMode.materialThemeMode,
      locale: Locale(settings.locale),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      home: settings.onboardingCompleted
          ? const AppShell()
          : const OnboardingPage(),
    );
  }
}

void _showFontFallbackNotice(WidgetRef ref, String noticeKey) {
  final messenger = _scaffoldMessengerKey.currentState;
  if (messenger == null) {
    return;
  }
  final l10n = AppLocalizations.of(messenger.context);
  final message = switch (noticeKey) {
    FontResolver.noticeLanguage => l10n.fontFallbackNoticeLanguage,
    _ => l10n.fontFallbackNoticeMissing,
  };
  messenger.showSnackBar(SnackBar(content: Text(message)));
  ref.read(activeFontControllerProvider.notifier).clearNotice();
}
