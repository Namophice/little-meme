// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get appName => 'Little Meme';

  @override
  String get appTagline => '开源、免费、跨平台的表情包管理器';

  @override
  String get navLibrary => '表情库';

  @override
  String get navTags => '标签管理';

  @override
  String get navSettings => '设置';

  @override
  String get libraryAll => '全部';

  @override
  String get libraryFavorites => '收藏';

  @override
  String get libraryUntagged => '未打标签';

  @override
  String get libraryTagGroup => '标签';

  @override
  String get librarySearchHint => '搜索标签';

  @override
  String get librarySortLabel => '排序';

  @override
  String get sortNewest => '最新导入';

  @override
  String get sortOldest => '最早导入';

  @override
  String get sortRandom => '随机';

  @override
  String get libraryOnlyFavorites => '仅收藏';

  @override
  String libraryCount(int count) {
    return '共 $count 张';
  }

  @override
  String libraryFilteredCount(int count) {
    return '筛选出 $count 张';
  }

  @override
  String get libraryEmptyTitle => '还没有表情';

  @override
  String get libraryEmptyBody => '导入第一批表情，开始建立你自己的表情库。';

  @override
  String get libraryEmptyAction => '导入表情';

  @override
  String get libraryNoResultTitle => '没有符合条件的结果';

  @override
  String get libraryNoResultBody => '试试清除筛选或换一组标签。';

  @override
  String get libraryClearFilters => '清除筛选';

  @override
  String librarySelectedTags(int count) {
    return '已选 $count 个标签（交集优先展示）';
  }

  @override
  String get importTitle => '导入表情';

  @override
  String get importFromFolder => '从目录导入';

  @override
  String get importFromFolderHint => '默认包含子目录，可批量导入整个收藏夹';

  @override
  String get importFromFiles => '选择文件导入';

  @override
  String get importFromFilesHint => '支持 PNG / JPG / WebP / GIF / APNG';

  @override
  String get importIncludeSubfolders => '包含子目录';

  @override
  String get importStart => '开始导入';

  @override
  String get importScanning => '正在扫描…';

  @override
  String get importScanFailedTitle => '扫描失败';

  @override
  String get importNoImagesTitle => '未找到支持的图片';

  @override
  String get importNoImagesBody => '所选位置没有 PNG / JPG / WebP / GIF / APNG 图片。';

  @override
  String get importReselect => '重新选择';

  @override
  String importFileCount(int count) {
    return '已选 $count 个文件';
  }

  @override
  String importTotalSize(String size) {
    return '总大小 $size';
  }

  @override
  String importScanWarnings(int count) {
    return '有 $count 个目录无法读取，将跳过';
  }

  @override
  String get importProgressTitle => '正在导入';

  @override
  String importProgressCount(int processed, int total) {
    return '$processed / $total';
  }

  @override
  String importProgressDetail(int succeeded, int skipped, int failed) {
    return '成功 $succeeded · 跳过 $skipped · 失败 $failed';
  }

  @override
  String get importCancel => '取消导入';

  @override
  String get importCancelConfirmTitle => '取消导入？';

  @override
  String get importCancelConfirmBody => '已导入的文件会保留，剩余文件将不再导入。';

  @override
  String importToastImported(int count) {
    return '已导入 $count 张';
  }

  @override
  String importToastImportedSkipped(int count, int skipped) {
    return '已导入 $count 张，跳过 $skipped 张重复';
  }

  @override
  String importToastImportedFailed(int count, int failed) {
    return '已导入 $count 张，$failed 张未能导入';
  }

  @override
  String importToastImportedSkippedFailed(int count, int skipped, int failed) {
    return '已导入 $count 张，跳过 $skipped 张，$failed 张失败';
  }

  @override
  String get importToastAllSkipped => '这些表情已经在库里';

  @override
  String importToastFailed(int failed) {
    return '导入失败：$failed 张未能导入';
  }

  @override
  String get importToastCanceled => '已取消导入（已导入部分保留）';

  @override
  String get importErrorUnsupportedFormat => '不支持的格式';

  @override
  String get importErrorCorruptedFile => '文件损坏或无法解码';

  @override
  String get importErrorTooLarge => '图片过大，已跳过';

  @override
  String get importErrorPermissionDenied => '没有读取权限';

  @override
  String get importErrorNotFound => '源文件不存在或已被移动';

  @override
  String get importErrorSourceChanged => '文件在导入过程中发生变化';

  @override
  String get importErrorDiskFull => '磁盘空间不足';

  @override
  String get importErrorDbError => '写入数据库失败';

  @override
  String get importErrorUnknown => '未知错误';

  @override
  String get tagsTitle => '标签管理';

  @override
  String get tagsMerge => '合并标签';

  @override
  String get tagsCreate => '新建标签';

  @override
  String get tagsActionsTooltip => '标签操作';

  @override
  String get tagsEmptyTitle => '还没有标签';

  @override
  String get tagsEmptyBody => '选中表情后批量打标签，标签会显示在这里。';

  @override
  String tagsCount(int count) {
    return '$count 张';
  }

  @override
  String get tagsRename => '重命名';

  @override
  String get tagsDelete => '删除';

  @override
  String get settingsTitle => '设置';

  @override
  String get settingsAppearance => '外观';

  @override
  String get settingsTheme => '主题';

  @override
  String get settingsThemeColor => '主题色';

  @override
  String get settingsPreviewTileSize => '预览图片框尺寸';

  @override
  String get tileSizeExtraSmall => '特小';

  @override
  String get tileSizeSmall => '小';

  @override
  String get tileSizeMedium => '标准';

  @override
  String get tileSizeLarge => '大';

  @override
  String get tileSizeExtraLarge => '特大';

  @override
  String get themeColorWarmOrange => '暖橙';

  @override
  String get themeColorSakura => '樱粉';

  @override
  String get themeColorBerry => '莓红';

  @override
  String get themeColorAmber => '琥珀';

  @override
  String get themeColorMint => '薄荷';

  @override
  String get themeColorSky => '天青';

  @override
  String get themeColorIris => '鸢尾';

  @override
  String get themeColorGraphite => '石墨';

  @override
  String get themeSystem => '跟随系统';

  @override
  String get themeLight => '浅色';

  @override
  String get themeDark => '深色';

  @override
  String get settingsGeneral => '常规';

  @override
  String get settingsDefaultSort => '默认排序';

  @override
  String get settingsAnimationPolicy => '动图播放';

  @override
  String get animationAutoplay => '可见即播';

  @override
  String get animationHover => '悬停播放';

  @override
  String get animationStatic => '仅静态';

  @override
  String get settingsLaunchAtLogin => '开机自启动';

  @override
  String get settingsLaunchAtLoginHint => '开机后自动启动，关闭窗口后驻留托盘';

  @override
  String get settingsLaunchAtLoginFailed => '开机自启动设置失败，请重试';

  @override
  String get settingsOngoingNotification => '常驻通知栏';

  @override
  String get settingsOngoingNotificationHint => '在通知栏保留入口，点按回到表情库';

  @override
  String get settingsOngoingNotificationFailed => '无法开启通知，请在系统设置中允许通知';

  @override
  String get settingsHideFromRecents => '隐藏程序后台界面';

  @override
  String get settingsHideFromRecentsHint => '开启后本应用不再出现在系统最近任务列表';

  @override
  String get settingsHideFromRecentsConfirmTitle => '隐藏程序后台界面？';

  @override
  String get settingsHideFromRecentsConfirmBody =>
      '开启后将隐藏本应用在系统最近任务中的界面。请先确认已在系统最近任务中锁定本应用后台；隐藏后可通过桌面图标或通知栏重新进入。';

  @override
  String get settingsHideFromRecentsConfirmAction => '已锁定，开启';

  @override
  String get settingsHideFromRecentsFailed => '设置失败，请重试';

  @override
  String get settingsBatteryOptimization => '电池优化白名单';

  @override
  String get settingsBatteryOptimizationAdded => '已加入白名单';

  @override
  String get settingsBatteryOptimizationNotAdded =>
      '未加入白名单，点按前往系统设置（部分机型还需放行自启动 / 后台管理）';

  @override
  String get settingsBatteryOptimizationOpenFailed => '无法打开电池优化设置页';

  @override
  String get settingsShortcut => '快捷键';

  @override
  String get settingsShortcutCurrent => '唤起主窗口';

  @override
  String get settingsShortcutHint => '默认 Ctrl + Shift + M，可录制修改';

  @override
  String get settingsHotkeyRecorderTitle => '录制快捷键';

  @override
  String get settingsHotkeyRecording => '请按下快捷键组合（修饰键 + 主键）：';

  @override
  String get settingsHotkeyRecorderWaiting => '等待按键…';

  @override
  String get settingsHotkeyNeedModifier => '请搭配 Ctrl / Alt / Shift 修饰键';

  @override
  String get settingsHotkeyRecord => '录制';

  @override
  String get settingsHotkeyRestoreDefault => '恢复默认';

  @override
  String get settingsHotkeyApplied => '快捷键已更新';

  @override
  String get settingsHotkeyRestored => '已恢复默认快捷键';

  @override
  String get settingsHotkeyConflict => '快捷键被占用，请更换';

  @override
  String get settingsData => '数据';

  @override
  String get settingsDataDirectory => '数据目录';

  @override
  String get settingsMemeDirectory => '表情包文件目录';

  @override
  String get settingsMemeDirectoryChange => '更改目录';

  @override
  String get settingsMemeDirectoryRestoreDefault => '恢复默认目录';

  @override
  String get settingsMemeDirectoryUnavailable => '目录不可用，请重新选择或恢复默认';

  @override
  String get settingsMemeDirectoryMigrating => '正在迁移表情包';

  @override
  String settingsMemeDirectoryMigrateProgress(int processed, int total) {
    return '已处理 $processed / $total';
  }

  @override
  String get settingsMemeDirectoryMigrated => '表情包目录已切换';

  @override
  String get settingsMemeDirectoryMigrateCancelled => '已取消迁移，原目录不变';

  @override
  String get settingsMemeDirectoryMigrateFailed => '迁移失败，原目录不变';

  @override
  String get settingsHelp => '帮助';

  @override
  String get settingsReplayOnboarding => '重新查看引导';

  @override
  String get settingsLanguageFonts => '语言与字体';

  @override
  String get settingsLanguage => '界面语言';

  @override
  String get settingsFont => '应用字体';

  @override
  String get settingsRestoreDefaultFont => '恢复默认字体';

  @override
  String get settingsRestoreDefaultFontDone => '已恢复默认字体';

  @override
  String get languageLabel => '界面语言';

  @override
  String get languageZh => '简体中文';

  @override
  String get languageEn => 'English';

  @override
  String get fontPickerTitle => '选择字体';

  @override
  String get fontPickerSubtitle => '选择一种用于整个应用的字体，可随时在设置中修改。';

  @override
  String get fontPreviewLabel => '预览';

  @override
  String get fontCurrentFont => '当前字体';

  @override
  String get fontSearchHint => '搜索字体名称';

  @override
  String get fontSectionBundled => '开发者字体';

  @override
  String get fontSectionGeneric => '通用字体';

  @override
  String get fontSourceBundled => '开发者';

  @override
  String get fontSourceSystem => '系统';

  @override
  String get fontDefaultBadge => '默认';

  @override
  String get fontShowAll => '显示全部字体';

  @override
  String get fontShowAllHint => '列出缺少当前语言字形的字体，可能出现方框';

  @override
  String get fontUseThisFont => '使用此字体';

  @override
  String get fontNoMatch => '没有匹配的字体';

  @override
  String get fontLoading => '正在加载字体…';

  @override
  String get fontFamilySansSerif => '系统默认';

  @override
  String get fontFamilySerif => '衬线';

  @override
  String get fontFamilyMonospace => '等宽';

  @override
  String get fontMissingGlyphBadge => '缺字';

  @override
  String get fontFallbackNoticeMissing => '之前选择的字体不可用，已自动切回默认字体。';

  @override
  String get fontFallbackNoticeLanguage => '所选字体缺少当前语言字形，已自动切回默认字体。';

  @override
  String get onboardingFontTitle => '选择语言与字体';

  @override
  String get onboardingFontBody => '选择界面语言和应用字体，可以先跳过，稍后在设置中随时修改。';

  @override
  String get settingsAbout => '关于';

  @override
  String settingsVersion(String version) {
    return '版本 $version';
  }

  @override
  String get settingsSourceCode => '源代码';

  @override
  String get settingsCheckForUpdates => '检查新版本';

  @override
  String get settingsCheckForUpdatesFailed => '无法打开 Releases 页面';

  @override
  String get settingsLicense => '开源许可证';

  @override
  String get settingsLicenseValue => 'GNU General Public License v3.0';

  @override
  String get onboardingSkip => '跳过';

  @override
  String get onboardingNext => '下一步';

  @override
  String get onboardingStart => '开始使用';

  @override
  String get onboardingTitle1 => '表情存在你自己的设备里';

  @override
  String get onboardingBody1 => 'Little Meme 本地优先，不联网也能用；导入的图片统一保存在应用数据目录。';

  @override
  String get onboardingTitle2 => '一次导入，自动去重';

  @override
  String get onboardingBody2 => '从目录或文件导入，按内容哈希跳过重复图片，原文件删除不影响库内表情。';

  @override
  String get onboardingTitle3 => '用标签快速找图';

  @override
  String get onboardingBody3 => '选中表情批量打标签；多选标签时交集优先展示，常用表情可以收藏置顶。';

  @override
  String get commonCancel => '取消';

  @override
  String get commonConfirm => '确定';

  @override
  String get commonClose => '关闭';

  @override
  String get commonComingSoon => '功能开发中';

  @override
  String get commonLoadError => '数据加载失败';

  @override
  String get commonErrorMessage => '请重试；若持续失败，请查看日志目录。';

  @override
  String get commonRetry => '重试';

  @override
  String get copySuccess => '已复制';

  @override
  String get copyFailed => '复制失败';

  @override
  String get copyFileUnreadable => '复制失败：文件不可读';

  @override
  String get copyUnsupported => '此平台暂不支持复制';

  @override
  String get copySemanticsHint => '点击复制到剪贴板';

  @override
  String get shareSemanticsHint => '点按分享';

  @override
  String get gridComingSoon => '网格墙将在 M3 里程碑接入';

  @override
  String get uiBack => '返回';

  @override
  String get uiCancel => '取消';

  @override
  String get uiClearSearch => '清除搜索';

  @override
  String get uiClose => '关闭';

  @override
  String get uiCopy => '复制';

  @override
  String get uiCut => '剪切';

  @override
  String get uiDialog => '对话框';

  @override
  String get uiHidePassword => '隐藏密码';

  @override
  String get uiMore => '更多';

  @override
  String get uiNoSearchResults => '无搜索结果';

  @override
  String get uiPaste => '粘贴';

  @override
  String get uiReset => '重置';

  @override
  String get uiSelect => '选择';

  @override
  String get uiSearch => '搜索';

  @override
  String get uiSelectAll => '全选';

  @override
  String get uiShowLess => '收起';

  @override
  String get uiShowMore => '展开';

  @override
  String get uiShowPassword => '显示密码';

  @override
  String get uiSort => '排序';

  @override
  String get uiSubmit => '提交';

  @override
  String multiSelectCount(int count) {
    return '已选 $count 张';
  }

  @override
  String get multiSelectTag => '标签';

  @override
  String get multiSelectSelectAll => '全选';

  @override
  String get memeActionCopy => '复制';

  @override
  String get memeActionFavorite => '收藏';

  @override
  String get memeActionUnfavorite => '取消收藏';

  @override
  String get memeActionTag => '设标签';

  @override
  String get memeActionDelete => '删除';

  @override
  String get memeSelectedSemantics => '已选中';

  @override
  String get memeBadgeAnimated => '动图';

  @override
  String get memeBadgeFavorite => '已收藏';

  @override
  String deleteConfirmTitle(int count) {
    return '删除 $count 张表情？';
  }

  @override
  String get deleteConfirmBody => '将同时删除本地文件，不可恢复。';

  @override
  String get deleteConfirmAction => '删除';

  @override
  String tagPanelTitle(int count) {
    return '为 $count 张表情添加标签';
  }

  @override
  String get tagPanelSearchHint => '搜索或输入新标签名';

  @override
  String tagPanelCreateItem(String name) {
    return '创建标签「$name」';
  }

  @override
  String tagPanelCreateConfirm(String name) {
    return '创建标签「$name」？';
  }

  @override
  String get tagPanelStateNone => '未包含';

  @override
  String get tagPanelStatePartial => '部分已含';

  @override
  String get tagPanelStateIncluded => '已含';

  @override
  String get tagPanelPendingAdd => '待追加';

  @override
  String get tagPanelPendingRemove => '待移除';

  @override
  String get tagPanelRemoveMode => '移除选中标签';

  @override
  String get tagPanelSuccess => '已更新标签';

  @override
  String get tagPanelNoTags => '还没有标签';

  @override
  String get tagsNameHint => '标签名称';

  @override
  String get tagsNameEmpty => '名称不能为空';

  @override
  String get tagsNameTooLong => '名称不能超过 64 个字符';

  @override
  String get tagsNameDuplicate => '已存在同名标签';

  @override
  String tagsDeleteConfirmTitle(String name) {
    return '删除标签「$name」？';
  }

  @override
  String get tagsDeleteConfirmBody => '仅移除标签，表情不会被删除。';

  @override
  String tagsRenameMergeConfirm(String target) {
    return '将合并到「$target」，源标签会被删除';
  }

  @override
  String get tagsMergeSourceLabel => '源标签';

  @override
  String get tagsMergeTargetLabel => '目标标签';

  @override
  String tagsMergeConfirm(int count, String target) {
    return '将把 $count 张表情合并到「$target」，源标签会被删除';
  }

  @override
  String get libraryRandomMeme => '随机一张';

  @override
  String get trayMenuOpenMain => '打开主窗口';

  @override
  String get trayMenuExit => '退出';

  @override
  String get memeActionShare => '分享';

  @override
  String get shareUnsupported => '当前平台不支持系统分享';

  @override
  String get shareFileUnreadable => '文件不可读，无法分享';

  @override
  String get shareFailed => '分享失败，请重试';

  @override
  String get shareNormalizedFailed => '压缩失败，已分享原图，聊天软件可能显示为静图';

  @override
  String get settingsBackup => '备份与恢复';

  @override
  String get backupNotConfigured => '请先完成 WebDAV 配置';

  @override
  String get backupConfigure => '配置 WebDAV';

  @override
  String get backupWebdavAddress => 'WebDAV 地址';

  @override
  String get backupWebdavAddressHint => '例如 https://dav.example.com/dav/';

  @override
  String get backupUsername => '用户名';

  @override
  String get backupPassword => '密码 / 令牌';

  @override
  String get backupBackupDir => '备份目录';

  @override
  String get backupBackupDirHint => 'WebDAV 上的子目录，例如 backups/little-meme';

  @override
  String get backupSave => '保存';

  @override
  String get backupTestConnection => '测试连接';

  @override
  String get backupTestSuccess => '连接成功';

  @override
  String get backupTestFailed => '连接失败';

  @override
  String get backupNow => '立即备份';

  @override
  String get backupRestore => '从备份恢复';

  @override
  String get backupLastTimeLabel => '上次备份';

  @override
  String backupLastTime(String time) {
    return '上次备份：$time';
  }

  @override
  String get backupNever => '从未备份';

  @override
  String get backupPackaging => '正在打包…';

  @override
  String get backupUploading => '正在上传…';

  @override
  String get backupSuccess => '备份成功';

  @override
  String get backupFailed => '备份失败';

  @override
  String get backupRestoreTitle => '选择备份';

  @override
  String get backupRestoreLoading => '正在加载备份列表…';

  @override
  String get backupRestoreEmpty => '备份目录为空';

  @override
  String get backupRestoreListFailed => '读取备份列表失败';

  @override
  String get backupDeleteTooltip => '删除备份';

  @override
  String get backupDeleteConfirmTitle => '删除远端备份？';

  @override
  String backupDeleteConfirmBody(String name) {
    return '将从 WebDAV 永久删除备份文件「$name」，删除后不可恢复，不影响本地表情库。';
  }

  @override
  String get backupDeleteConfirmAction => '删除';

  @override
  String get backupDeleteSuccess => '已删除远端备份';

  @override
  String get backupRestoreConfirmTitle => '恢复备份';

  @override
  String get backupRestoreConfirmBody =>
      '本地当前表情库将被所选备份完全替换，且会先自动备份当前库。此操作不可撤销。';

  @override
  String get backupRestoreConfirmAction => '恢复并覆盖本地';

  @override
  String get backupRestoreDownloading => '正在下载备份…';

  @override
  String get backupRestoreValidating => '正在校验备份…';

  @override
  String get backupRestoreBackingUp => '正在自动备份当前库…';

  @override
  String get backupRestoreRestoring => '正在恢复…';

  @override
  String get backupRestoreSuccess => '恢复成功，缩略图将在后台重建';

  @override
  String get backupRestoreSuccessSkipped => '恢复成功（已跳过自动备份），缩略图将在后台重建';

  @override
  String get backupRestoreCorruptedTitle => '无法备份当前库';

  @override
  String get backupRestoreCorruptedBody =>
      '当前库存在损坏的原图，无法创建有效备份。继续将跳过自动备份，并完全替换本地库。此操作不可撤销。';

  @override
  String get backupRestoreCorruptedAction => '跳过备份并恢复';

  @override
  String get backupRestoreFailed => '恢复失败';

  @override
  String get backupErrInvalidConfig => '请先完成 WebDAV 配置';

  @override
  String get backupErrInvalidAddress => 'WebDAV 地址非法';

  @override
  String get backupErrAuthFailed => '认证失败，请检查用户名和密码';

  @override
  String get backupErrNotFound => '目标不存在';

  @override
  String get backupErrConflict => '目标冲突';

  @override
  String get backupErrRequestTooLarge => '文件过大，超出服务端限制';

  @override
  String get backupErrInsufficientStorage => '服务端存储空间不足';

  @override
  String get backupErrTimeout => '请求超时，请检查网络后重试';

  @override
  String get backupErrNetwork => '网络连接失败';

  @override
  String get backupErrInvalidArchive => '备份文件损坏';

  @override
  String get backupErrUnsupportedFormat => '备份文件格式不受支持';

  @override
  String get backupErrSchemaTooNew => '备份由更新版本创建，当前应用无法恢复';

  @override
  String get backupErrPathTraversal => '备份文件包含非法路径';

  @override
  String get backupErrDuplicate => '备份文件记录重复';

  @override
  String get backupErrHashMismatch => '备份文件校验失败';

  @override
  String get backupErrMissingFile => '原图缺失';

  @override
  String get backupErrSourceFileCorrupted => '本地原图已损坏，无法备份';

  @override
  String get backupErrWriteFailed => '写入失败';

  @override
  String get backupErrCancelled => '已取消';

  @override
  String get backupErrUnknown => '操作失败，请重试';

  @override
  String get progressLockedHint => '任务进行中，完成后可通过按钮关闭';

  @override
  String importScanCount(int count) {
    return '已扫描 $count 个文件';
  }

  @override
  String get importScanCancelConfirmTitle => '取消扫描？';

  @override
  String get importScanCancelConfirmBody => '确定要取消扫描吗？';

  @override
  String get importScanCanceledTitle => '已取消扫描';

  @override
  String get importScanCanceledBody => '未导入任何文件。';

  @override
  String get importResultTitle => '导入完成';

  @override
  String get backupCancelConfirmTitle => '取消备份？';

  @override
  String get backupCancelConfirmBody => '确定要取消备份吗？';

  @override
  String get backupCanceled => '已取消备份';

  @override
  String get backupTesting => '正在测试连接…';

  @override
  String get restoreCancelConfirmTitle => '取消恢复？';

  @override
  String get restoreCancelConfirmBody => '确定要取消恢复吗？';

  @override
  String get restoreCanceled => '已取消恢复，本地表情库未改变';

  @override
  String get restoreCannotCancelHint => '正在写入本地库，不可取消';

  @override
  String get settingsMemeDirectoryMigrateCancelConfirmTitle => '取消迁移？';

  @override
  String get settingsMemeDirectoryMigrateCancelConfirmBody =>
      '确定要取消迁移吗？已复制的临时文件将被清理，原目录保持不变。';

  @override
  String get importScanCancelConfirmContinue => '继续扫描';

  @override
  String get importScanCancelConfirmAction => '取消扫描';

  @override
  String get backupCancelConfirmContinue => '继续备份';

  @override
  String get backupCancelConfirmAction => '取消备份';

  @override
  String get restoreCancelConfirmContinue => '继续恢复';

  @override
  String get restoreCancelConfirmAction => '取消恢复';

  @override
  String get settingsMemeDirectoryMigrateCancelConfirmContinue => '继续迁移';

  @override
  String get settingsMemeDirectoryMigrateCancelConfirmAction => '取消迁移';
}
