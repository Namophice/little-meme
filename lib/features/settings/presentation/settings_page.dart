import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/app_info.dart';
import '../../../app/fonts/font_app_providers.dart';
import '../../../app/l10n/generated/app_localizations.dart';
import '../../../core/db/sort.dart';
import '../../../core/fonts/font_family_info.dart';
import '../../../core/storage/storage_providers.dart';
import '../../common/widgets/font_picker_dialog.dart';
import '../../common/widgets/font_ui_helpers.dart';
import '../application/settings_controller.dart';
import '../domain/app_settings.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final settings = ref.watch(settingsControllerProvider);
    final controller = ref.read(settingsControllerProvider.notifier);
    final paths = ref.watch(appPathsProvider);

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text(
          l10n.settingsTitle,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          l10n.appTagline,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 24),
        _SettingsSection(
          title: l10n.settingsAppearance,
          children: [
            _SettingsChoice(
              title: l10n.settingsTheme,
              child: SegmentedButton<AppThemeMode>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(
                    value: AppThemeMode.system,
                    label: Text(l10n.themeSystem),
                  ),
                  ButtonSegment(
                    value: AppThemeMode.light,
                    label: Text(l10n.themeLight),
                  ),
                  ButtonSegment(
                    value: AppThemeMode.dark,
                    label: Text(l10n.themeDark),
                  ),
                ],
                selected: {settings.themeMode},
                onSelectionChanged: (selection) =>
                    controller.setThemeMode(selection.first),
              ),
            ),
          ],
        ),
        _SettingsSection(
          title: l10n.settingsLanguageFonts,
          children: [
            ListTile(
              leading: const Icon(Icons.language_outlined),
              title: Text(l10n.settingsLanguage),
              trailing: Text(localeDisplayName(context, settings.locale)),
              onTap: () => _showLanguageDialog(context, ref),
            ),
            ListTile(
              leading: const Icon(Icons.text_fields_outlined),
              title: Text(l10n.settingsFont),
              subtitle: Text(_currentFontLabel(context, ref)),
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
            ListTile(
              leading: const Icon(Icons.restore_outlined),
              title: Text(l10n.settingsRestoreDefaultFont),
              onTap: () {
                controller.setFontPreference(null);
                _showSnackBar(context, l10n.settingsRestoreDefaultFontDone);
              },
            ),
          ],
        ),
        _SettingsSection(
          title: l10n.settingsGeneral,
          children: [
            _SettingsChoice(
              title: l10n.settingsDefaultSort,
              child: SegmentedButton<MemeSort>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(
                    value: MemeSort.newest,
                    label: Text(l10n.sortNewest),
                  ),
                  ButtonSegment(
                    value: MemeSort.oldest,
                    label: Text(l10n.sortOldest),
                  ),
                  ButtonSegment(
                    value: MemeSort.random,
                    label: Text(l10n.sortRandom),
                  ),
                ],
                selected: {settings.defaultSort},
                onSelectionChanged: (selection) =>
                    controller.setDefaultSort(selection.first),
              ),
            ),
            _SettingsChoice(
              title: l10n.settingsAnimationPolicy,
              child: SegmentedButton<AnimationPolicy>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(
                    value: AnimationPolicy.autoplay,
                    label: Text(l10n.animationAutoplay),
                  ),
                  ButtonSegment(
                    value: AnimationPolicy.hover,
                    label: Text(l10n.animationHover),
                  ),
                  ButtonSegment(
                    value: AnimationPolicy.staticOnly,
                    label: Text(l10n.animationStatic),
                  ),
                ],
                selected: {settings.animationPolicy},
                onSelectionChanged: (selection) =>
                    controller.setAnimationPolicy(selection.first),
              ),
            ),
          ],
        ),
        _SettingsSection(
          title: l10n.settingsShortcut,
          children: [
            ListTile(
              leading: const Icon(Icons.keyboard_outlined),
              title: Text(l10n.settingsShortcutCurrent),
              subtitle: Text(l10n.settingsShortcutHint),
              trailing: Text(
                'Ctrl + Shift + M',
                style: theme.textTheme.labelMedium,
              ),
            ),
          ],
        ),
        _SettingsSection(
          title: l10n.settingsData,
          children: [
            ListTile(
              leading: const Icon(Icons.folder_outlined),
              title: Text(l10n.settingsDataDirectory),
              subtitle: Text(
                paths.root.path,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: () => _showSnackBar(
                    context,
                    l10n.settingsOpenDirectoryComingSoon,
                  ),
                  icon: const Icon(Icons.open_in_new, size: 18),
                  label: Text(l10n.settingsOpenDirectory),
                ),
              ),
            ),
          ],
        ),
        _SettingsSection(
          title: l10n.settingsHelp,
          children: [
            ListTile(
              leading: const Icon(Icons.auto_stories_outlined),
              title: Text(l10n.settingsReplayOnboarding),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => controller.setOnboardingCompleted(false),
            ),
          ],
        ),
        _SettingsSection(
          title: l10n.settingsAbout,
          children: [
            ListTile(
              leading: const Icon(Icons.info_outline),
              title: Text(l10n.settingsVersion(AppInfo.version)),
              subtitle: Text(AppInfo.sourceUrl),
            ),
            ListTile(
              leading: const Icon(Icons.article_outlined),
              title: Text(l10n.settingsLicense),
              subtitle: Text(l10n.settingsLicenseValue),
            ),
          ],
        ),
      ],
    );
  }

  void _showSnackBar(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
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
    final selected = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.settingsLanguage),
        contentPadding: EdgeInsets.zero,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final locale in AppLocalizations.supportedLocales)
              ListTile(
                title: Text(
                  localeDisplayName(dialogContext, locale.languageCode),
                ),
                trailing: locale.languageCode == settings.locale
                    ? Icon(Icons.check, color: scheme.primary)
                    : null,
                onTap: () =>
                    Navigator.of(dialogContext).pop(locale.languageCode),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(l10n.commonCancel),
          ),
        ],
      ),
    );
    if (selected != null && selected != settings.locale) {
      controller.setLocale(selected);
    }
  }

  Future<void> _showFontPicker(BuildContext context, WidgetRef ref) async {
    final selected = await showDialog<FontFamilyInfo>(
      context: context,
      builder: (dialogContext) => const FontPickerDialog(),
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
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text(
              title,
              style: theme.textTheme.titleSmall?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Card(
            margin: EdgeInsets.zero,
            clipBehavior: Clip.antiAlias,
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

class _SettingsChoice extends StatelessWidget {
  const _SettingsChoice({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}
