import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../../app/app_info.dart';
import '../../../app/fonts/font_app_providers.dart';
import '../../../app/shell/empty_scaffold_bar.dart';
import '../../../app/l10n/generated/app_localizations.dart';
import '../../../core/db/sort.dart';
import '../../../core/fonts/font_family_info.dart';
import '../../../core/storage/meme_directory_migrator.dart';
import '../../../core/storage/storage_providers.dart';
import '../../../platform/file_picker_service.dart';
import '../../../platform/url_launcher_service.dart';
import '../../library/application/library_grid.dart';
import '../../common/widgets/font_picker_dialog.dart';
import '../../common/widgets/font_ui_helpers.dart';
import '../../common/widgets/progress_dialog_guard.dart';
import '../../online_search/application/market_registry.dart';
import '../../takeout/application/hotkey_controller.dart';
import '../../backup/presentation/backup_section.dart';
import '../application/settings_controller.dart';
import '../domain/app_settings.dart';
import 'battery_optimization_row.dart';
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
      // 视觉标题与顶部介绍移除（D-UX01）：零高度顶栏 + 页内 SafeArea 自管
      // 顶部 inset，与标签管理页 D-TP01 同款；保留不可见语义标题（FR-UX01）。
      bar: const EmptyScaffoldBar(),
      body: SafeArea(
        top: true,
        left: false,
        right: false,
        bottom: false,
        child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
        children: [
          Semantics(
            key: const ValueKey('settings_page_heading'),
            header: true,
            namesRoute: true,
            label: l10n.settingsTitle,
            child: const SizedBox.shrink(),
          ),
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
              _SettingsChoice(
                title: l10n.settingsPreviewTileSize,
                child: _PreviewTileSizeSelector(
                  value: settings.previewTileSize,
                  onChanged: controller.setPreviewTileSize,
                ),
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
              // 开机自启动：仅桌面（D-UX21 / FR-UX22），Android 不显示。
              if (_isDesktopPlatform)
                _SettingsRow(
                  title: l10n.settingsLaunchAtLogin,
                  subtitle: l10n.settingsLaunchAtLoginHint,
                  trailing: Checkbox(
                    value: settings.launchAtLogin,
                    onChanged: (value) =>
                        unawaited(_setLaunchAtLogin(context, ref, value ?? false)),
                  ),
                ),
              // 常驻通知栏：仅 Android（D-UX22 / FR-UX24），桌面不显示。
              if (_isAndroidPlatform)
                _SettingsRow(
                  title: l10n.settingsOngoingNotification,
                  subtitle: l10n.settingsOngoingNotificationHint,
                  trailing: Checkbox(
                    value: settings.ongoingNotification,
                    onChanged: (value) => unawaited(
                      _setOngoingNotification(context, ref, value ?? false),
                    ),
                  ),
                ),
              // 电池优化白名单：仅 Android（FR-UX25 后半句），桌面不显示。
              if (_isAndroidPlatform) const BatteryOptimizationRow(),
              // 隐藏程序后台界面：仅 Android（FR-UX41 / D-UX42），开启需二次确认。
              if (_isAndroidPlatform)
                _SettingsRow(
                  title: l10n.settingsHideFromRecents,
                  subtitle: l10n.settingsHideFromRecentsHint,
                  trailing: Checkbox(
                    value: settings.hideFromRecents,
                    onChanged: (value) => unawaited(
                      _setHideFromRecents(context, ref, value ?? false),
                    ),
                  ),
                ),
            ],
          ),
          // 快捷键：仅桌面（Windows / Linux）；Android 不显示入口（FR-UX35 / D-UX37）。
          if (_isDesktopPlatform)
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
              // 表情包文件目录：仅桌面（FR-UX33 / D-UX36）；Android 不显示。
              if (_isDesktopPlatform) ...[
                _SettingsRow(
                  title: l10n.settingsMemeDirectory,
                  subtitle: paths.memeDirUnavailable
                      ? l10n.settingsMemeDirectoryUnavailable
                      : paths.memes.path,
                  trailing: TextButton(
                    onPressed: () =>
                        unawaited(_changeMemeDirectory(context, ref)),
                    child: Text(l10n.settingsMemeDirectoryChange),
                  ),
                ),
                _SettingsRow(
                  title: l10n.settingsMemeDirectoryRestoreDefault,
                  onTap: () =>
                      unawaited(_restoreDefaultMemeDirectory(context, ref)),
                ),
              ],
            ],
          ),
          const BackupSection(),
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
              for (final market in ref.watch(marketRegistryProvider))
                _SettingsRow(
                  key: ValueKey('settings_online_market_${market.id}'),
                  title: l10n.onlineSearchMarketAttributionRow,
                  subtitle: l10n.onlineSearchMarketAttributionSubtitle(
                    market.displayName,
                    market.homeUrl,
                  ),
                  trailing: const GlyphIcon(Glyphs.chevronForward),
                  onTap: () => unawaited(
                    _openMarketHome(context, ref, market.homeUrl),
                  ),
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

  /// 开机自启动仅桌面平台（Windows / Linux / macOS）显示（D-UX21）。
  bool get _isDesktopPlatform {
    return switch (defaultTargetPlatform) {
      TargetPlatform.windows ||
      TargetPlatform.linux ||
      TargetPlatform.macOS => true,
      _ => false,
    };
  }

  /// 常驻通知栏仅 Android 显示（D-UX22）。
  bool get _isAndroidPlatform {
    return defaultTargetPlatform == TargetPlatform.android;
  }

  /// 开机自启动切换（FR-UX22 / FR-UX23）：写入失败时开关回退（状态未变）并提示。
  Future<void> _setLaunchAtLogin(
    BuildContext context,
    WidgetRef ref,
    bool enabled,
  ) async {
    final ok = await ref
        .read(settingsControllerProvider.notifier)
        .setLaunchAtLogin(enabled);
    if (!ok && context.mounted) {
      _showBanner(
        context,
        AppLocalizations.of(context).settingsLaunchAtLoginFailed,
        level: BannerLevel.error,
      );
    }
  }

  /// 常驻通知栏切换（FR-UX24 / FR-UX25）：权限被拒 / 启动失败时开关回退并提示。
  Future<void> _setOngoingNotification(
    BuildContext context,
    WidgetRef ref,
    bool enabled,
  ) async {
    final ok = await ref
        .read(settingsControllerProvider.notifier)
        .setOngoingNotification(enabled);
    if (!ok && context.mounted) {
      _showBanner(
        context,
        AppLocalizations.of(context).settingsOngoingNotificationFailed,
        level: BannerLevel.error,
      );
    }
  }

  /// 隐藏程序后台界面切换（FR-UX41 / D-UX42）：开启前二次确认，关闭直接生效；
  /// 平台调用失败时开关回退并提示。
  Future<void> _setHideFromRecents(
    BuildContext context,
    WidgetRef ref,
    bool enabled,
  ) async {
    final l10n = AppLocalizations.of(context);
    if (enabled) {
      final confirmed = await showFloatingDialog<bool>(
        context: context,
        child: Builder(
          builder: (dialogContext) => AlertDialog(
            title: l10n.settingsHideFromRecentsConfirmTitle,
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: Text(l10n.commonCancel),
              ),
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: Text(l10n.settingsHideFromRecentsConfirmAction),
              ),
            ],
            child: Text(l10n.settingsHideFromRecentsConfirmBody),
          ),
        ),
      );
      if (confirmed != true || !context.mounted) {
        return;
      }
    }
    final ok = await ref
        .read(settingsControllerProvider.notifier)
        .setHideFromRecents(enabled);
    if (!ok && context.mounted) {
      _showBanner(
        context,
        AppLocalizations.of(context).settingsHideFromRecentsFailed,
        level: BannerLevel.error,
      );
    }
  }

  /// 打开接入的表情包市场主页（FR-OS-03 / D-OS-07 / AC-OS-03）。
  Future<void> _openMarketHome(
    BuildContext context,
    WidgetRef ref,
    String homeUrl,
  ) async {
    final uri = Uri.tryParse(homeUrl);
    if (uri == null) {
      return;
    }
    final opened = await ref
        .read(urlLauncherServiceProvider)
        .openExternal(uri);
    if (!context.mounted || opened) {
      return;
    }
    _showBanner(
      context,
      AppLocalizations.of(context).onlineSearchOpenMarketFailed,
      level: BannerLevel.error,
    );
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

  /// 更改表情包文件目录（FR-UX33 / FR-UX34）：目录选择器 → 迁移 → 切换。
  Future<void> _changeMemeDirectory(BuildContext context, WidgetRef ref) async {
    final picked = await ref.read(filePickerServiceProvider).pickDirectory();
    if (picked == null || !context.mounted) {
      return;
    }
    final target = Directory(picked);
    final paths = ref.read(appPathsProvider);
    if (_samePath(paths.memes.path, target.path)) {
      return; // 重选原目录 = 无操作。
    }
    await _runMigration(context, ref, target: target, isDefault: false);
  }

  /// 恢复默认目录 `<数据目录>/memes/`（FR-UX33）：已默认则无操作。
  Future<void> _restoreDefaultMemeDirectory(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final paths = ref.read(appPathsProvider);
    final target = paths.defaultMemesDirectory;
    if (_samePath(paths.memes.path, target.path)) {
      return;
    }
    await _runMigration(context, ref, target: target, isDefault: true);
  }

  /// 运行迁移并处理结果：成功切换偏好并刷新，失败 / 取消保持原目录与原配置。
  /// 结果原地由进度弹框展示，关闭后不再发底层 Toast（D-PDG-03）；成功时由弹框内
  /// 回调立即切换配置并刷新。
  Future<void> _runMigration(
    BuildContext context,
    WidgetRef ref, {
    required Directory target,
    required bool isDefault,
  }) async {
    final migrator = ref.read(memeDirMigratorProvider);
    await showLockedProgressDialog<MemeDirMigrationResult>(
      context: context,
      lockKey: 'memeDirMigration',
      child: _MemeDirMigrationDialog(
        migrator: migrator,
        target: target,
        onSuccess: () {
          ref
              .read(settingsControllerProvider.notifier)
              .setMemeDir(isDefault ? null : target.path);
          ref.invalidate(libraryGridProvider);
          ref.invalidate(libraryResultCountProvider);
        },
      ),
    );
  }

  bool _samePath(String a, String b) =>
      p.normalize(p.absolute(a)) == p.normalize(p.absolute(b));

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
    super.key,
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

/// 预览图片框尺寸五档单选（FR-UX19 / D-UX18）：胶囊 chips 流式排布，
/// 窄屏自动换行，选中态高亮。
class _PreviewTileSizeSelector extends StatelessWidget {
  const _PreviewTileSizeSelector({
    required this.value,
    required this.onChanged,
  });

  final PreviewTileSize value;
  final ValueChanged<PreviewTileSize> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final size in PreviewTileSize.values)
          Chip(
            selected: size == value,
            onPressed: () => onChanged(size),
            label: _labelOf(l10n, size),
          ),
      ],
    );
  }

  String _labelOf(AppLocalizations l10n, PreviewTileSize size) {
    return switch (size) {
      PreviewTileSize.extraSmall => l10n.tileSizeExtraSmall,
      PreviewTileSize.small => l10n.tileSizeSmall,
      PreviewTileSize.medium => l10n.tileSizeMedium,
      PreviewTileSize.large => l10n.tileSizeLarge,
      PreviewTileSize.extraLarge => l10n.tileSizeExtraLarge,
    };
  }
}

/// 目录迁移进度对话框（FR-UX34 / D-UX32 / D-PDG-01）：显示已处理 / 总数与取消
/// 入口（须二次确认）；完成后原地转入结果态，不再自动关闭。
class _MemeDirMigrationDialog extends StatefulWidget {
  const _MemeDirMigrationDialog({
    required this.migrator,
    required this.target,
    required this.onSuccess,
  });

  final MemeDirMigrator migrator;
  final Directory target;

  /// 迁移成功时立即回调（由调用方切换配置与刷新）。
  final VoidCallback onSuccess;

  @override
  State<_MemeDirMigrationDialog> createState() =>
      _MemeDirMigrationDialogState();
}

class _MemeDirMigrationDialogState extends State<_MemeDirMigrationDialog> {
  int _processed = 0;
  int _total = 0;
  bool _cancelled = false;
  MemeDirMigrationResult? _result;

  @override
  void initState() {
    super.initState();
    unawaited(_run());
  }

  Future<void> _run() async {
    final result = await widget.migrator.migrate(
      widget.target,
      onProgress: (processed, total) {
        if (!mounted) {
          return;
        }
        setState(() {
          _processed = processed;
          _total = total;
        });
      },
      isCancelled: () => _cancelled,
    );
    if (!mounted) {
      return;
    }
    if (result.isSuccess) {
      widget.onSuccess();
    }
    setState(() => _result = result);
  }

  Future<void> _confirmCancel() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showFloatingDialog<bool>(
      context: context,
      child: AlertDialog(
        title: l10n.settingsMemeDirectoryMigrateCancelConfirmTitle,
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.settingsMemeDirectoryMigrateCancelConfirmContinue),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.settingsMemeDirectoryMigrateCancelConfirmAction),
          ),
        ],
        child: Text(l10n.settingsMemeDirectoryMigrateCancelConfirmBody),
      ),
    );
    if (confirmed == true && mounted) {
      setState(() => _cancelled = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final result = _result;
    if (result != null) {
      return _buildResult(context, l10n, result);
    }
    return _buildProgress(context, l10n);
  }

  Widget _buildProgress(BuildContext context, AppLocalizations l10n) {
    final progress = _total > 0 ? _processed / _total : null;
    return AlertDialog(
      title: l10n.settingsMemeDirectoryMigrating,
      actions: [
        SafeEnabledButton(
          enabled: !_cancelled,
          onPressed: () => _confirmCancel(),
          label: l10n.commonCancel,
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.settingsMemeDirectoryMigrateProgress(_processed, _total)),
          const SizedBox(height: 12),
          LinearProgressIndicator(value: progress),
          const SizedBox(height: 8),
          Text(
            l10n.progressLockedHint,
            style: AppTextStyle.footnote.of(context),
          ),
        ],
      ),
    );
  }

  Widget _buildResult(
    BuildContext context,
    AppLocalizations l10n,
    MemeDirMigrationResult result,
  ) {
    final text = switch (result.status) {
      MemeDirMigrationStatus.success => l10n.settingsMemeDirectoryMigrated,
      MemeDirMigrationStatus.cancelled =>
        l10n.settingsMemeDirectoryMigrateCancelled,
      MemeDirMigrationStatus.failed => result.message == null
          ? l10n.settingsMemeDirectoryMigrateFailed
          : '${l10n.settingsMemeDirectoryMigrateFailed}（${result.message}）',
    };
    return AlertDialog(
      title: l10n.settingsMemeDirectoryMigrating,
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(context).pop(result),
          child: Text(l10n.commonClose),
        ),
      ],
      child: Text(text),
    );
  }
}
