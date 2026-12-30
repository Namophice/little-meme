import 'dart:async';

import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../../app/fonts/font_app_providers.dart';
import '../../../app/l10n/generated/app_localizations.dart';
import '../../../app/shell/navigation_destinations.dart';
import '../../../app/widgets/brand_mark.dart';
import '../../../core/fonts/font_family_info.dart';
import '../../../core/fonts/font_preference.dart';
import '../../common/widgets/font_picker_panel.dart';
import '../../common/widgets/font_ui_helpers.dart';
import '../../import/presentation/import_wizard.dart';
import '../../settings/application/settings_controller.dart';

// 引导页步骤区高度约束（V20 #46）：
// PageView 在非滚动布局中会贪婪占满全部可用最大高度而无法自适应内容，
// 故限制步骤区最小高度（保障各步骤可读）与最大高度（避免大屏过度拉伸），
// 从而让 logo 与主体内容整体在顶栏下方的剩余高度内稳定垂直居中。
const double _onboardingStepMinHeight = 280;
const double _onboardingStepMaxCap = 420;

// 除标语与步骤区外的固定高度常量之和：
// 上下内边距 48 + logo 64 + 四处间距 56 + 指示器 8 + 主按钮 48 = 224 dp。
const double _onboardingFixedChromeHeight = 224;

// 第 1 步语言与字体面板的最小可读高度；可用高度过低时回退为步骤内整体滚动，
// 避免小屏或大字号下触发 RenderFlex 溢出。
const double _languageFontPanelFallbackHeight = 240;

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

  /// 引导第 3 步「选择文件导入」：直连系统多选文件选择器
  /// （interaction-refine §2.1），不改变引导翻页流程。
  Future<void> _handleImportFiles() async {
    _finishIfDone(await pickSourceAndShowWizard(context, ref));
  }

  /// 引导第 3 步「从目录导入」（仅桌面）：直连系统目录选择器。
  Future<void> _handleImportFolder() async {
    _finishIfDone(await pickFolderAndShowWizard(context, ref));
  }

  /// 导入终态结果态点击「关闭」返回 [ImportWizardResult.done] 时结束引导进入
  /// 主界面；扫描取消 / 扫描失败关闭返回 [ImportWizardResult.closed]，留在引导页
  /// 不误结束（D-PDG-03）。
  void _finishIfDone(ImportWizardResult? result) {
    if (result == ImportWizardResult.done) {
      _finish();
    }
  }

  /// 测量当前文本样式与宽度下品牌标语的实际排版高度，避免长标语在小屏下
  /// 因硬编码估值偏小而挤压步骤区并引发溢出。
  double _measureTaglineHeight(
    BuildContext context,
    double maxWidth,
    String text,
  ) {
    if (maxWidth <= 0) {
      return 18;
    }
    final defaultStyle = DefaultTextStyle.of(context);
    final style = defaultStyle.style.merge(AppTextStyle.footnote.of(context));
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textAlign: defaultStyle.textAlign ?? TextAlign.start,
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout(maxWidth: maxWidth);
    final height = painter.height;
    painter.dispose();
    return height;
  }

  /// 引导第 3 步入口按钮：桌面双按钮 / 移动仅文件按钮。
  Widget _buildImportActions(BuildContext context, AppLocalizations l10n) {
    final isAndroid = defaultTargetPlatform == TargetPlatform.android;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton(
          onPressed: () => unawaited(_handleImportFiles()),
          child: Text(l10n.importFromFiles),
        ),
        if (!isAndroid) ...[
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => unawaited(_handleImportFolder()),
            child: Text(l10n.importFromFolder),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final activeFont = ref.watch(activeFontControllerProvider).preference;
    final steps = [
      _LanguageFontStep(
        initialPreference: activeFont,
        onFontChanged: (info) => setState(() => _fontChoice = info),
      ),
      _OnboardingStep(
        icon: Glyphs.selectAll,
        title: l10n.onboardingTitle1,
        body: l10n.onboardingBody1,
      ),
      _OnboardingStep(
        icon: Glyphs.copy,
        title: l10n.onboardingTitle2,
        body: l10n.onboardingBody2,
        actions: _buildImportActions(context, l10n),
      ),
      _OnboardingStep(
        icon: AppNavigationItem.tags.glyph,
        title: l10n.onboardingTitle3,
        body: l10n.onboardingBody3,
      ),
    ];
    final isLast = _index == steps.length - 1;

    return PrismScaffold(
      bar: ScaffoldBar(
        isCompact: ViewScope.isMobileOf(context),
        listenable: kAlwaysDismissedAnimation,
        loading: const AlwaysStoppedAnimation<bool>(false),
        builder: (context) => AppBar(
          title: Text(l10n.appName),
          actions: [
            TextButton(
              onPressed: _index == 0 ? _skipFirstStep : _finish,
              child: Text(l10n.onboardingSkip),
            ),
          ],
        ),
      ),
      // 消费 PrismScaffold 浮动顶栏内边距，避免 logo 与顶部 title / 跳过按钮同行（FR-V20-04）。
      body: AppBarClearance(
        child: SafeArea(
          top: false,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final availableHeight = constraints.maxHeight;
              final contentMaxWidth = constraints.maxWidth > 560
                  ? 560.0
                  : constraints.maxWidth;
              final taglineMaxWidth = (contentMaxWidth - 48).clamp(
                0.0,
                double.infinity,
              );
              final taglineHeight = _measureTaglineHeight(
                context,
                taglineMaxWidth,
                l10n.appTagline,
              );
              final chromeHeight = _onboardingFixedChromeHeight + taglineHeight;
              final fitCentered =
                  availableHeight >= chromeHeight + _onboardingStepMinHeight;

              final brandHeader = Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const BrandMark(size: 64),
                  const SizedBox(height: 8),
                  Text(
                    l10n.appTagline,
                    style: AppTextStyle.footnote.of(context),
                  ),
                  const SizedBox(height: 16),
                ],
              );

              final indicators = Row(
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
                            ? scheme.primary
                            : scheme.outlineVariant,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                ],
              );

              final primaryButton = SizedBox(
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
              );

              if (fitCentered) {
                final stepMaxHeight = (availableHeight - chromeHeight).clamp(
                  _onboardingStepMinHeight,
                  _onboardingStepMaxCap,
                );
                return SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: availableHeight),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 560),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 24,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              brandHeader,
                              ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxHeight: stepMaxHeight,
                                ),
                                child: SizedBox(
                                  height: stepMaxHeight,
                                  child: PageView(
                                    controller: _pageController,
                                    onPageChanged: (index) =>
                                        setState(() => _index = index),
                                    children: steps,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              indicators,
                              const SizedBox(height: 24),
                              primaryButton,
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }

              // 极小屏高度不足以整组容纳时：logo 与标语固定在顶栏下方不随滚动上移，
              // 仅对步骤区与主按钮提供纵向滚动，确保 logo 始终位于 header 下方且按钮可达。
              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(
                          left: 24,
                          right: 24,
                          top: 24,
                        ),
                        child: brandHeader,
                      ),
                      Expanded(
                        child: SingleChildScrollView(
                          child: Padding(
                            padding: const EdgeInsets.only(
                              left: 24,
                              right: 24,
                              bottom: 24,
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  height: _onboardingStepMinHeight,
                                  child: PageView(
                                    controller: _pageController,
                                    onPageChanged: (index) =>
                                        setState(() => _index = index),
                                    children: steps,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                indicators,
                                const SizedBox(height: 24),
                                primaryButton,
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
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
    final scheme = Theme.of(context).colorScheme;
    final settings = ref.watch(settingsControllerProvider);
    final controller = ref.read(settingsControllerProvider.notifier);

    return LayoutBuilder(
      builder: (context, constraints) {
        final useBoundedPanel =
            constraints.maxHeight >= _languageFontPanelFallbackHeight + 80;
        final fontPicker = FontPickerPanel(
          initialPreference: initialPreference,
          onSelectionChanged: onFontChanged,
          itemSpacing: 8,
        );
        final content = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.onboardingFontTitle,
              style: AppTextStyle.pageTitle.of(context),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.onboardingFontBody,
              style: AppTextStyle.subheadline.of(context).copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              l10n.languageLabel,
              style: AppTextStyle.headline.of(context),
            ),
            const SizedBox(height: 8),
            // 语言选项来自 AppLocalizations.supportedLocales（FR-F02）。
            SegmentedControl<String>(
              segments: [
                for (final locale in AppLocalizations.supportedLocales)
                  (
                    locale.languageCode,
                    localeDisplayName(context, locale.languageCode),
                  ),
              ],
              value: settings.locale,
              onChanged: controller.setLocale,
            ),
            const SizedBox(height: 12),
            if (useBoundedPanel)
              Expanded(child: fontPicker)
            else
              SizedBox(
                height: _languageFontPanelFallbackHeight,
                child: fontPicker,
              ),
          ],
        );
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: useBoundedPanel
              ? content
              : SingleChildScrollView(child: content),
        );
      },
    );
  }
}

class _OnboardingStep extends StatelessWidget {
  const _OnboardingStep({
    required this.icon,
    required this.title,
    required this.body,
    this.actions,
  });

  final Glyph icon;
  final String title;
  final String body;
  final Widget? actions;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final verticalPadding = (constraints.maxHeight - 48).clamp(
            0.0,
            double.infinity,
          );
          return SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: verticalPadding),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Surface(
                    color: scheme.primaryContainer,
                    shape: AppShape.all(36),
                    child: SizedBox(
                      width: 112,
                      height: 112,
                      child: Center(
                        child: GlyphIcon(
                          icon,
                          size: 52,
                          color: scheme.onPrimaryContainer,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: AppTextStyle.pageTitle.of(context),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    body,
                    textAlign: TextAlign.center,
                    style: AppTextStyle.body.of(context).copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.6,
                    ),
                  ),
                  if (actions != null) ...[
                    const SizedBox(height: 24),
                    actions!,
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
