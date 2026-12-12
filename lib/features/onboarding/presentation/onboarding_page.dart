import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/fonts/font_app_providers.dart';
import '../../../app/l10n/generated/app_localizations.dart';
import '../../../app/widgets/brand_mark.dart';
import '../../../core/fonts/font_family_info.dart';
import '../../../core/fonts/font_preference.dart';
import '../../common/widgets/font_picker_panel.dart';
import '../../common/widgets/font_ui_helpers.dart';
import '../../settings/application/settings_controller.dart';

/// 首次启动引导：第 1 步为“语言与字体”（FR-F01 / D-F03），
/// 后续为原有功能介绍步骤。
///
/// - 第 1 步“下一步”保存语言与字体并继续功能介绍；
/// - 第 1 步“跳过”使用系统语言与配置默认字体，继续功能介绍（§6.1）；
///   功能介绍页的“跳过”直接完成引导进入主界面；
/// - “重新查看引导”时第 1 步预填当前值，且不重置已有选择（D-F14）。
class OnboardingPage extends ConsumerStatefulWidget {
  const OnboardingPage({super.key});

  @override
  ConsumerState<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends ConsumerState<OnboardingPage> {
  final PageController _pageController = PageController();
  int _index = 0;
  FontFamilyInfo? _fontChoice;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _finish() {
    final controller = ref.read(settingsControllerProvider.notifier);
    controller.setTypographyCompleted(true);
    controller.setOnboardingCompleted(true);
  }

  /// 第 1 步确认：保存语言与字体选择，进入功能介绍。
  void _confirmFirstStep() {
    final controller = ref.read(settingsControllerProvider.notifier);
    final choice = _fontChoice;
    if (choice != null) {
      controller.setFontPreference(
        FontPreference(source: choice.source, family: choice.family),
      );
      unawaited(
        ref.read(activeFontControllerProvider.notifier).preloadFont(choice),
      );
    }
    controller.setTypographyCompleted(true);
    _nextPage();
  }

  /// 第 1 步跳过：使用系统语言与配置默认字体，继续功能介绍（§6.1）。
  void _skipFirstStep() {
    ref.read(settingsControllerProvider.notifier).setTypographyCompleted(true);
    _nextPage();
  }

  void _nextPage() {
    _pageController.nextPage(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final activeFont = ref.watch(activeFontControllerProvider).preference;
    final steps = [
      _LanguageFontStep(
        initialPreference: activeFont,
        onFontChanged: (info) => setState(() => _fontChoice = info),
      ),
      _OnboardingStep(
        icon: Icons.devices_outlined,
        title: l10n.onboardingTitle1,
        body: l10n.onboardingBody1,
      ),
      _OnboardingStep(
        icon: Icons.auto_awesome_motion_outlined,
        title: l10n.onboardingTitle2,
        body: l10n.onboardingBody2,
      ),
      _OnboardingStep(
        icon: Icons.sell_outlined,
        title: l10n.onboardingTitle3,
        body: l10n.onboardingBody3,
      ),
    ];
    final isLast = _index == steps.length - 1;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: _index == 0 ? _skipFirstStep : _finish,
                      child: Text(l10n.onboardingSkip),
                    ),
                  ),
                  const BrandMark(size: 64),
                  const SizedBox(height: 8),
                  Text(
                    l10n.appName,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    l10n.appTagline,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: PageView(
                      controller: _pageController,
                      onPageChanged: (index) => setState(() => _index = index),
                      children: steps,
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < steps.length; i++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 150),
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          width: i == _index ? 20 : 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: i == _index
                                ? theme.colorScheme.primary
                                : theme.colorScheme.outlineVariant,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () {
                        if (_index == 0) {
                          _confirmFirstStep();
                          return;
                        }
                        if (isLast) {
                          _finish();
                          return;
                        }
                        _nextPage();
                      },
                      child: Text(
                        isLast ? l10n.onboardingStart : l10n.onboardingNext,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 第 1 步：语言与字体（同页分两段，FR-F01 / D-F03）。
class _LanguageFontStep extends ConsumerWidget {
  const _LanguageFontStep({
    required this.onFontChanged,
    required this.initialPreference,
  });

  final ValueChanged<FontFamilyInfo> onFontChanged;
  final FontPreference? initialPreference;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final settings = ref.watch(settingsControllerProvider);
    final controller = ref.read(settingsControllerProvider.notifier);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.onboardingFontTitle,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.onboardingFontBody,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            l10n.languageLabel,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          // 语言选项来自 AppLocalizations.supportedLocales（FR-F02）。
          SegmentedButton<String>(
            showSelectedIcon: false,
            segments: [
              for (final locale in AppLocalizations.supportedLocales)
                ButtonSegment(
                  value: locale.languageCode,
                  label: Text(localeDisplayName(context, locale.languageCode)),
                ),
            ],
            selected: {settings.locale},
            onSelectionChanged: (selection) =>
                controller.setLocale(selection.first),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: FontPickerPanel(
              initialPreference: initialPreference,
              onSelectionChanged: onFontChanged,
            ),
          ),
        ],
      ),
    );
  }
}

class _OnboardingStep extends StatelessWidget {
  const _OnboardingStep({
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 112,
            height: 112,
            decoration: BoxDecoration(
              color: scheme.primaryContainer,
              borderRadius: BorderRadius.circular(36),
            ),
            child: Icon(icon, size: 52, color: scheme.onPrimaryContainer),
          ),
          const SizedBox(height: 28),
          Text(
            title,
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            body,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }
}
