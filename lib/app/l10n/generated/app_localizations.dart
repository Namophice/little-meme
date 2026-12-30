import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('zh'),
  ];

  /// No description provided for @appName.
  ///
  /// In zh, this message translates to:
  /// **'Little Meme'**
  String get appName;

  /// No description provided for @appTagline.
  ///
  /// In zh, this message translates to:
  /// **'开源、免费、跨平台的表情包管理器'**
  String get appTagline;

  /// No description provided for @navLibrary.
  ///
  /// In zh, this message translates to:
  /// **'表情库'**
  String get navLibrary;

  /// No description provided for @navTags.
  ///
  /// In zh, this message translates to:
  /// **'标签管理'**
  String get navTags;

  /// No description provided for @navSettings.
  ///
  /// In zh, this message translates to:
  /// **'设置'**
  String get navSettings;

  /// No description provided for @libraryAll.
  ///
  /// In zh, this message translates to:
  /// **'全部'**
  String get libraryAll;

  /// No description provided for @libraryFavorites.
  ///
  /// In zh, this message translates to:
  /// **'收藏'**
  String get libraryFavorites;

  /// No description provided for @libraryUntagged.
  ///
  /// In zh, this message translates to:
  /// **'未打标签'**
  String get libraryUntagged;

  /// No description provided for @libraryTagGroup.
  ///
  /// In zh, this message translates to:
  /// **'标签'**
  String get libraryTagGroup;

  /// No description provided for @librarySearchHint.
  ///
  /// In zh, this message translates to:
  /// **'搜索标签'**
  String get librarySearchHint;

  /// No description provided for @librarySortLabel.
  ///
  /// In zh, this message translates to:
  /// **'排序'**
  String get librarySortLabel;

  /// No description provided for @sortNewest.
  ///
  /// In zh, this message translates to:
  /// **'最新导入'**
  String get sortNewest;

  /// No description provided for @sortOldest.
  ///
  /// In zh, this message translates to:
  /// **'最早导入'**
  String get sortOldest;

  /// No description provided for @sortRandom.
  ///
  /// In zh, this message translates to:
  /// **'随机'**
  String get sortRandom;

  /// No description provided for @libraryOnlyFavorites.
  ///
  /// In zh, this message translates to:
  /// **'仅收藏'**
  String get libraryOnlyFavorites;

  /// No description provided for @libraryCount.
  ///
  /// In zh, this message translates to:
  /// **'共 {count} 张'**
  String libraryCount(int count);

  /// No description provided for @libraryFilteredCount.
  ///
  /// In zh, this message translates to:
  /// **'筛选出 {count} 张'**
  String libraryFilteredCount(int count);

  /// No description provided for @libraryEmptyTitle.
  ///
  /// In zh, this message translates to:
  /// **'还没有表情'**
  String get libraryEmptyTitle;

  /// No description provided for @libraryEmptyBody.
  ///
  /// In zh, this message translates to:
  /// **'导入第一批表情，开始建立你自己的表情库。'**
  String get libraryEmptyBody;

  /// No description provided for @libraryEmptyAction.
  ///
  /// In zh, this message translates to:
  /// **'导入表情'**
  String get libraryEmptyAction;

  /// No description provided for @libraryNoResultTitle.
  ///
  /// In zh, this message translates to:
  /// **'没有符合条件的结果'**
  String get libraryNoResultTitle;

  /// No description provided for @libraryNoResultBody.
  ///
  /// In zh, this message translates to:
  /// **'试试清除筛选或换一组标签。'**
  String get libraryNoResultBody;

  /// No description provided for @libraryClearFilters.
  ///
  /// In zh, this message translates to:
  /// **'清除筛选'**
  String get libraryClearFilters;

  /// No description provided for @librarySelectedTags.
  ///
  /// In zh, this message translates to:
  /// **'已选 {count} 个标签（交集优先展示）'**
  String librarySelectedTags(int count);

  /// No description provided for @importTitle.
  ///
  /// In zh, this message translates to:
  /// **'导入表情'**
  String get importTitle;

  /// No description provided for @importFromFolder.
  ///
  /// In zh, this message translates to:
  /// **'从目录导入'**
  String get importFromFolder;

  /// No description provided for @importFromFolderHint.
  ///
  /// In zh, this message translates to:
  /// **'默认包含子目录，可批量导入整个收藏夹'**
  String get importFromFolderHint;

  /// No description provided for @importFromFiles.
  ///
  /// In zh, this message translates to:
  /// **'选择文件导入'**
  String get importFromFiles;

  /// No description provided for @importFromFilesHint.
  ///
  /// In zh, this message translates to:
  /// **'支持 PNG / JPG / WebP / GIF / APNG'**
  String get importFromFilesHint;

  /// No description provided for @importIncludeSubfolders.
  ///
  /// In zh, this message translates to:
  /// **'包含子目录'**
  String get importIncludeSubfolders;

  /// No description provided for @importStart.
  ///
  /// In zh, this message translates to:
  /// **'开始导入'**
  String get importStart;

  /// No description provided for @importScanning.
  ///
  /// In zh, this message translates to:
  /// **'正在扫描…'**
  String get importScanning;

  /// No description provided for @importScanFailedTitle.
  ///
  /// In zh, this message translates to:
  /// **'扫描失败'**
  String get importScanFailedTitle;

  /// No description provided for @importNoImagesTitle.
  ///
  /// In zh, this message translates to:
  /// **'未找到支持的图片'**
  String get importNoImagesTitle;

  /// No description provided for @importNoImagesBody.
  ///
  /// In zh, this message translates to:
  /// **'所选位置没有 PNG / JPG / WebP / GIF / APNG 图片。'**
  String get importNoImagesBody;

  /// No description provided for @importReselect.
  ///
  /// In zh, this message translates to:
  /// **'重新选择'**
  String get importReselect;

  /// No description provided for @importFileCount.
  ///
  /// In zh, this message translates to:
  /// **'已选 {count} 个文件'**
  String importFileCount(int count);

  /// No description provided for @importTotalSize.
  ///
  /// In zh, this message translates to:
  /// **'总大小 {size}'**
  String importTotalSize(String size);

  /// No description provided for @importScanWarnings.
  ///
  /// In zh, this message translates to:
  /// **'有 {count} 个目录无法读取，将跳过'**
  String importScanWarnings(int count);

  /// No description provided for @importProgressTitle.
  ///
  /// In zh, this message translates to:
  /// **'正在导入'**
  String get importProgressTitle;

  /// No description provided for @importProgressCount.
  ///
  /// In zh, this message translates to:
  /// **'{processed} / {total}'**
  String importProgressCount(int processed, int total);

  /// No description provided for @importProgressDetail.
  ///
  /// In zh, this message translates to:
  /// **'成功 {succeeded} · 跳过 {skipped} · 失败 {failed}'**
  String importProgressDetail(int succeeded, int skipped, int failed);

  /// No description provided for @importCancel.
  ///
  /// In zh, this message translates to:
  /// **'取消导入'**
  String get importCancel;

  /// No description provided for @importCancelConfirmTitle.
  ///
  /// In zh, this message translates to:
  /// **'取消导入？'**
  String get importCancelConfirmTitle;

  /// No description provided for @importCancelConfirmBody.
  ///
  /// In zh, this message translates to:
  /// **'已导入的文件会保留，剩余文件将不再导入。'**
  String get importCancelConfirmBody;

  /// No description provided for @importToastImported.
  ///
  /// In zh, this message translates to:
  /// **'已导入 {count} 张'**
  String importToastImported(int count);

  /// No description provided for @importToastImportedSkipped.
  ///
  /// In zh, this message translates to:
  /// **'已导入 {count} 张，跳过 {skipped} 张重复'**
  String importToastImportedSkipped(int count, int skipped);

  /// No description provided for @importToastImportedFailed.
  ///
  /// In zh, this message translates to:
  /// **'已导入 {count} 张，{failed} 张未能导入'**
  String importToastImportedFailed(int count, int failed);

  /// No description provided for @importToastImportedSkippedFailed.
  ///
  /// In zh, this message translates to:
  /// **'已导入 {count} 张，跳过 {skipped} 张，{failed} 张失败'**
  String importToastImportedSkippedFailed(int count, int skipped, int failed);

  /// No description provided for @importToastAllSkipped.
  ///
  /// In zh, this message translates to:
  /// **'这些表情已经在库里'**
  String get importToastAllSkipped;

  /// No description provided for @importToastFailed.
  ///
  /// In zh, this message translates to:
  /// **'导入失败：{failed} 张未能导入'**
  String importToastFailed(int failed);

  /// No description provided for @importToastCanceled.
  ///
  /// In zh, this message translates to:
  /// **'已取消导入（已导入部分保留）'**
  String get importToastCanceled;

  /// No description provided for @importErrorUnsupportedFormat.
  ///
  /// In zh, this message translates to:
  /// **'不支持的格式'**
  String get importErrorUnsupportedFormat;

  /// No description provided for @importErrorCorruptedFile.
  ///
  /// In zh, this message translates to:
  /// **'文件损坏或无法解码'**
  String get importErrorCorruptedFile;

  /// No description provided for @importErrorTooLarge.
  ///
  /// In zh, this message translates to:
  /// **'图片过大，已跳过'**
  String get importErrorTooLarge;

  /// No description provided for @importErrorPermissionDenied.
  ///
  /// In zh, this message translates to:
  /// **'没有读取权限'**
  String get importErrorPermissionDenied;

  /// No description provided for @importErrorNotFound.
  ///
  /// In zh, this message translates to:
  /// **'源文件不存在或已被移动'**
  String get importErrorNotFound;

  /// No description provided for @importErrorSourceChanged.
  ///
  /// In zh, this message translates to:
  /// **'文件在导入过程中发生变化'**
  String get importErrorSourceChanged;

  /// No description provided for @importErrorDiskFull.
  ///
  /// In zh, this message translates to:
  /// **'磁盘空间不足'**
  String get importErrorDiskFull;

  /// No description provided for @importErrorDbError.
  ///
  /// In zh, this message translates to:
  /// **'写入数据库失败'**
  String get importErrorDbError;

  /// No description provided for @importErrorUnknown.
  ///
  /// In zh, this message translates to:
  /// **'未知错误'**
  String get importErrorUnknown;

  /// No description provided for @tagsTitle.
  ///
  /// In zh, this message translates to:
  /// **'标签管理'**
  String get tagsTitle;

  /// No description provided for @tagsMerge.
  ///
  /// In zh, this message translates to:
  /// **'合并标签'**
  String get tagsMerge;

  /// No description provided for @tagsCreate.
  ///
  /// In zh, this message translates to:
  /// **'新建标签'**
  String get tagsCreate;

  /// No description provided for @tagsActionsTooltip.
  ///
  /// In zh, this message translates to:
  /// **'标签操作'**
  String get tagsActionsTooltip;

  /// No description provided for @tagsEmptyTitle.
  ///
  /// In zh, this message translates to:
  /// **'还没有标签'**
  String get tagsEmptyTitle;

  /// No description provided for @tagsEmptyBody.
  ///
  /// In zh, this message translates to:
  /// **'选中表情后批量打标签，标签会显示在这里。'**
  String get tagsEmptyBody;

  /// No description provided for @tagsCount.
  ///
  /// In zh, this message translates to:
  /// **'{count} 张'**
  String tagsCount(int count);

  /// No description provided for @tagsRename.
  ///
  /// In zh, this message translates to:
  /// **'重命名'**
  String get tagsRename;

  /// No description provided for @tagsDelete.
  ///
  /// In zh, this message translates to:
  /// **'删除'**
  String get tagsDelete;

  /// No description provided for @settingsTitle.
  ///
  /// In zh, this message translates to:
  /// **'设置'**
  String get settingsTitle;

  /// No description provided for @settingsAppearance.
  ///
  /// In zh, this message translates to:
  /// **'外观'**
  String get settingsAppearance;

  /// No description provided for @settingsTheme.
  ///
  /// In zh, this message translates to:
  /// **'主题'**
  String get settingsTheme;

  /// No description provided for @settingsThemeColor.
  ///
  /// In zh, this message translates to:
  /// **'主题色'**
  String get settingsThemeColor;

  /// No description provided for @settingsPreviewTileSize.
  ///
  /// In zh, this message translates to:
  /// **'预览图片框尺寸'**
  String get settingsPreviewTileSize;

  /// No description provided for @tileSizeExtraSmall.
  ///
  /// In zh, this message translates to:
  /// **'特小'**
  String get tileSizeExtraSmall;

  /// No description provided for @tileSizeSmall.
  ///
  /// In zh, this message translates to:
  /// **'小'**
  String get tileSizeSmall;

  /// No description provided for @tileSizeMedium.
  ///
  /// In zh, this message translates to:
  /// **'标准'**
  String get tileSizeMedium;

  /// No description provided for @tileSizeLarge.
  ///
  /// In zh, this message translates to:
  /// **'大'**
  String get tileSizeLarge;

  /// No description provided for @tileSizeExtraLarge.
  ///
  /// In zh, this message translates to:
  /// **'特大'**
  String get tileSizeExtraLarge;

  /// No description provided for @themeColorWarmOrange.
  ///
  /// In zh, this message translates to:
  /// **'暖橙'**
  String get themeColorWarmOrange;

  /// No description provided for @themeColorSakura.
  ///
  /// In zh, this message translates to:
  /// **'樱粉'**
  String get themeColorSakura;

  /// No description provided for @themeColorBerry.
  ///
  /// In zh, this message translates to:
  /// **'莓红'**
  String get themeColorBerry;

  /// No description provided for @themeColorAmber.
  ///
  /// In zh, this message translates to:
  /// **'琥珀'**
  String get themeColorAmber;

  /// No description provided for @themeColorMint.
  ///
  /// In zh, this message translates to:
  /// **'薄荷'**
  String get themeColorMint;

  /// No description provided for @themeColorSky.
  ///
  /// In zh, this message translates to:
  /// **'天青'**
  String get themeColorSky;

  /// No description provided for @themeColorIris.
  ///
  /// In zh, this message translates to:
  /// **'鸢尾'**
  String get themeColorIris;

  /// No description provided for @themeColorGraphite.
  ///
  /// In zh, this message translates to:
  /// **'石墨'**
  String get themeColorGraphite;

  /// No description provided for @themeSystem.
  ///
  /// In zh, this message translates to:
  /// **'跟随系统'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In zh, this message translates to:
  /// **'浅色'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In zh, this message translates to:
  /// **'深色'**
  String get themeDark;

  /// No description provided for @settingsGeneral.
  ///
  /// In zh, this message translates to:
  /// **'常规'**
  String get settingsGeneral;

  /// No description provided for @settingsDefaultSort.
  ///
  /// In zh, this message translates to:
  /// **'默认排序'**
  String get settingsDefaultSort;

  /// No description provided for @settingsAnimationPolicy.
  ///
  /// In zh, this message translates to:
  /// **'动图播放'**
  String get settingsAnimationPolicy;

  /// No description provided for @animationAutoplay.
  ///
  /// In zh, this message translates to:
  /// **'可见即播'**
  String get animationAutoplay;

  /// No description provided for @animationHover.
  ///
  /// In zh, this message translates to:
  /// **'悬停播放'**
  String get animationHover;

  /// No description provided for @animationStatic.
  ///
  /// In zh, this message translates to:
  /// **'仅静态'**
  String get animationStatic;

  /// No description provided for @settingsLaunchAtLogin.
  ///
  /// In zh, this message translates to:
  /// **'开机自启动'**
  String get settingsLaunchAtLogin;

  /// No description provided for @settingsLaunchAtLoginHint.
  ///
  /// In zh, this message translates to:
  /// **'开机后自动启动，关闭窗口后驻留托盘'**
  String get settingsLaunchAtLoginHint;

  /// No description provided for @settingsLaunchAtLoginFailed.
  ///
  /// In zh, this message translates to:
  /// **'开机自启动设置失败，请重试'**
  String get settingsLaunchAtLoginFailed;

  /// No description provided for @settingsOngoingNotification.
  ///
  /// In zh, this message translates to:
  /// **'常驻通知栏'**
  String get settingsOngoingNotification;

  /// No description provided for @settingsOngoingNotificationHint.
  ///
  /// In zh, this message translates to:
  /// **'在通知栏保留入口，点按回到表情库'**
  String get settingsOngoingNotificationHint;

  /// No description provided for @settingsOngoingNotificationFailed.
  ///
  /// In zh, this message translates to:
  /// **'无法开启通知，请在系统设置中允许通知'**
  String get settingsOngoingNotificationFailed;

  /// No description provided for @settingsHideFromRecents.
  ///
  /// In zh, this message translates to:
  /// **'隐藏程序后台界面'**
  String get settingsHideFromRecents;

  /// No description provided for @settingsHideFromRecentsHint.
  ///
  /// In zh, this message translates to:
  /// **'开启后本应用不再出现在系统最近任务列表'**
  String get settingsHideFromRecentsHint;

  /// No description provided for @settingsHideFromRecentsConfirmTitle.
  ///
  /// In zh, this message translates to:
  /// **'隐藏程序后台界面？'**
  String get settingsHideFromRecentsConfirmTitle;

  /// No description provided for @settingsHideFromRecentsConfirmBody.
  ///
  /// In zh, this message translates to:
  /// **'开启后将隐藏本应用在系统最近任务中的界面。请先确认已在系统最近任务中锁定本应用后台；隐藏后可通过桌面图标或通知栏重新进入。'**
  String get settingsHideFromRecentsConfirmBody;

  /// No description provided for @settingsHideFromRecentsConfirmAction.
  ///
  /// In zh, this message translates to:
  /// **'已锁定，开启'**
  String get settingsHideFromRecentsConfirmAction;

  /// No description provided for @settingsHideFromRecentsFailed.
  ///
  /// In zh, this message translates to:
  /// **'设置失败，请重试'**
  String get settingsHideFromRecentsFailed;

  /// No description provided for @settingsBatteryOptimization.
  ///
  /// In zh, this message translates to:
  /// **'电池优化白名单'**
  String get settingsBatteryOptimization;

  /// No description provided for @settingsBatteryOptimizationAdded.
  ///
  /// In zh, this message translates to:
  /// **'已加入白名单'**
  String get settingsBatteryOptimizationAdded;

  /// No description provided for @settingsBatteryOptimizationNotAdded.
  ///
  /// In zh, this message translates to:
  /// **'未加入白名单，点按前往系统设置（部分机型还需放行自启动 / 后台管理）'**
  String get settingsBatteryOptimizationNotAdded;

  /// No description provided for @settingsBatteryOptimizationOpenFailed.
  ///
  /// In zh, this message translates to:
  /// **'无法打开电池优化设置页'**
  String get settingsBatteryOptimizationOpenFailed;

  /// No description provided for @settingsShortcut.
  ///
  /// In zh, this message translates to:
  /// **'快捷键'**
  String get settingsShortcut;

  /// No description provided for @settingsShortcutCurrent.
  ///
  /// In zh, this message translates to:
  /// **'唤起主窗口'**
  String get settingsShortcutCurrent;

  /// No description provided for @settingsShortcutHint.
  ///
  /// In zh, this message translates to:
  /// **'默认 Ctrl + Shift + M，可录制修改'**
  String get settingsShortcutHint;

  /// No description provided for @settingsHotkeyRecorderTitle.
  ///
  /// In zh, this message translates to:
  /// **'录制快捷键'**
  String get settingsHotkeyRecorderTitle;

  /// No description provided for @settingsHotkeyRecording.
  ///
  /// In zh, this message translates to:
  /// **'请按下快捷键组合（修饰键 + 主键）：'**
  String get settingsHotkeyRecording;

  /// No description provided for @settingsHotkeyRecorderWaiting.
  ///
  /// In zh, this message translates to:
  /// **'等待按键…'**
  String get settingsHotkeyRecorderWaiting;

  /// No description provided for @settingsHotkeyNeedModifier.
  ///
  /// In zh, this message translates to:
  /// **'请搭配 Ctrl / Alt / Shift 修饰键'**
  String get settingsHotkeyNeedModifier;

  /// No description provided for @settingsHotkeyRecord.
  ///
  /// In zh, this message translates to:
  /// **'录制'**
  String get settingsHotkeyRecord;

  /// No description provided for @settingsHotkeyRestoreDefault.
  ///
  /// In zh, this message translates to:
  /// **'恢复默认'**
  String get settingsHotkeyRestoreDefault;

  /// No description provided for @settingsHotkeyApplied.
  ///
  /// In zh, this message translates to:
  /// **'快捷键已更新'**
  String get settingsHotkeyApplied;

  /// No description provided for @settingsHotkeyRestored.
  ///
  /// In zh, this message translates to:
  /// **'已恢复默认快捷键'**
  String get settingsHotkeyRestored;

  /// No description provided for @settingsHotkeyConflict.
  ///
  /// In zh, this message translates to:
  /// **'快捷键被占用，请更换'**
  String get settingsHotkeyConflict;

  /// No description provided for @settingsData.
  ///
  /// In zh, this message translates to:
  /// **'数据'**
  String get settingsData;

  /// No description provided for @settingsDataDirectory.
  ///
  /// In zh, this message translates to:
  /// **'数据目录'**
  String get settingsDataDirectory;

  /// No description provided for @settingsMemeDirectory.
  ///
  /// In zh, this message translates to:
  /// **'表情包文件目录'**
  String get settingsMemeDirectory;

  /// No description provided for @settingsMemeDirectoryChange.
  ///
  /// In zh, this message translates to:
  /// **'更改目录'**
  String get settingsMemeDirectoryChange;

  /// No description provided for @settingsMemeDirectoryRestoreDefault.
  ///
  /// In zh, this message translates to:
  /// **'恢复默认目录'**
  String get settingsMemeDirectoryRestoreDefault;

  /// No description provided for @settingsMemeDirectoryUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'目录不可用，请重新选择或恢复默认'**
  String get settingsMemeDirectoryUnavailable;

  /// No description provided for @settingsMemeDirectoryMigrating.
  ///
  /// In zh, this message translates to:
  /// **'正在迁移表情包'**
  String get settingsMemeDirectoryMigrating;

  /// No description provided for @settingsMemeDirectoryMigrateProgress.
  ///
  /// In zh, this message translates to:
  /// **'已处理 {processed} / {total}'**
  String settingsMemeDirectoryMigrateProgress(int processed, int total);

  /// No description provided for @settingsMemeDirectoryMigrated.
  ///
  /// In zh, this message translates to:
  /// **'表情包目录已切换'**
  String get settingsMemeDirectoryMigrated;

  /// No description provided for @settingsMemeDirectoryMigrateCancelled.
  ///
  /// In zh, this message translates to:
  /// **'已取消迁移，原目录不变'**
  String get settingsMemeDirectoryMigrateCancelled;

  /// No description provided for @settingsMemeDirectoryMigrateFailed.
  ///
  /// In zh, this message translates to:
  /// **'迁移失败，原目录不变'**
  String get settingsMemeDirectoryMigrateFailed;

  /// No description provided for @settingsHelp.
  ///
  /// In zh, this message translates to:
  /// **'帮助'**
  String get settingsHelp;

  /// No description provided for @settingsReplayOnboarding.
  ///
  /// In zh, this message translates to:
  /// **'重新查看引导'**
  String get settingsReplayOnboarding;

  /// No description provided for @settingsLanguageFonts.
  ///
  /// In zh, this message translates to:
  /// **'语言与字体'**
  String get settingsLanguageFonts;

  /// No description provided for @settingsLanguage.
  ///
  /// In zh, this message translates to:
  /// **'界面语言'**
  String get settingsLanguage;

  /// No description provided for @settingsFont.
  ///
  /// In zh, this message translates to:
  /// **'应用字体'**
  String get settingsFont;

  /// No description provided for @settingsRestoreDefaultFont.
  ///
  /// In zh, this message translates to:
  /// **'恢复默认字体'**
  String get settingsRestoreDefaultFont;

  /// No description provided for @settingsRestoreDefaultFontDone.
  ///
  /// In zh, this message translates to:
  /// **'已恢复默认字体'**
  String get settingsRestoreDefaultFontDone;

  /// No description provided for @languageLabel.
  ///
  /// In zh, this message translates to:
  /// **'界面语言'**
  String get languageLabel;

  /// No description provided for @languageZh.
  ///
  /// In zh, this message translates to:
  /// **'简体中文'**
  String get languageZh;

  /// No description provided for @languageEn.
  ///
  /// In zh, this message translates to:
  /// **'English'**
  String get languageEn;

  /// No description provided for @fontPickerTitle.
  ///
  /// In zh, this message translates to:
  /// **'选择字体'**
  String get fontPickerTitle;

  /// No description provided for @fontPickerSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'选择一种用于整个应用的字体，可随时在设置中修改。'**
  String get fontPickerSubtitle;

  /// No description provided for @fontPreviewLabel.
  ///
  /// In zh, this message translates to:
  /// **'预览'**
  String get fontPreviewLabel;

  /// No description provided for @fontCurrentFont.
  ///
  /// In zh, this message translates to:
  /// **'当前字体'**
  String get fontCurrentFont;

  /// No description provided for @fontSearchHint.
  ///
  /// In zh, this message translates to:
  /// **'搜索字体名称'**
  String get fontSearchHint;

  /// No description provided for @fontSectionBundled.
  ///
  /// In zh, this message translates to:
  /// **'开发者字体'**
  String get fontSectionBundled;

  /// No description provided for @fontSectionGeneric.
  ///
  /// In zh, this message translates to:
  /// **'通用字体'**
  String get fontSectionGeneric;

  /// No description provided for @fontSourceBundled.
  ///
  /// In zh, this message translates to:
  /// **'开发者'**
  String get fontSourceBundled;

  /// No description provided for @fontSourceSystem.
  ///
  /// In zh, this message translates to:
  /// **'系统'**
  String get fontSourceSystem;

  /// No description provided for @fontDefaultBadge.
  ///
  /// In zh, this message translates to:
  /// **'默认'**
  String get fontDefaultBadge;

  /// No description provided for @fontShowAll.
  ///
  /// In zh, this message translates to:
  /// **'显示全部字体'**
  String get fontShowAll;

  /// No description provided for @fontShowAllHint.
  ///
  /// In zh, this message translates to:
  /// **'列出缺少当前语言字形的字体，可能出现方框'**
  String get fontShowAllHint;

  /// No description provided for @fontUseThisFont.
  ///
  /// In zh, this message translates to:
  /// **'使用此字体'**
  String get fontUseThisFont;

  /// No description provided for @fontNoMatch.
  ///
  /// In zh, this message translates to:
  /// **'没有匹配的字体'**
  String get fontNoMatch;

  /// No description provided for @fontLoading.
  ///
  /// In zh, this message translates to:
  /// **'正在加载字体…'**
  String get fontLoading;

  /// No description provided for @fontFamilySansSerif.
  ///
  /// In zh, this message translates to:
  /// **'系统默认'**
  String get fontFamilySansSerif;

  /// No description provided for @fontFamilySerif.
  ///
  /// In zh, this message translates to:
  /// **'衬线'**
  String get fontFamilySerif;

  /// No description provided for @fontFamilyMonospace.
  ///
  /// In zh, this message translates to:
  /// **'等宽'**
  String get fontFamilyMonospace;

  /// No description provided for @fontMissingGlyphBadge.
  ///
  /// In zh, this message translates to:
  /// **'缺字'**
  String get fontMissingGlyphBadge;

  /// No description provided for @fontFallbackNoticeMissing.
  ///
  /// In zh, this message translates to:
  /// **'之前选择的字体不可用，已自动切回默认字体。'**
  String get fontFallbackNoticeMissing;

  /// No description provided for @fontFallbackNoticeLanguage.
  ///
  /// In zh, this message translates to:
  /// **'所选字体缺少当前语言字形，已自动切回默认字体。'**
  String get fontFallbackNoticeLanguage;

  /// No description provided for @onboardingFontTitle.
  ///
  /// In zh, this message translates to:
  /// **'选择语言与字体'**
  String get onboardingFontTitle;

  /// No description provided for @onboardingFontBody.
  ///
  /// In zh, this message translates to:
  /// **'选择界面语言和应用字体，可以先跳过，稍后在设置中随时修改。'**
  String get onboardingFontBody;

  /// No description provided for @settingsAbout.
  ///
  /// In zh, this message translates to:
  /// **'关于'**
  String get settingsAbout;

  /// No description provided for @settingsVersion.
  ///
  /// In zh, this message translates to:
  /// **'版本 {version}'**
  String settingsVersion(String version);

  /// No description provided for @settingsSourceCode.
  ///
  /// In zh, this message translates to:
  /// **'源代码'**
  String get settingsSourceCode;

  /// No description provided for @settingsCheckForUpdates.
  ///
  /// In zh, this message translates to:
  /// **'检查新版本'**
  String get settingsCheckForUpdates;

  /// No description provided for @settingsCheckForUpdatesFailed.
  ///
  /// In zh, this message translates to:
  /// **'无法打开 Releases 页面'**
  String get settingsCheckForUpdatesFailed;

  /// No description provided for @settingsLicense.
  ///
  /// In zh, this message translates to:
  /// **'开源许可证'**
  String get settingsLicense;

  /// No description provided for @settingsLicenseValue.
  ///
  /// In zh, this message translates to:
  /// **'GNU General Public License v3.0'**
  String get settingsLicenseValue;

  /// No description provided for @onboardingSkip.
  ///
  /// In zh, this message translates to:
  /// **'跳过'**
  String get onboardingSkip;

  /// No description provided for @onboardingNext.
  ///
  /// In zh, this message translates to:
  /// **'下一步'**
  String get onboardingNext;

  /// No description provided for @onboardingStart.
  ///
  /// In zh, this message translates to:
  /// **'开始使用'**
  String get onboardingStart;

  /// No description provided for @onboardingTitle1.
  ///
  /// In zh, this message translates to:
  /// **'表情存在你自己的设备里'**
  String get onboardingTitle1;

  /// No description provided for @onboardingBody1.
  ///
  /// In zh, this message translates to:
  /// **'Little Meme 本地优先，不联网也能用；导入的图片统一保存在应用数据目录。'**
  String get onboardingBody1;

  /// No description provided for @onboardingTitle2.
  ///
  /// In zh, this message translates to:
  /// **'一次导入，自动去重'**
  String get onboardingTitle2;

  /// No description provided for @onboardingBody2.
  ///
  /// In zh, this message translates to:
  /// **'从目录或文件导入，按内容哈希跳过重复图片，原文件删除不影响库内表情。'**
  String get onboardingBody2;

  /// No description provided for @onboardingTitle3.
  ///
  /// In zh, this message translates to:
  /// **'用标签快速找图'**
  String get onboardingTitle3;

  /// No description provided for @onboardingBody3.
  ///
  /// In zh, this message translates to:
  /// **'选中表情批量打标签；多选标签时交集优先展示，常用表情可以收藏置顶。'**
  String get onboardingBody3;

  /// No description provided for @commonCancel.
  ///
  /// In zh, this message translates to:
  /// **'取消'**
  String get commonCancel;

  /// No description provided for @commonConfirm.
  ///
  /// In zh, this message translates to:
  /// **'确定'**
  String get commonConfirm;

  /// No description provided for @commonClose.
  ///
  /// In zh, this message translates to:
  /// **'关闭'**
  String get commonClose;

  /// No description provided for @commonComingSoon.
  ///
  /// In zh, this message translates to:
  /// **'功能开发中'**
  String get commonComingSoon;

  /// No description provided for @commonLoadError.
  ///
  /// In zh, this message translates to:
  /// **'数据加载失败'**
  String get commonLoadError;

  /// No description provided for @commonErrorMessage.
  ///
  /// In zh, this message translates to:
  /// **'请重试；若持续失败，请查看日志目录。'**
  String get commonErrorMessage;

  /// No description provided for @commonRetry.
  ///
  /// In zh, this message translates to:
  /// **'重试'**
  String get commonRetry;

  /// No description provided for @copySuccess.
  ///
  /// In zh, this message translates to:
  /// **'已复制'**
  String get copySuccess;

  /// No description provided for @copyFailed.
  ///
  /// In zh, this message translates to:
  /// **'复制失败'**
  String get copyFailed;

  /// No description provided for @copyFileUnreadable.
  ///
  /// In zh, this message translates to:
  /// **'复制失败：文件不可读'**
  String get copyFileUnreadable;

  /// No description provided for @copyUnsupported.
  ///
  /// In zh, this message translates to:
  /// **'此平台暂不支持复制'**
  String get copyUnsupported;

  /// No description provided for @copySemanticsHint.
  ///
  /// In zh, this message translates to:
  /// **'点击复制到剪贴板'**
  String get copySemanticsHint;

  /// No description provided for @shareSemanticsHint.
  ///
  /// In zh, this message translates to:
  /// **'点按分享'**
  String get shareSemanticsHint;

  /// No description provided for @gridComingSoon.
  ///
  /// In zh, this message translates to:
  /// **'网格墙将在 M3 里程碑接入'**
  String get gridComingSoon;

  /// No description provided for @uiBack.
  ///
  /// In zh, this message translates to:
  /// **'返回'**
  String get uiBack;

  /// No description provided for @uiCancel.
  ///
  /// In zh, this message translates to:
  /// **'取消'**
  String get uiCancel;

  /// No description provided for @uiClearSearch.
  ///
  /// In zh, this message translates to:
  /// **'清除搜索'**
  String get uiClearSearch;

  /// No description provided for @uiClose.
  ///
  /// In zh, this message translates to:
  /// **'关闭'**
  String get uiClose;

  /// No description provided for @uiCopy.
  ///
  /// In zh, this message translates to:
  /// **'复制'**
  String get uiCopy;

  /// No description provided for @uiCut.
  ///
  /// In zh, this message translates to:
  /// **'剪切'**
  String get uiCut;

  /// No description provided for @uiDialog.
  ///
  /// In zh, this message translates to:
  /// **'对话框'**
  String get uiDialog;

  /// No description provided for @uiHidePassword.
  ///
  /// In zh, this message translates to:
  /// **'隐藏密码'**
  String get uiHidePassword;

  /// No description provided for @uiMore.
  ///
  /// In zh, this message translates to:
  /// **'更多'**
  String get uiMore;

  /// No description provided for @uiNoSearchResults.
  ///
  /// In zh, this message translates to:
  /// **'无搜索结果'**
  String get uiNoSearchResults;

  /// No description provided for @uiPaste.
  ///
  /// In zh, this message translates to:
  /// **'粘贴'**
  String get uiPaste;

  /// No description provided for @uiReset.
  ///
  /// In zh, this message translates to:
  /// **'重置'**
  String get uiReset;

  /// No description provided for @uiSelect.
  ///
  /// In zh, this message translates to:
  /// **'选择'**
  String get uiSelect;

  /// No description provided for @uiSearch.
  ///
  /// In zh, this message translates to:
  /// **'搜索'**
  String get uiSearch;

  /// No description provided for @uiSelectAll.
  ///
  /// In zh, this message translates to:
  /// **'全选'**
  String get uiSelectAll;

  /// No description provided for @uiShowLess.
  ///
  /// In zh, this message translates to:
  /// **'收起'**
  String get uiShowLess;

  /// No description provided for @uiShowMore.
  ///
  /// In zh, this message translates to:
  /// **'展开'**
  String get uiShowMore;

  /// No description provided for @uiShowPassword.
  ///
  /// In zh, this message translates to:
  /// **'显示密码'**
  String get uiShowPassword;

  /// No description provided for @uiSort.
  ///
  /// In zh, this message translates to:
  /// **'排序'**
  String get uiSort;

  /// No description provided for @uiSubmit.
  ///
  /// In zh, this message translates to:
  /// **'提交'**
  String get uiSubmit;

  /// No description provided for @multiSelectCount.
  ///
  /// In zh, this message translates to:
  /// **'已选 {count} 张'**
  String multiSelectCount(int count);

  /// No description provided for @multiSelectTag.
  ///
  /// In zh, this message translates to:
  /// **'标签'**
  String get multiSelectTag;

  /// No description provided for @multiSelectSelectAll.
  ///
  /// In zh, this message translates to:
  /// **'全选'**
  String get multiSelectSelectAll;

  /// No description provided for @memeActionCopy.
  ///
  /// In zh, this message translates to:
  /// **'复制'**
  String get memeActionCopy;

  /// No description provided for @memeActionFavorite.
  ///
  /// In zh, this message translates to:
  /// **'收藏'**
  String get memeActionFavorite;

  /// No description provided for @memeActionUnfavorite.
  ///
  /// In zh, this message translates to:
  /// **'取消收藏'**
  String get memeActionUnfavorite;

  /// No description provided for @memeActionTag.
  ///
  /// In zh, this message translates to:
  /// **'设标签'**
  String get memeActionTag;

  /// No description provided for @memeActionDelete.
  ///
  /// In zh, this message translates to:
  /// **'删除'**
  String get memeActionDelete;

  /// No description provided for @memeSelectedSemantics.
  ///
  /// In zh, this message translates to:
  /// **'已选中'**
  String get memeSelectedSemantics;

  /// No description provided for @memeBadgeAnimated.
  ///
  /// In zh, this message translates to:
  /// **'动图'**
  String get memeBadgeAnimated;

  /// No description provided for @memeBadgeFavorite.
  ///
  /// In zh, this message translates to:
  /// **'已收藏'**
  String get memeBadgeFavorite;

  /// No description provided for @deleteConfirmTitle.
  ///
  /// In zh, this message translates to:
  /// **'删除 {count} 张表情？'**
  String deleteConfirmTitle(int count);

  /// No description provided for @deleteConfirmBody.
  ///
  /// In zh, this message translates to:
  /// **'将同时删除本地文件，不可恢复。'**
  String get deleteConfirmBody;

  /// No description provided for @deleteConfirmAction.
  ///
  /// In zh, this message translates to:
  /// **'删除'**
  String get deleteConfirmAction;

  /// No description provided for @tagPanelTitle.
  ///
  /// In zh, this message translates to:
  /// **'为 {count} 张表情添加标签'**
  String tagPanelTitle(int count);

  /// No description provided for @tagPanelSearchHint.
  ///
  /// In zh, this message translates to:
  /// **'搜索或输入新标签名'**
  String get tagPanelSearchHint;

  /// No description provided for @tagPanelCreateItem.
  ///
  /// In zh, this message translates to:
  /// **'创建标签「{name}」'**
  String tagPanelCreateItem(String name);

  /// No description provided for @tagPanelCreateConfirm.
  ///
  /// In zh, this message translates to:
  /// **'创建标签「{name}」？'**
  String tagPanelCreateConfirm(String name);

  /// No description provided for @tagPanelStateNone.
  ///
  /// In zh, this message translates to:
  /// **'未包含'**
  String get tagPanelStateNone;

  /// No description provided for @tagPanelStatePartial.
  ///
  /// In zh, this message translates to:
  /// **'部分已含'**
  String get tagPanelStatePartial;

  /// No description provided for @tagPanelStateIncluded.
  ///
  /// In zh, this message translates to:
  /// **'已含'**
  String get tagPanelStateIncluded;

  /// No description provided for @tagPanelPendingAdd.
  ///
  /// In zh, this message translates to:
  /// **'待追加'**
  String get tagPanelPendingAdd;

  /// No description provided for @tagPanelPendingRemove.
  ///
  /// In zh, this message translates to:
  /// **'待移除'**
  String get tagPanelPendingRemove;

  /// No description provided for @tagPanelRemoveMode.
  ///
  /// In zh, this message translates to:
  /// **'移除选中标签'**
  String get tagPanelRemoveMode;

  /// No description provided for @tagPanelSuccess.
  ///
  /// In zh, this message translates to:
  /// **'已更新标签'**
  String get tagPanelSuccess;

  /// No description provided for @tagPanelNoTags.
  ///
  /// In zh, this message translates to:
  /// **'还没有标签'**
  String get tagPanelNoTags;

  /// No description provided for @tagsNameHint.
  ///
  /// In zh, this message translates to:
  /// **'标签名称'**
  String get tagsNameHint;

  /// No description provided for @tagsNameEmpty.
  ///
  /// In zh, this message translates to:
  /// **'名称不能为空'**
  String get tagsNameEmpty;

  /// No description provided for @tagsNameTooLong.
  ///
  /// In zh, this message translates to:
  /// **'名称不能超过 64 个字符'**
  String get tagsNameTooLong;

  /// No description provided for @tagsNameDuplicate.
  ///
  /// In zh, this message translates to:
  /// **'已存在同名标签'**
  String get tagsNameDuplicate;

  /// No description provided for @tagsDeleteConfirmTitle.
  ///
  /// In zh, this message translates to:
  /// **'删除标签「{name}」？'**
  String tagsDeleteConfirmTitle(String name);

  /// No description provided for @tagsDeleteConfirmBody.
  ///
  /// In zh, this message translates to:
  /// **'仅移除标签，表情不会被删除。'**
  String get tagsDeleteConfirmBody;

  /// No description provided for @tagsRenameMergeConfirm.
  ///
  /// In zh, this message translates to:
  /// **'将合并到「{target}」，源标签会被删除'**
  String tagsRenameMergeConfirm(String target);

  /// No description provided for @tagsMergeSourceLabel.
  ///
  /// In zh, this message translates to:
  /// **'源标签'**
  String get tagsMergeSourceLabel;

  /// No description provided for @tagsMergeTargetLabel.
  ///
  /// In zh, this message translates to:
  /// **'目标标签'**
  String get tagsMergeTargetLabel;

  /// No description provided for @tagsMergeConfirm.
  ///
  /// In zh, this message translates to:
  /// **'将把 {count} 张表情合并到「{target}」，源标签会被删除'**
  String tagsMergeConfirm(int count, String target);

  /// No description provided for @libraryRandomMeme.
  ///
  /// In zh, this message translates to:
  /// **'随机一张'**
  String get libraryRandomMeme;

  /// No description provided for @trayMenuOpenMain.
  ///
  /// In zh, this message translates to:
  /// **'打开主窗口'**
  String get trayMenuOpenMain;

  /// No description provided for @trayMenuExit.
  ///
  /// In zh, this message translates to:
  /// **'退出'**
  String get trayMenuExit;

  /// No description provided for @memeActionShare.
  ///
  /// In zh, this message translates to:
  /// **'分享'**
  String get memeActionShare;

  /// No description provided for @shareUnsupported.
  ///
  /// In zh, this message translates to:
  /// **'当前平台不支持系统分享'**
  String get shareUnsupported;

  /// No description provided for @shareFileUnreadable.
  ///
  /// In zh, this message translates to:
  /// **'文件不可读，无法分享'**
  String get shareFileUnreadable;

  /// No description provided for @shareFailed.
  ///
  /// In zh, this message translates to:
  /// **'分享失败，请重试'**
  String get shareFailed;

  /// No description provided for @shareNormalizedFailed.
  ///
  /// In zh, this message translates to:
  /// **'压缩失败，已分享原图，聊天软件可能显示为静图'**
  String get shareNormalizedFailed;

  /// No description provided for @settingsBackup.
  ///
  /// In zh, this message translates to:
  /// **'备份与恢复'**
  String get settingsBackup;

  /// No description provided for @backupNotConfigured.
  ///
  /// In zh, this message translates to:
  /// **'请先完成 WebDAV 配置'**
  String get backupNotConfigured;

  /// No description provided for @backupConfigure.
  ///
  /// In zh, this message translates to:
  /// **'配置 WebDAV'**
  String get backupConfigure;

  /// No description provided for @backupWebdavAddress.
  ///
  /// In zh, this message translates to:
  /// **'WebDAV 地址'**
  String get backupWebdavAddress;

  /// No description provided for @backupWebdavAddressHint.
  ///
  /// In zh, this message translates to:
  /// **'例如 https://dav.example.com/dav/'**
  String get backupWebdavAddressHint;

  /// No description provided for @backupUsername.
  ///
  /// In zh, this message translates to:
  /// **'用户名'**
  String get backupUsername;

  /// No description provided for @backupPassword.
  ///
  /// In zh, this message translates to:
  /// **'密码 / 令牌'**
  String get backupPassword;

  /// No description provided for @backupBackupDir.
  ///
  /// In zh, this message translates to:
  /// **'备份目录'**
  String get backupBackupDir;

  /// No description provided for @backupBackupDirHint.
  ///
  /// In zh, this message translates to:
  /// **'WebDAV 上的子目录，例如 backups/little-meme'**
  String get backupBackupDirHint;

  /// No description provided for @backupSave.
  ///
  /// In zh, this message translates to:
  /// **'保存'**
  String get backupSave;

  /// No description provided for @backupTestConnection.
  ///
  /// In zh, this message translates to:
  /// **'测试连接'**
  String get backupTestConnection;

  /// No description provided for @backupTestSuccess.
  ///
  /// In zh, this message translates to:
  /// **'连接成功'**
  String get backupTestSuccess;

  /// No description provided for @backupTestFailed.
  ///
  /// In zh, this message translates to:
  /// **'连接失败'**
  String get backupTestFailed;

  /// No description provided for @backupNow.
  ///
  /// In zh, this message translates to:
  /// **'立即备份'**
  String get backupNow;

  /// No description provided for @backupRestore.
  ///
  /// In zh, this message translates to:
  /// **'从备份恢复'**
  String get backupRestore;

  /// No description provided for @backupLastTimeLabel.
  ///
  /// In zh, this message translates to:
  /// **'上次备份'**
  String get backupLastTimeLabel;

  /// No description provided for @backupLastTime.
  ///
  /// In zh, this message translates to:
  /// **'上次备份：{time}'**
  String backupLastTime(String time);

  /// No description provided for @backupNever.
  ///
  /// In zh, this message translates to:
  /// **'从未备份'**
  String get backupNever;

  /// No description provided for @backupPackaging.
  ///
  /// In zh, this message translates to:
  /// **'正在打包…'**
  String get backupPackaging;

  /// No description provided for @backupUploading.
  ///
  /// In zh, this message translates to:
  /// **'正在上传…'**
  String get backupUploading;

  /// No description provided for @backupSuccess.
  ///
  /// In zh, this message translates to:
  /// **'备份成功'**
  String get backupSuccess;

  /// No description provided for @backupFailed.
  ///
  /// In zh, this message translates to:
  /// **'备份失败'**
  String get backupFailed;

  /// No description provided for @backupRestoreTitle.
  ///
  /// In zh, this message translates to:
  /// **'选择备份'**
  String get backupRestoreTitle;

  /// No description provided for @backupRestoreLoading.
  ///
  /// In zh, this message translates to:
  /// **'正在加载备份列表…'**
  String get backupRestoreLoading;

  /// No description provided for @backupRestoreEmpty.
  ///
  /// In zh, this message translates to:
  /// **'备份目录为空'**
  String get backupRestoreEmpty;

  /// No description provided for @backupRestoreListFailed.
  ///
  /// In zh, this message translates to:
  /// **'读取备份列表失败'**
  String get backupRestoreListFailed;

  /// No description provided for @backupDeleteTooltip.
  ///
  /// In zh, this message translates to:
  /// **'删除备份'**
  String get backupDeleteTooltip;

  /// No description provided for @backupDeleteConfirmTitle.
  ///
  /// In zh, this message translates to:
  /// **'删除远端备份？'**
  String get backupDeleteConfirmTitle;

  /// No description provided for @backupDeleteConfirmBody.
  ///
  /// In zh, this message translates to:
  /// **'将从 WebDAV 永久删除备份文件「{name}」，删除后不可恢复，不影响本地表情库。'**
  String backupDeleteConfirmBody(String name);

  /// No description provided for @backupDeleteConfirmAction.
  ///
  /// In zh, this message translates to:
  /// **'删除'**
  String get backupDeleteConfirmAction;

  /// No description provided for @backupDeleteSuccess.
  ///
  /// In zh, this message translates to:
  /// **'已删除远端备份'**
  String get backupDeleteSuccess;

  /// No description provided for @backupRestoreConfirmTitle.
  ///
  /// In zh, this message translates to:
  /// **'恢复备份'**
  String get backupRestoreConfirmTitle;

  /// No description provided for @backupRestoreConfirmBody.
  ///
  /// In zh, this message translates to:
  /// **'本地当前表情库将被所选备份完全替换，且会先自动备份当前库。此操作不可撤销。'**
  String get backupRestoreConfirmBody;

  /// No description provided for @backupRestoreConfirmAction.
  ///
  /// In zh, this message translates to:
  /// **'恢复并覆盖本地'**
  String get backupRestoreConfirmAction;

  /// No description provided for @backupRestoreDownloading.
  ///
  /// In zh, this message translates to:
  /// **'正在下载备份…'**
  String get backupRestoreDownloading;

  /// No description provided for @backupRestoreValidating.
  ///
  /// In zh, this message translates to:
  /// **'正在校验备份…'**
  String get backupRestoreValidating;

  /// No description provided for @backupRestoreBackingUp.
  ///
  /// In zh, this message translates to:
  /// **'正在自动备份当前库…'**
  String get backupRestoreBackingUp;

  /// No description provided for @backupRestoreRestoring.
  ///
  /// In zh, this message translates to:
  /// **'正在恢复…'**
  String get backupRestoreRestoring;

  /// No description provided for @backupRestoreSuccess.
  ///
  /// In zh, this message translates to:
  /// **'恢复成功，缩略图将在后台重建'**
  String get backupRestoreSuccess;

  /// No description provided for @backupRestoreSuccessSkipped.
  ///
  /// In zh, this message translates to:
  /// **'恢复成功（已跳过自动备份），缩略图将在后台重建'**
  String get backupRestoreSuccessSkipped;

  /// No description provided for @backupRestoreCorruptedTitle.
  ///
  /// In zh, this message translates to:
  /// **'无法备份当前库'**
  String get backupRestoreCorruptedTitle;

  /// No description provided for @backupRestoreCorruptedBody.
  ///
  /// In zh, this message translates to:
  /// **'当前库存在损坏的原图，无法创建有效备份。继续将跳过自动备份，并完全替换本地库。此操作不可撤销。'**
  String get backupRestoreCorruptedBody;

  /// No description provided for @backupRestoreCorruptedAction.
  ///
  /// In zh, this message translates to:
  /// **'跳过备份并恢复'**
  String get backupRestoreCorruptedAction;

  /// No description provided for @backupRestoreFailed.
  ///
  /// In zh, this message translates to:
  /// **'恢复失败'**
  String get backupRestoreFailed;

  /// No description provided for @backupErrInvalidConfig.
  ///
  /// In zh, this message translates to:
  /// **'请先完成 WebDAV 配置'**
  String get backupErrInvalidConfig;

  /// No description provided for @backupErrInvalidAddress.
  ///
  /// In zh, this message translates to:
  /// **'WebDAV 地址非法'**
  String get backupErrInvalidAddress;

  /// No description provided for @backupErrAuthFailed.
  ///
  /// In zh, this message translates to:
  /// **'认证失败，请检查用户名和密码'**
  String get backupErrAuthFailed;

  /// No description provided for @backupErrNotFound.
  ///
  /// In zh, this message translates to:
  /// **'目标不存在'**
  String get backupErrNotFound;

  /// No description provided for @backupErrConflict.
  ///
  /// In zh, this message translates to:
  /// **'目标冲突'**
  String get backupErrConflict;

  /// No description provided for @backupErrRequestTooLarge.
  ///
  /// In zh, this message translates to:
  /// **'文件过大，超出服务端限制'**
  String get backupErrRequestTooLarge;

  /// No description provided for @backupErrInsufficientStorage.
  ///
  /// In zh, this message translates to:
  /// **'服务端存储空间不足'**
  String get backupErrInsufficientStorage;

  /// No description provided for @backupErrTimeout.
  ///
  /// In zh, this message translates to:
  /// **'请求超时，请检查网络后重试'**
  String get backupErrTimeout;

  /// No description provided for @backupErrNetwork.
  ///
  /// In zh, this message translates to:
  /// **'网络连接失败'**
  String get backupErrNetwork;

  /// No description provided for @backupErrInvalidArchive.
  ///
  /// In zh, this message translates to:
  /// **'备份文件损坏'**
  String get backupErrInvalidArchive;

  /// No description provided for @backupErrUnsupportedFormat.
  ///
  /// In zh, this message translates to:
  /// **'备份文件格式不受支持'**
  String get backupErrUnsupportedFormat;

  /// No description provided for @backupErrSchemaTooNew.
  ///
  /// In zh, this message translates to:
  /// **'备份由更新版本创建，当前应用无法恢复'**
  String get backupErrSchemaTooNew;

  /// No description provided for @backupErrPathTraversal.
  ///
  /// In zh, this message translates to:
  /// **'备份文件包含非法路径'**
  String get backupErrPathTraversal;

  /// No description provided for @backupErrDuplicate.
  ///
  /// In zh, this message translates to:
  /// **'备份文件记录重复'**
  String get backupErrDuplicate;

  /// No description provided for @backupErrHashMismatch.
  ///
  /// In zh, this message translates to:
  /// **'备份文件校验失败'**
  String get backupErrHashMismatch;

  /// No description provided for @backupErrMissingFile.
  ///
  /// In zh, this message translates to:
  /// **'原图缺失'**
  String get backupErrMissingFile;

  /// No description provided for @backupErrSourceFileCorrupted.
  ///
  /// In zh, this message translates to:
  /// **'本地原图已损坏，无法备份'**
  String get backupErrSourceFileCorrupted;

  /// No description provided for @backupErrWriteFailed.
  ///
  /// In zh, this message translates to:
  /// **'写入失败'**
  String get backupErrWriteFailed;

  /// No description provided for @backupErrCancelled.
  ///
  /// In zh, this message translates to:
  /// **'已取消'**
  String get backupErrCancelled;

  /// No description provided for @backupErrUnknown.
  ///
  /// In zh, this message translates to:
  /// **'操作失败，请重试'**
  String get backupErrUnknown;

  /// No description provided for @progressLockedHint.
  ///
  /// In zh, this message translates to:
  /// **'任务进行中，完成后可通过按钮关闭'**
  String get progressLockedHint;

  /// No description provided for @importScanCount.
  ///
  /// In zh, this message translates to:
  /// **'已扫描 {count} 个文件'**
  String importScanCount(int count);

  /// No description provided for @importScanCancelConfirmTitle.
  ///
  /// In zh, this message translates to:
  /// **'取消扫描？'**
  String get importScanCancelConfirmTitle;

  /// No description provided for @importScanCancelConfirmBody.
  ///
  /// In zh, this message translates to:
  /// **'确定要取消扫描吗？'**
  String get importScanCancelConfirmBody;

  /// No description provided for @importScanCanceledTitle.
  ///
  /// In zh, this message translates to:
  /// **'已取消扫描'**
  String get importScanCanceledTitle;

  /// No description provided for @importScanCanceledBody.
  ///
  /// In zh, this message translates to:
  /// **'未导入任何文件。'**
  String get importScanCanceledBody;

  /// No description provided for @importResultTitle.
  ///
  /// In zh, this message translates to:
  /// **'导入完成'**
  String get importResultTitle;

  /// No description provided for @backupCancelConfirmTitle.
  ///
  /// In zh, this message translates to:
  /// **'取消备份？'**
  String get backupCancelConfirmTitle;

  /// No description provided for @backupCancelConfirmBody.
  ///
  /// In zh, this message translates to:
  /// **'确定要取消备份吗？'**
  String get backupCancelConfirmBody;

  /// No description provided for @backupCanceled.
  ///
  /// In zh, this message translates to:
  /// **'已取消备份'**
  String get backupCanceled;

  /// No description provided for @backupTesting.
  ///
  /// In zh, this message translates to:
  /// **'正在测试连接…'**
  String get backupTesting;

  /// No description provided for @restoreCancelConfirmTitle.
  ///
  /// In zh, this message translates to:
  /// **'取消恢复？'**
  String get restoreCancelConfirmTitle;

  /// No description provided for @restoreCancelConfirmBody.
  ///
  /// In zh, this message translates to:
  /// **'确定要取消恢复吗？'**
  String get restoreCancelConfirmBody;

  /// No description provided for @restoreCanceled.
  ///
  /// In zh, this message translates to:
  /// **'已取消恢复，本地表情库未改变'**
  String get restoreCanceled;

  /// No description provided for @restoreCannotCancelHint.
  ///
  /// In zh, this message translates to:
  /// **'正在写入本地库，不可取消'**
  String get restoreCannotCancelHint;

  /// No description provided for @settingsMemeDirectoryMigrateCancelConfirmTitle.
  ///
  /// In zh, this message translates to:
  /// **'取消迁移？'**
  String get settingsMemeDirectoryMigrateCancelConfirmTitle;

  /// No description provided for @settingsMemeDirectoryMigrateCancelConfirmBody.
  ///
  /// In zh, this message translates to:
  /// **'确定要取消迁移吗？已复制的临时文件将被清理，原目录保持不变。'**
  String get settingsMemeDirectoryMigrateCancelConfirmBody;

  /// No description provided for @importScanCancelConfirmContinue.
  ///
  /// In zh, this message translates to:
  /// **'继续扫描'**
  String get importScanCancelConfirmContinue;

  /// No description provided for @importScanCancelConfirmAction.
  ///
  /// In zh, this message translates to:
  /// **'取消扫描'**
  String get importScanCancelConfirmAction;

  /// No description provided for @backupCancelConfirmContinue.
  ///
  /// In zh, this message translates to:
  /// **'继续备份'**
  String get backupCancelConfirmContinue;

  /// No description provided for @backupCancelConfirmAction.
  ///
  /// In zh, this message translates to:
  /// **'取消备份'**
  String get backupCancelConfirmAction;

  /// No description provided for @restoreCancelConfirmContinue.
  ///
  /// In zh, this message translates to:
  /// **'继续恢复'**
  String get restoreCancelConfirmContinue;

  /// No description provided for @restoreCancelConfirmAction.
  ///
  /// In zh, this message translates to:
  /// **'取消恢复'**
  String get restoreCancelConfirmAction;

  /// No description provided for @settingsMemeDirectoryMigrateCancelConfirmContinue.
  ///
  /// In zh, this message translates to:
  /// **'继续迁移'**
  String get settingsMemeDirectoryMigrateCancelConfirmContinue;

  /// No description provided for @settingsMemeDirectoryMigrateCancelConfirmAction.
  ///
  /// In zh, this message translates to:
  /// **'取消迁移'**
  String get settingsMemeDirectoryMigrateCancelConfirmAction;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
