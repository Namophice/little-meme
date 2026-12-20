import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../../app/app_info.dart';
import '../../../app/fonts/font_app_providers.dart';
import '../../../app/l10n/generated/app_localizations.dart';
import '../../../core/db/sort.dart';
import '../../../core/fonts/font_family_info.dart';
import '../../../core/storage/storage_providers.dart';
import '../../../platform/url_launcher_service.dart';
import '../../common/widgets/font_picker_dialog.dart';
import '../../common/widgets/font_ui_helpers.dart';
import '../../takeout/application/hotkey_controller.dart';
import '../application/settings_controller.dart';
import '../domain/app_settings.dart';
import 'hotkey_recorder_dialog.dart';
import 'theme_color_picker.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsControllerProvider);
    final controller = ref.read(settingsControllerProvider.notifier);
    final paths = ref.watch(appPathsProvider);

    return PrismScaffold(
      bar: ScaffoldBar(
        isCompact: ViewScope.isMobileOf(context),
        listenable: kAlwaysDismissedAnimation,
        loading: const AlwaysStoppedAnimation<bool>(false),
        builder: (context) => AppBar(title: Text(l10n.settingsTitle)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
        children: [
          Text(
            l10n.appTagline,
            style: AppTextStyle.footnote.of(context),
          ),
          const SizedBox(height: 24),
          _SettingsSection(
            title: l10n.settingsAppearance,
            children: [
              _SettingsChoice(
                title: l10n.settingsTheme,
                child: SegmentedControl<AppThemeMode>(
                  segments: [
                    (AppThemeMode.system, l10n.themeSystem),
                    (AppThemeMode.light, l10n.themeLight),
                    (AppThemeMode.dark, l10n.themeDark),
                  ],
                  value: settings.themeMode,
                  onChanged: controller.setThemeMode,
                ),
              ),
              _SettingsChoice(
                title: l10n.settingsThemeColor,
                child: const ThemeColorPicker(),
              ),
            ],
          ),
          _SettingsSection(
            title: l10n.settingsLanguageFonts,
            children: [
              _SettingsRow(
                title: l10n.settingsLanguage,
                trailing: Text(localeDisplayName(context, settings.locale)),
                onTap: () => _showLanguageDialog(context, ref),
              ),
              _SettingsRow(
                title: l10n.settingsFont,
                subtitle: _currentFontLabel(context, ref),
                trailing: Text(
                  'Aa 永',
                  style: TextStyle(
                    fontFamily: ref
                        .watch(activeFontControllerProvider)
                        .preference
                        .family,
                    fontSize: 18,
                  ),
                ),
                onTap: () => _showFontPicker(context, ref),
              ),
              _SettingsRow(
                title: l10n.settingsRestoreDefaultFont,
                onTap: () {
                  controller.setFontPreference(null);
                  _showBanner(context, l10n.settingsRestoreDefaultFontDone);
                },
              ),
            ],
          ),
          _SettingsSection(
            title: l10n.settingsGeneral,
            children: [
              _SettingsChoice(
                title: l10n.settingsDefaultSort,
                child: SegmentedControl<MemeSort>(
                  segments: [
                    (MemeSort.newest, l10n.sortNewest),
                    (MemeSort.oldest, l10n.sortOldest),
                    (MemeSort.random, l10n.sortRandom),
                  ],
                  value: settings.defaultSort,
                  onChanged: controller.setDefaultSort,
                ),
              ),
              _SettingsChoice(
                title: l10n.settingsAnimationPolicy,
                child: SegmentedControl<AnimationPolicy>(
                  segments: [
                    (AnimationPolicy.autoplay, l10n.animationAutoplay),
                    (AnimationPolicy.hover, l10n.animationHover),
                    (AnimationPolicy.staticOnly, l10n.animationStatic),
                  ],
                  value: settings.animationPolicy,
                  onChanged: controller.setAnimationPolicy,
                ),
              ),
              _SettingsRow(
                title: l10n.settingsCloseToTray,
                subtitle: l10n.settingsCloseToTrayHint,
                trailing: Switch(
                  value: settings.closeToTray,
                  onChanged: controller.setCloseToTray,
                ),
              ),
            ],
          ),
          _SettingsSection(
            title: l10n.settingsShortcut,
            children: [
              _SettingsChoice(
                title: l10n.settingsShortcutCurrent,
                child: _buildHotkeyChoice(context, ref),
              ),
            ],
          ),
          _SettingsSection(
            title: l10n.settingsData,
            children: [
              _SettingsRow(
                title: l10n.settingsDataDirectory,
                subtitle: paths.root.path,
              ),
            ],
          ),
          _SettingsSection(
            title: l10n.settingsHelp,
            children: [
              _SettingsRow(
                title: l10n.settingsReplayOnboarding,
                trailing: const GlyphIcon(Glyphs.chevronForward),
                onTap: () => controller.setOnboardingCompleted(false),
              ),
            ],
          ),
          _SettingsSection(
            title: l10n.settingsAbout,
            children: [
              _SettingsRow(
                title: l10n.settingsVersion(AppInfo.version),
                subtitle: AppInfo.sourceUrl,
              ),
              _SettingsRow(
                title: l10n.settingsCheckForUpdates,
                onTap: () => unawaited(_openReleasesPage(context, ref)),
              ),
              _SettingsRow(
                title: l10n.settingsLicense,
                subtitle: l10n.settingsLicenseValue,
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// 快捷键分区（FR-M4-02）：实时组合 + 录制 / 恢复默认 + 冲突红字提示。
  Widget _buildHotkeyChoice(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final hotkeyState = ref.watch(hotkeyControllerProvider);
    final settings = ref.watch(settingsControllerProvider);
    final active = hotkeyState.registeredCombo ?? settings.hotkeyCombo;
    final hasConflict = hotkeyState.conflictCombo != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          active.displayLabel,
          style: AppTextStyle.subheadline.of(context, emphasized: true),
        ),
        const SizedBox(height: 6),
        Text(
          l10n.settingsShortcutHint,
          style: AppTextStyle.footnote.of(context),
        ),
        if (hasConflict) ...[
          const SizedBox(height: 6),
          Text(
            l10n.settingsHotkeyConflict,
            style: TextStyle(color: scheme.error),
          ),
        ],
        const SizedBox(height: 10),
        Row(
          children: [
            TextButton(
              onPressed: () => unawaited(_recordHotkey(context, ref)),
              child: Text(l10n.settingsHotkeyRecord),
            ),
            const SizedBox(width: 8),
            TextButton(
              onPressed: () => unawaited(_restoreHotkeyDefault(context, ref)),
              child: Text(l10n.settingsHotkeyRestoreDefault),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _recordHotkey(BuildContext context, WidgetRef ref) async {
    final combo = await showHotkeyRecorderDialog(context);
    if (combo == null) {
      return;
    }
    final ok = await ref
        .read(hotkeyControllerProvider.notifier)
        .applyCombo(combo);
    if (!context.mounted) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    _showBanner(
      context,
      ok ? l10n.settingsHotkeyApplied : l10n.settingsHotkeyConflict,
      level: ok ? null : BannerLevel.error,
    );
  }

  Future<void> _restoreHotkeyDefault(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final ok = await ref
        .read(hotkeyControllerProvider.notifier)
        .restoreDefault();
    if (!context.mounted) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    _showBanner(
      context,
      ok ? l10n.settingsHotkeyRestored : l10n.settingsHotkeyConflict,
      level: ok ? null : BannerLevel.error,
    );
  }

  void _showBanner(
    BuildContext context,
    String message, {
    BannerLevel? level,
  }) {
    BannerHost.maybeOf(context)?.show(message, level: level ?? BannerLevel.info);
  }

  /// 检查新版本（T-CL04）：打开 GitHub Releases 页；打不开时轻提示，
  /// 不联网查询版本号、不做应用内更新。
  Future<void> _openReleasesPage(BuildContext context, WidgetRef ref) async {
    final opened = await ref
        .read(urlLauncherServiceProvider)
        .openExternal(Uri.parse(AppInfo.releasesUrl));
    if (!context.mounted || opened) {
      return;
    }
    _showBanner(
      context,
      AppLocalizations.of(context).settingsCheckForUpdatesFailed,
      level: BannerLevel.error,
    );
  }

  String _currentFontLabel(BuildContext context, WidgetRef ref) {
    final active = ref.watch(activeFontControllerProvider).preference;
    final catalog = ref.watch(fontCatalogProvider);
    final item = catalog.findBy(source: active.source, family: active.family);
    if (item == null) {
      return active.family;
    }
    return '${fontDisplayName(context, item)}（${fontSourceLabel(context, item)}）';
  }

  Future<void> _showLanguageDialog(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final settings = ref.read(settingsControllerProvider);
    final controller = ref.read(settingsControllerProvider.notifier);
    final selected = await showFloatingDialog<String>(
      context: context,
      child: Builder(
        builder: (dialogContext) => AlertDialog(
          title: l10n.settingsLanguage,
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(l10n.commonCancel),
            ),
          ],
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final locale in AppLocalizations.supportedLocales)
                Card(
                  onPressed: () =>
                      Navigator.of(dialogContext).pop(locale.languageCode),
                  padding: EdgeInsets.zero,
                  child: ListRow(
                    title: Text(
                      localeDisplayName(dialogContext, locale.languageCode),
                    ),
                    trailing: locale.languageCode == settings.locale
                        ? GlyphIcon(Glyphs.check, color: scheme.primary)
                        : null,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (selected != null && selected != settings.locale) {
      controller.setLocale(selected);
    }
  }

  Future<void> _showFontPicker(BuildContext context, WidgetRef ref) async {
    final selected = await showFloatingDialog<FontFamilyInfo>(
      context: context,
      child: const FontPickerDialog(),
    );
    if (selected != null) {
      await ref.read(activeFontControllerProvider.notifier).applyFont(selected);
    }
  }
}

class _SettingsSection extends StatelessWidget {
  const _SettingsSection({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text(
              title,
              style: AppTextStyle.subheadline
                  .of(context, emphasized: true)
                  .copyWith(color: Theme.of(context).colorScheme.primary),
            ),
          ),
          Card(
            inert: true,
            padding: EdgeInsets.zero,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return PressRegion(
      onTap: onTap,
      overlay: PressRegion.pressOverlay,
      child: ListRow(
        title: Text(title),
        subtitle: subtitle == null ? null : Text(subtitle!),
        trailing: trailing,
      ),
    );
  }
}

class _SettingsChoice extends StatelessWidget {
  const _SettingsChoice({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppTextStyle.subheadline.of(context)),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}
