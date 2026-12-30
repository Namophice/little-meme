// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'Little Meme';

  @override
  String get appTagline => 'An open-source, free, cross-platform meme manager';

  @override
  String get navLibrary => 'Library';

  @override
  String get navTags => 'Tags';

  @override
  String get navSettings => 'Settings';

  @override
  String get libraryAll => 'All';

  @override
  String get libraryFavorites => 'Favorites';

  @override
  String get libraryUntagged => 'Untagged';

  @override
  String get libraryTagGroup => 'Tags';

  @override
  String get librarySearchHint => 'Search tags';

  @override
  String get librarySortLabel => 'Sort';

  @override
  String get sortNewest => 'Newest first';

  @override
  String get sortOldest => 'Oldest first';

  @override
  String get sortRandom => 'Random';

  @override
  String get libraryOnlyFavorites => 'Favorites only';

  @override
  String libraryCount(int count) {
    return '$count items';
  }

  @override
  String libraryFilteredCount(int count) {
    return '$count filtered';
  }

  @override
  String get libraryEmptyTitle => 'No memes yet';

  @override
  String get libraryEmptyBody =>
      'Import your first batch of memes and start building your own library.';

  @override
  String get libraryEmptyAction => 'Import memes';

  @override
  String get libraryNoResultTitle => 'No matching results';

  @override
  String get libraryNoResultBody =>
      'Try clearing filters or picking different tags.';

  @override
  String get libraryClearFilters => 'Clear filters';

  @override
  String librarySelectedTags(int count) {
    return '$count tags selected (intersection first)';
  }

  @override
  String get importTitle => 'Import memes';

  @override
  String get importFromFolder => 'Import from folder';

  @override
  String get importFromFolderHint =>
      'Includes subfolders by default; import an entire collection in one go';

  @override
  String get importFromFiles => 'Choose files';

  @override
  String get importFromFilesHint => 'PNG / JPG / WebP / GIF / APNG supported';

  @override
  String get importIncludeSubfolders => 'Include subfolders';

  @override
  String get importStart => 'Start import';

  @override
  String get importScanning => 'Scanning…';

  @override
  String get importScanFailedTitle => 'Scan failed';

  @override
  String get importNoImagesTitle => 'No supported images found';

  @override
  String get importNoImagesBody =>
      'The selected location contains no PNG / JPG / WebP / GIF / APNG images.';

  @override
  String get importReselect => 'Choose again';

  @override
  String importFileCount(int count) {
    return '$count files selected';
  }

  @override
  String importTotalSize(String size) {
    return 'Total size $size';
  }

  @override
  String importScanWarnings(int count) {
    return '$count folders could not be read and will be skipped';
  }

  @override
  String get importProgressTitle => 'Importing';

  @override
  String importProgressCount(int processed, int total) {
    return '$processed / $total';
  }

  @override
  String importProgressDetail(int succeeded, int skipped, int failed) {
    return '$succeeded imported · $skipped skipped · $failed failed';
  }

  @override
  String get importCancel => 'Cancel import';

  @override
  String get importCancelConfirmTitle => 'Cancel import?';

  @override
  String get importCancelConfirmBody =>
      'Imported files are kept; remaining files will not be imported.';

  @override
  String importToastImported(int count) {
    return 'Imported $count';
  }

  @override
  String importToastImportedSkipped(int count, int skipped) {
    return 'Imported $count, skipped $skipped duplicates';
  }

  @override
  String importToastImportedFailed(int count, int failed) {
    return 'Imported $count, $failed failed';
  }

  @override
  String importToastImportedSkippedFailed(int count, int skipped, int failed) {
    return 'Imported $count, skipped $skipped, $failed failed';
  }

  @override
  String get importToastAllSkipped => 'These memes are already in your library';

  @override
  String importToastFailed(int failed) {
    return 'Import failed: $failed couldn\'t be imported';
  }

  @override
  String get importToastCanceled => 'Import canceled (imported items are kept)';

  @override
  String get importErrorUnsupportedFormat => 'Unsupported format';

  @override
  String get importErrorCorruptedFile =>
      'File is corrupted or cannot be decoded';

  @override
  String get importErrorTooLarge => 'Image too large, skipped';

  @override
  String get importErrorPermissionDenied => 'No read permission';

  @override
  String get importErrorNotFound => 'Source file is missing or has been moved';

  @override
  String get importErrorSourceChanged => 'File changed during import';

  @override
  String get importErrorDiskFull => 'Not enough disk space';

  @override
  String get importErrorDbError => 'Failed to write to database';

  @override
  String get importErrorUnknown => 'Unknown error';

  @override
  String get tagsTitle => 'Tags';

  @override
  String get tagsMerge => 'Merge tags';

  @override
  String get tagsCreate => 'Create tag';

  @override
  String get tagsActionsTooltip => 'Tag actions';

  @override
  String get tagsEmptyTitle => 'No tags yet';

  @override
  String get tagsEmptyBody => 'Tag memes in bulk and they will show up here.';

  @override
  String tagsCount(int count) {
    return '$count items';
  }

  @override
  String get tagsRename => 'Rename';

  @override
  String get tagsDelete => 'Delete';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsAppearance => 'Appearance';

  @override
  String get settingsTheme => 'Theme';

  @override
  String get settingsThemeColor => 'Accent color';

  @override
  String get settingsPreviewTileSize => 'Preview tile size';

  @override
  String get tileSizeExtraSmall => 'Extra small';

  @override
  String get tileSizeSmall => 'Small';

  @override
  String get tileSizeMedium => 'Standard';

  @override
  String get tileSizeLarge => 'Large';

  @override
  String get tileSizeExtraLarge => 'Extra large';

  @override
  String get themeColorWarmOrange => 'Warm orange';

  @override
  String get themeColorSakura => 'Sakura pink';

  @override
  String get themeColorBerry => 'Berry red';

  @override
  String get themeColorAmber => 'Amber';

  @override
  String get themeColorMint => 'Mint';

  @override
  String get themeColorSky => 'Sky blue';

  @override
  String get themeColorIris => 'Iris';

  @override
  String get themeColorGraphite => 'Graphite';

  @override
  String get themeSystem => 'System';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get settingsGeneral => 'General';

  @override
  String get settingsDefaultSort => 'Default sort';

  @override
  String get settingsAnimationPolicy => 'Animation';

  @override
  String get animationAutoplay => 'Autoplay';

  @override
  String get animationHover => 'On hover';

  @override
  String get animationStatic => 'Static only';

  @override
  String get settingsLaunchAtLogin => 'Launch at login';

  @override
  String get settingsLaunchAtLoginHint =>
      'Start automatically at login; closing the window keeps it in the tray';

  @override
  String get settingsLaunchAtLoginFailed =>
      'Failed to set launch at login, please retry';

  @override
  String get settingsOngoingNotification => 'Keep in notification bar';

  @override
  String get settingsOngoingNotificationHint =>
      'Keep an entry in the notification bar; tap to return to the library';

  @override
  String get settingsOngoingNotificationFailed =>
      'Couldn\'t enable notifications; allow them in system settings';

  @override
  String get settingsHideFromRecents => 'Hide from recents';

  @override
  String get settingsHideFromRecentsHint =>
      'When enabled, this app won\'t appear in the system recent apps list';

  @override
  String get settingsHideFromRecentsConfirmTitle => 'Hide from recents?';

  @override
  String get settingsHideFromRecentsConfirmBody =>
      'This hides the app from the system recent apps list. Please make sure you\'ve pinned this app\'s background in the system recents first; afterwards you can re-enter via the launcher icon or the notification bar.';

  @override
  String get settingsHideFromRecentsConfirmAction => 'Locked, enable';

  @override
  String get settingsHideFromRecentsFailed => 'Failed to apply, please retry';

  @override
  String get settingsBatteryOptimization => 'Battery optimization';

  @override
  String get settingsBatteryOptimizationAdded => 'On the whitelist';

  @override
  String get settingsBatteryOptimizationNotAdded =>
      'Not on the whitelist; tap to open system settings (some devices also need auto-start / background permissions)';

  @override
  String get settingsBatteryOptimizationOpenFailed =>
      'Couldn\'t open battery optimization settings';

  @override
  String get settingsShortcut => 'Shortcut';

  @override
  String get settingsShortcutCurrent => 'Show main window';

  @override
  String get settingsShortcutHint =>
      'Default Ctrl + Shift + M; press Record to change';

  @override
  String get settingsHotkeyRecorderTitle => 'Record hotkey';

  @override
  String get settingsHotkeyRecording =>
      'Press a key combination (modifier + key):';

  @override
  String get settingsHotkeyRecorderWaiting => 'Waiting for keys…';

  @override
  String get settingsHotkeyNeedModifier => 'Combine with Ctrl / Alt / Shift';

  @override
  String get settingsHotkeyRecord => 'Record';

  @override
  String get settingsHotkeyRestoreDefault => 'Restore default';

  @override
  String get settingsHotkeyApplied => 'Hotkey updated';

  @override
  String get settingsHotkeyRestored => 'Default hotkey restored';

  @override
  String get settingsHotkeyConflict => 'Hotkey is in use, choose another';

  @override
  String get settingsData => 'Data';

  @override
  String get settingsDataDirectory => 'Data directory';

  @override
  String get settingsMemeDirectory => 'Meme directory';

  @override
  String get settingsMemeDirectoryChange => 'Change';

  @override
  String get settingsMemeDirectoryRestoreDefault => 'Restore default';

  @override
  String get settingsMemeDirectoryUnavailable =>
      'Directory unavailable; reselect or restore default';

  @override
  String get settingsMemeDirectoryMigrating => 'Migrating memes';

  @override
  String settingsMemeDirectoryMigrateProgress(int processed, int total) {
    return '$processed / $total processed';
  }

  @override
  String get settingsMemeDirectoryMigrated => 'Meme directory switched';

  @override
  String get settingsMemeDirectoryMigrateCancelled =>
      'Migration canceled; original directory kept';

  @override
  String get settingsMemeDirectoryMigrateFailed =>
      'Migration failed; original directory kept';

  @override
  String get settingsHelp => 'Help';

  @override
  String get settingsReplayOnboarding => 'Replay onboarding';

  @override
  String get settingsLanguageFonts => 'Language & font';

  @override
  String get settingsLanguage => 'Language';

  @override
  String get settingsFont => 'App font';

  @override
  String get settingsRestoreDefaultFont => 'Restore default font';

  @override
  String get settingsRestoreDefaultFontDone => 'Default font restored';

  @override
  String get languageLabel => 'Language';

  @override
  String get languageZh => '简体中文';

  @override
  String get languageEn => 'English';

  @override
  String get fontPickerTitle => 'Choose a font';

  @override
  String get fontPickerSubtitle =>
      'Pick a font for the whole app. You can change it anytime in Settings.';

  @override
  String get fontPreviewLabel => 'Preview';

  @override
  String get fontCurrentFont => 'Current font';

  @override
  String get fontSearchHint => 'Search fonts';

  @override
  String get fontSectionBundled => 'Bundled fonts';

  @override
  String get fontSectionGeneric => 'Generic fonts';

  @override
  String get fontSourceBundled => 'Bundled';

  @override
  String get fontSourceSystem => 'System';

  @override
  String get fontDefaultBadge => 'Default';

  @override
  String get fontShowAll => 'Show all fonts';

  @override
  String get fontShowAllHint =>
      'Lists fonts missing glyphs for the current language; text may show boxes';

  @override
  String get fontUseThisFont => 'Use this font';

  @override
  String get fontNoMatch => 'No matching fonts';

  @override
  String get fontLoading => 'Loading fonts…';

  @override
  String get fontFamilySansSerif => 'System default';

  @override
  String get fontFamilySerif => 'Serif';

  @override
  String get fontFamilyMonospace => 'Monospace';

  @override
  String get fontMissingGlyphBadge => 'Missing glyphs';

  @override
  String get fontFallbackNoticeMissing =>
      'Your previously selected font is unavailable; switched back to the default font.';

  @override
  String get fontFallbackNoticeLanguage =>
      'The selected font is missing glyphs for the current language; switched back to the default font.';

  @override
  String get onboardingFontTitle => 'Choose language & font';

  @override
  String get onboardingFontBody =>
      'Pick your language and app font. You can skip this and change them anytime in Settings.';

  @override
  String get settingsAbout => 'About';

  @override
  String settingsVersion(String version) {
    return 'Version $version';
  }

  @override
  String get settingsSourceCode => 'Source code';

  @override
  String get settingsCheckForUpdates => 'Check for updates';

  @override
  String get settingsCheckForUpdatesFailed =>
      'Couldn\'t open the releases page';

  @override
  String get settingsLicense => 'License';

  @override
  String get settingsLicenseValue => 'GNU General Public License v3.0';

  @override
  String get onboardingSkip => 'Skip';

  @override
  String get onboardingNext => 'Next';

  @override
  String get onboardingStart => 'Get started';

  @override
  String get onboardingTitle1 => 'Memes stay on your device';

  @override
  String get onboardingBody1 =>
      'Little Meme is local-first and works offline; imported images live in the app data directory.';

  @override
  String get onboardingTitle2 => 'Import once, dedupe automatically';

  @override
  String get onboardingBody2 =>
      'Import from folders or files; duplicates are skipped by content hash, and deleting the originals won\'t affect your library.';

  @override
  String get onboardingTitle3 => 'Find memes fast with tags';

  @override
  String get onboardingBody3 =>
      'Tag memes in bulk; multi-tag filtering favors intersections, and favorites stay pinned on top.';

  @override
  String get commonCancel => 'Cancel';

  @override
  String get commonConfirm => 'Confirm';

  @override
  String get commonClose => 'Close';

  @override
  String get commonComingSoon => 'Coming soon';

  @override
  String get commonLoadError => 'Failed to load data';

  @override
  String get commonErrorMessage =>
      'Please retry; check the log directory if this persists.';

  @override
  String get commonRetry => 'Retry';

  @override
  String get copySuccess => 'Copied';

  @override
  String get copyFailed => 'Copy failed';

  @override
  String get copyFileUnreadable => 'Copy failed: file unreadable';

  @override
  String get copyUnsupported => 'Copying isn\'t supported on this platform';

  @override
  String get copySemanticsHint => 'Click to copy to clipboard';

  @override
  String get shareSemanticsHint => 'Tap to share';

  @override
  String get gridComingSoon => 'The grid wall lands in M3';

  @override
  String get uiBack => 'Back';

  @override
  String get uiCancel => 'Cancel';

  @override
  String get uiClearSearch => 'Clear search';

  @override
  String get uiClose => 'Close';

  @override
  String get uiCopy => 'Copy';

  @override
  String get uiCut => 'Cut';

  @override
  String get uiDialog => 'Dialog';

  @override
  String get uiHidePassword => 'Hide password';

  @override
  String get uiMore => 'More';

  @override
  String get uiNoSearchResults => 'No search results';

  @override
  String get uiPaste => 'Paste';

  @override
  String get uiReset => 'Reset';

  @override
  String get uiSelect => 'Select';

  @override
  String get uiSearch => 'Search';

  @override
  String get uiSelectAll => 'Select all';

  @override
  String get uiShowLess => 'Show less';

  @override
  String get uiShowMore => 'Show more';

  @override
  String get uiShowPassword => 'Show password';

  @override
  String get uiSort => 'Sort';

  @override
  String get uiSubmit => 'Submit';

  @override
  String multiSelectCount(int count) {
    return '$count selected';
  }

  @override
  String get multiSelectTag => 'Tags';

  @override
  String get multiSelectSelectAll => 'Select all';

  @override
  String get memeActionCopy => 'Copy';

  @override
  String get memeActionFavorite => 'Favorite';

  @override
  String get memeActionUnfavorite => 'Unfavorite';

  @override
  String get memeActionTag => 'Tag';

  @override
  String get memeActionDelete => 'Delete';

  @override
  String get memeSelectedSemantics => 'Selected';

  @override
  String get memeBadgeAnimated => 'Animated';

  @override
  String get memeBadgeFavorite => 'Favorited';

  @override
  String deleteConfirmTitle(int count) {
    return 'Delete $count memes?';
  }

  @override
  String get deleteConfirmBody =>
      'The local files will also be deleted. This can\'t be undone.';

  @override
  String get deleteConfirmAction => 'Delete';

  @override
  String tagPanelTitle(int count) {
    return 'Add tags to $count memes';
  }

  @override
  String get tagPanelSearchHint => 'Search or type a new tag name';

  @override
  String tagPanelCreateItem(String name) {
    return 'Create tag \"$name\"';
  }

  @override
  String tagPanelCreateConfirm(String name) {
    return 'Create tag \"$name\"?';
  }

  @override
  String get tagPanelStateNone => 'Not included';

  @override
  String get tagPanelStatePartial => 'Partially included';

  @override
  String get tagPanelStateIncluded => 'Included';

  @override
  String get tagPanelPendingAdd => 'Pending add';

  @override
  String get tagPanelPendingRemove => 'Pending remove';

  @override
  String get tagPanelRemoveMode => 'Remove selected tags';

  @override
  String get tagPanelSuccess => 'Tags updated';

  @override
  String get tagPanelNoTags => 'No tags yet';

  @override
  String get tagsNameHint => 'Tag name';

  @override
  String get tagsNameEmpty => 'Name can\'t be empty';

  @override
  String get tagsNameTooLong => 'Name can\'t exceed 64 characters';

  @override
  String get tagsNameDuplicate => 'A tag with this name already exists';

  @override
  String tagsDeleteConfirmTitle(String name) {
    return 'Delete tag \"$name\"?';
  }

  @override
  String get tagsDeleteConfirmBody =>
      'Only the tag is removed. Memes will not be deleted.';

  @override
  String tagsRenameMergeConfirm(String target) {
    return 'This will merge into \"$target\". The source tag will be deleted.';
  }

  @override
  String get tagsMergeSourceLabel => 'Source tag';

  @override
  String get tagsMergeTargetLabel => 'Target tag';

  @override
  String tagsMergeConfirm(int count, String target) {
    return '$count memes will be merged into \"$target\". The source tag will be deleted.';
  }

  @override
  String get libraryRandomMeme => 'Random meme';

  @override
  String get trayMenuOpenMain => 'Open main window';

  @override
  String get trayMenuExit => 'Exit';

  @override
  String get memeActionShare => 'Share';

  @override
  String get shareUnsupported =>
      'System share is not supported on this platform';

  @override
  String get shareFileUnreadable => 'File is unreadable and cannot be shared';

  @override
  String get shareFailed => 'Share failed, please retry';

  @override
  String get shareNormalizedFailed =>
      'Could not compress; shared the original. Chat apps may show it as a still image';

  @override
  String get settingsBackup => 'Backup & Restore';

  @override
  String get backupNotConfigured => 'Complete WebDAV configuration first';

  @override
  String get backupConfigure => 'Configure WebDAV';

  @override
  String get backupWebdavAddress => 'WebDAV address';

  @override
  String get backupWebdavAddressHint => 'e.g. https://dav.example.com/dav/';

  @override
  String get backupUsername => 'Username';

  @override
  String get backupPassword => 'Password / token';

  @override
  String get backupBackupDir => 'Backup directory';

  @override
  String get backupBackupDirHint =>
      'Subdirectory on WebDAV, e.g. backups/little-meme';

  @override
  String get backupSave => 'Save';

  @override
  String get backupTestConnection => 'Test connection';

  @override
  String get backupTestSuccess => 'Connection successful';

  @override
  String get backupTestFailed => 'Connection failed';

  @override
  String get backupNow => 'Back up now';

  @override
  String get backupRestore => 'Restore from backup';

  @override
  String get backupLastTimeLabel => 'Last backup';

  @override
  String backupLastTime(String time) {
    return 'Last backup: $time';
  }

  @override
  String get backupNever => 'Never backed up';

  @override
  String get backupPackaging => 'Packaging…';

  @override
  String get backupUploading => 'Uploading…';

  @override
  String get backupSuccess => 'Backup completed';

  @override
  String get backupFailed => 'Backup failed';

  @override
  String get backupRestoreTitle => 'Choose a backup';

  @override
  String get backupRestoreLoading => 'Loading backups…';

  @override
  String get backupRestoreEmpty => 'No backups found';

  @override
  String get backupRestoreListFailed => 'Failed to load backups';

  @override
  String get backupDeleteTooltip => 'Delete backup';

  @override
  String get backupDeleteConfirmTitle => 'Delete remote backup?';

  @override
  String backupDeleteConfirmBody(String name) {
    return 'This will permanently delete \"$name\" from WebDAV and cannot be undone. Your local meme library will not be affected.';
  }

  @override
  String get backupDeleteConfirmAction => 'Delete';

  @override
  String get backupDeleteSuccess => 'Remote backup deleted';

  @override
  String get backupRestoreConfirmTitle => 'Restore backup';

  @override
  String get backupRestoreConfirmBody =>
      'Your local meme library will be completely replaced by the selected backup, and the current library will be backed up first. This cannot be undone.';

  @override
  String get backupRestoreConfirmAction => 'Restore & replace local';

  @override
  String get backupRestoreDownloading => 'Downloading backup…';

  @override
  String get backupRestoreValidating => 'Verifying backup…';

  @override
  String get backupRestoreBackingUp => 'Backing up current library…';

  @override
  String get backupRestoreRestoring => 'Restoring…';

  @override
  String get backupRestoreSuccess =>
      'Restored. Thumbnails will rebuild in the background';

  @override
  String get backupRestoreSuccessSkipped =>
      'Restored (auto-backup skipped). Thumbnails will rebuild in the background';

  @override
  String get backupRestoreCorruptedTitle =>
      'Cannot back up the current library';

  @override
  String get backupRestoreCorruptedBody =>
      'The current library contains corrupted images and cannot be backed up. Continuing will skip the automatic backup and completely replace the local library. This cannot be undone.';

  @override
  String get backupRestoreCorruptedAction => 'Skip backup and restore';

  @override
  String get backupRestoreFailed => 'Restore failed';

  @override
  String get backupErrInvalidConfig => 'Complete WebDAV configuration first';

  @override
  String get backupErrInvalidAddress => 'Invalid WebDAV address';

  @override
  String get backupErrAuthFailed =>
      'Authentication failed. Check username and password';

  @override
  String get backupErrNotFound => 'Target not found';

  @override
  String get backupErrConflict => 'Target conflict';

  @override
  String get backupErrRequestTooLarge => 'File too large for the server';

  @override
  String get backupErrInsufficientStorage =>
      'Insufficient storage on the server';

  @override
  String get backupErrTimeout => 'Request timed out. Check your network';

  @override
  String get backupErrNetwork => 'Network connection failed';

  @override
  String get backupErrInvalidArchive => 'Backup file is corrupted';

  @override
  String get backupErrUnsupportedFormat => 'Unsupported backup file format';

  @override
  String get backupErrSchemaTooNew => 'Backup was created by a newer version';

  @override
  String get backupErrPathTraversal => 'Backup file contains an invalid path';

  @override
  String get backupErrDuplicate => 'Backup file contains duplicate entries';

  @override
  String get backupErrHashMismatch => 'Backup file verification failed';

  @override
  String get backupErrMissingFile => 'Source image missing';

  @override
  String get backupErrSourceFileCorrupted =>
      'A local source image is corrupted and cannot be backed up';

  @override
  String get backupErrWriteFailed => 'Write failed';

  @override
  String get backupErrCancelled => 'Cancelled';

  @override
  String get backupErrUnknown => 'Operation failed, please retry';

  @override
  String get progressLockedHint =>
      'Task in progress. You can close this once it finishes.';

  @override
  String importScanCount(int count) {
    return 'Scanned $count files';
  }

  @override
  String get importScanCancelConfirmTitle => 'Cancel scan?';

  @override
  String get importScanCancelConfirmBody =>
      'Cancel the scan? Nothing has been imported yet.';

  @override
  String get importScanCanceledTitle => 'Scan canceled';

  @override
  String get importScanCanceledBody => 'No files were imported.';

  @override
  String get importResultTitle => 'Import complete';

  @override
  String get backupCancelConfirmTitle => 'Cancel backup?';

  @override
  String get backupCancelConfirmBody => 'Cancel the backup?';

  @override
  String get backupCanceled => 'Backup canceled';

  @override
  String get backupTesting => 'Testing connection…';

  @override
  String get restoreCancelConfirmTitle => 'Cancel restore?';

  @override
  String get restoreCancelConfirmBody => 'Cancel the restore?';

  @override
  String get restoreCanceled => 'Restore canceled. Your library is unchanged.';

  @override
  String get restoreCannotCancelHint =>
      'Writing to the local library, cannot cancel';

  @override
  String get settingsMemeDirectoryMigrateCancelConfirmTitle =>
      'Cancel migration?';

  @override
  String get settingsMemeDirectoryMigrateCancelConfirmBody =>
      'Cancel the migration? Copied temporary files will be cleaned up and the original directory stays unchanged.';

  @override
  String get importScanCancelConfirmContinue => 'Continue scan';

  @override
  String get importScanCancelConfirmAction => 'Cancel scan';

  @override
  String get backupCancelConfirmContinue => 'Continue backup';

  @override
  String get backupCancelConfirmAction => 'Cancel backup';

  @override
  String get restoreCancelConfirmContinue => 'Continue restore';

  @override
  String get restoreCancelConfirmAction => 'Cancel restore';

  @override
  String get settingsMemeDirectoryMigrateCancelConfirmContinue =>
      'Continue migration';

  @override
  String get settingsMemeDirectoryMigrateCancelConfirmAction =>
      'Cancel migration';
}
