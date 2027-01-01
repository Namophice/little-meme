# Changelog

本文件记录 LittleMeme 的重要变更。格式参考 [Keep a Changelog](https://keepachangelog.com/)。

All notable changes to LittleMeme are documented here. Format based on [Keep a Changelog](https://keepachangelog.com/).

---

## [0.2.1] - 2027-01-01 · 已发布

### 新增 · Added

- **在线市场搜索结果本地缓存，同地址优先本地渲染（#49 F3）**：斗图啦无独立缩略图，搜索结果原图现在会缓存进库并标记为「仅搜索缓存」——**不出现在本地图库网格、筛选（全部 / 仅收藏）、结果计数、「随机一张」与备份包中**；后续搜索出现相同（市场 + 原图地址）时直接以本地资源渲染，不再重复下载。缓存总量上限 256 MB，超出时按最近使用时间淘汰最旧（行、原图与缩略图一并删除），绝不影响收藏与用户导入的图片。点击搜索结果隐性导入、或从本地导入同内容图片时，该缓存行会提升为正常记录并出现在本地库中
- **Local cache for online market search results, local-first rendering (#49 F3)**: online market search results are now cached locally as cache-only records that never appear in the library grid, filters, result count, random pick, or backups; repeated searches for the same (market, original URL) render straight from local files without re-downloading. Capped at 256 MB with least-recently-used eviction (row, original and thumbnail removed together) that never touches favorites or user-imported images. Tapping a search result to import it, or importing the same content from disk, promotes the cached row into a normal library record

### 变更 · Changed

- **备份仅打包收藏图片，恢复仅替换收藏部分（#49 F2）**：WebDAV 备份压缩包现在只包含**收藏**图片的原图与相关元数据（未收藏图片与在线搜索缓存不入包）；恢复时只清空并重写**本地收藏集合**，未收藏图片与搜索缓存**保留不动**，且不再清空缩略图目录。旧格式的整库备份包仍可恢复，但只导入其中被标记为收藏的条目、未收藏部分静默忽略。恢复确认与结果文案同步更新，设置页备份区新增「备份只包含收藏的图片」说明
- **Backup packs only favorites; restore replaces only favorites (#49 F2)**: the WebDAV backup archive now contains only favorited images and their metadata (unfavorited images and the online search cache are excluded); restoring only clears and rewrites the local favorites while keeping unfavorited images and the search cache intact, and no longer wipes the thumbnail directory. Legacy whole-library backups still restore, but only their favorited entries are imported and the rest are silently skipped. Restore confirmation and result copy were updated, and Settings now states that backups contain only favorited images
- **多选批量操作后自动退出多选（#49 F1）**：多选模式下点击收藏 / 取消收藏 / 复制 / 分享 / 删除并**成功完成**后，自动清空选择并退出多选模式；动作失败或取消删除二次确认时保持多选以便重试。「全选」不触发自动退出，「取消」本身即退出；键盘 `Ctrl+C` / `Delete` 成功后同样退出，`Ctrl+A` 不退出
- **Multi-select exits automatically after a batch action (#49 F1)**: in multi-select mode, completing favorite / unfavorite / copy / share / delete clears the selection and leaves multi-select mode; a failed action or a cancelled delete confirmation keeps the selection for retry. “Select all” does not trigger the exit and “Cancel” exits by itself; keyboard `Ctrl+C` / `Delete` exit on success while `Ctrl+A` does not
- **右下角结果计数改为胶囊样式（#49 F4）**：主界面右下角「筛选出 xx 张 / 共 xx 张」由透明底纯文字改为胶囊形态 + 不透明底色（与多选操作条同表面层级），在花哨图片背景上仍清晰可读；文字前景按 WCAG AA 对比度派生。计数口径、位置以及多选态 / 搜索态下隐藏的规则不变
- **Result count changed to a solid pill (#49 F4)**: the bottom-right “Filtered x / x total” count is now a pill with an opaque surface (same level as the multi-select bar) so it stays readable over busy images, with a foreground derived to meet WCAG AA contrast. The wording, position, and hiding rules in multi-select / search mode are unchanged
- **预览框尺寸较小时收藏按钮按比例收敛（#49 B2）**：图片瓦片右下角的收藏按钮尺寸随「预览图片框尺寸」五档收敛——特小档 20 dp、小档 22 dp、标准及以上保持 28 dp，图标与距边偏移同步按比例收敛，小尺寸预览时不再遮挡图片主体，标准及以上档位保持原有可点尺寸
- **Favorite button scales down on small preview sizes (#49 B2)**: the tile favorite button now scales with the five preview tile sizes — 20 dp extra-small, 22 dp small, and 28 dp (unchanged) for medium and above — with the icon and edge inset scaling proportionally, so it no longer covers the image on small previews while staying tappable on larger ones

### 修复 · Fixed

- **移动端分享 GIF 到聊天软件后实际发送的是静图（#40 / #49 B3）**：定位到根因——`image` 包 4.13.1 的 `GifDecoder` 在 GIF 帧子矩形超出逻辑屏幕时会提前中断，导致多帧 GIF 被解码成单帧，分享前的「规格化」据此把动图错误地转成单帧 PNG 发出。现在改为从 GIF 图像描述符读取真实帧数与时长来判定，无法完整解码的多帧 GIF 一律回退分享原图（仍是动图），绝不产出静态图；同时 GIF 是否动图改为以文件内容为准，不再受库内记录影响。真正的单帧 GIF 与 APNG / 动态 WebP 行为不变。真机（微信 / QQ / TIM）验证待补
- **Sharing a GIF to chat apps sent a still image on mobile (#40 / #49 B3)**: root cause found — `image` 4.13.1's `GifDecoder` aborts early when a GIF frame's sub-rectangle exceeds the logical screen, decoding a multi-frame GIF as a single frame, so pre-share normalization wrongly re-encoded it to a still PNG. The normalizer now reads the true frame count and duration from the GIF image descriptors, and any multi-frame GIF that cannot be fully decoded falls back to sharing the original (still animated) instead of producing a still image; animation detection is now content-based rather than trusting the stored flag. True single-frame GIFs, APNG and animated WebP are unchanged. On-device (WeChat / QQ / TIM) verification still pending
- **在搜索框按 Esc 退出在线搜索后，搜索框内容未清空（#49 B1）**：焦点在搜索框时按 `Esc` 退回本地图库会同时清空搜索栏。手动逐字删空关键词仍不退出搜索态，框内清除按钮的「清空 + 退出」行为不变
- **Pressing Esc in the search box left the query behind (#49 B1)**: pressing `Esc` while the search field has focus now clears the search text as it returns to the local library. Manually deleting the query still does not exit search mode, and the inline clear button still clears and exits

## [0.2.0] - 2026-12-31 · 已发布

### 新增 · Added

- **主界面在线搜索与表情包市场接入（#22）**：主界面搜索框支持显式提交在线搜索（桌面回车、移动输入法「搜索」键、框内搜索图标按钮，空词不触发），通过抽象市场适配层接入 **斗图啦**（`https://www.doutula.com`，备用主机 `https://www.doutupk.com`），支持搜索态切换（隐藏本地网格、排序 / 随机一张 / 全部 / 仅收藏与本地计数）、滚动分页加载与底部重试、空态 / 错误重试与竞态防护；搜索结果复用本地图片框视觉与动图三策略（8 槽上限、仅视口内懒加载、> 2 MB 标记懒加载），不可多选且无收藏按钮；单击结果自动隐性导入本地库（SHA-256 去重、永久保留）后再执行桌面复制或移动分享；`Esc` / 移动返回键 / 框内清除按钮退出搜索态并恢复本地网格与原筛选（手动删空不退出，切页保留结果）；中英文 README 与设置页「关于」区新增市场名称、链接、致谢与版权声明
- **Online search & meme market integration (#22)**: added explicit-submit online search from the main search bar (desktop Enter, mobile IME Search action, and inline search button; blank queries are ignored) backed by an abstract `MemeMarket` adapter layer with **斗图啦 (doutula.com)** enabled (`https://www.doutula.com`, mirror `https://www.doutupk.com`); entering search mode hides the local grid, sort/random/filter controls and local count, supports infinite scroll pagination with retry footer, empty/error states, and stale-response protection; search results reuse the local tile frame and 8-slot animation policy (viewport-only lazy loading, >2 MB lazy marker) without multi-select or favorites; tapping a result silently imports and deduplicates it into the local library (SHA-256) before copying (desktop) or sharing (mobile); Esc, mobile back, or the inline clear button exit search mode and restore the local grid and previous filter (manual clearing does not exit; switching pages keeps results); added market credits, link, and copyright notice to both READMEs and Settings → About
- **WebDAV 备份文件列表添加删除按钮（#45）**：「从备份恢复」列表每项行尾新增常显删除按钮，点击弹出二次确认（明确提示删除远端备份不可恢复、不影响本地表情库），确认后删除 WebDAV 远端备份文件、刷新列表并提示成功；取消不改动，失败保留列表并提示错误

- **Delete button in WebDAV backup file list (#45)**: each backup item in the restore list now shows a trailing delete button; tapping asks for confirmation (explicitly noting permanent remote deletion without affecting the local library), then deletes the remote WebDAV backup, refreshes the list, and shows a notice; cancel leaves everything unchanged, and failures keep the list intact with an error notice

### 变更 · Changed

- **移除本地标签管理入口并收敛表情库筛选（#47）**：移除全部用户可见标签界面入口（移动端底部导航「标签管理」、桌面端侧栏「标签管理」导航与标签分组、多选操作条「标签」按钮与批量标签面板、右键菜单「设标签」、标签管理页及引导页第 4 步），保留底层数据库标签表、存量数据与 WebDAV 备份兼容；移动端底部导航精简为「表情库 / 导入表情 / 设置」3 项（导入居中强调）；桌面与移动端表情库筛选统一收敛为「全部 / 仅收藏」两个互斥按钮（桌面在工具条下方新增独立筛选行，移除原侧栏筛选入口），并将选中状态持久化到本地偏好，重启后自动恢复
- **主界面搜索框占位改为「在线搜索」并接入在线搜索（#22）**：全平台表情库主界面搜索框占位文案改为「在线搜索」（英文「Search online」），接入斗图啦在线搜索与结果隐性导入 / 复制 / 分享交互（见「新增 · Added」）
- **品牌标语统一为「开源、免费、跨平台的表情包管理器」**：移除程序本地化文案（`appTagline`）与应用元数据（`pubspec.yaml`、Windows `Runner.rc`、Web `index.html` / `manifest.json`）中的旧「本地优先 / local-first」标语，统一为纯文本「开源、免费、跨平台的表情包管理器」/「An open-source, free, cross-platform meme manager」，并同步优化引导页在窄屏英文长标语下的高度测算与固定头部防遮挡逻辑
- **引导页字体列表增加 8 dp 垂直间隔（#42）**：首启引导第 1 步「语言与字体」的字体列表相邻项之间增加 8 dp 间隔，提升条目可读性与可点按性
- **设置页 8 套主题色单行均匀排列（#44）**：设置页外观区 8 套预设主题色改为单行 8 等分铺满容器可用宽度，桌面与移动端统一，窄屏下色块自适应缩放且保持列高 ≥ 44 dp
- **引导页全部 4 步整体下移并居中（#46）**：引导页全部 4 步统一消费顶部栏内边距，logo 与主体内容移至顶部标题与「跳过」按钮下方，在剩余高度内垂直居中，小屏下可滚动不溢出

- **Removed local tag management UI and simplified library filtering (#47)**: removed all user-facing tag UI entries (mobile bottom navigation tag tab, desktop sidebar tag navigation and tag group, multi-select tag button and tag picker panel, context menu tag action, tag management page, and onboarding step 4) while preserving the underlying database tag tables, existing data, and WebDAV backup compatibility; simplified the mobile dock to 3 items (Library / Import / Settings with Import centered); converged library filtering on both desktop and mobile to mutually exclusive “All / Favorites only” chips in a dedicated filter row below the toolbar, persisting the selected filter across app restarts
- **Updated main search placeholder to “在线搜索” / “Search online” with online search (#22)**: updated the main library search placeholder across platforms to “在线搜索” (“Search online” in English) and wired online search via doutula.com with silent import, copy and share (see “Added”)
- **Unified brand tagline to “开源、免费、跨平台的表情包管理器”**: replaced the legacy “local-first” tagline across localized UI strings (`appTagline`) and app metadata (`pubspec.yaml`, Windows `Runner.rc`, Web `index.html` / `manifest.json`) with plain-text “开源、免费、跨平台的表情包管理器” / “An open-source, free, cross-platform meme manager”, and updated onboarding height measurement so the longer English tagline stays clear of the top bar on narrow screens
- **8 dp vertical spacing between onboarding font items (#42)**: added 8 dp spacing between adjacent font items on step 1 (“Language & font”) of onboarding for better readability and touch comfort
- **Even single-row layout for the 8 theme colors in Settings (#44)**: the 8 preset accent colors in Settings → Appearance now spread evenly across the container width in a single row on both desktop and mobile, scaling swatches adaptively on narrow screens while keeping column height ≥ 44 dp
- **Lowered and vertically centered onboarding layout across all 4 steps (#46)**: all 4 onboarding steps now clear the top app bar so the logo and main content sit below the title and Skip button, centered in the remaining height and scrollable without overflow on small screens

### 修复 · Fixed

- **表情库主界面动图偶发不自动播放（#43）**：动图可见集改为按网格几何位置重算，应用回到前台、切页返回、滚动、筛选 / 排序变化与窗口尺寸变化后都会自动恢复播放；同屏播放上限仍为 8 张，槽位顺序改为网格顺序
- **移动端分享 GIF 到聊天软件变成静图（#40）**：分享前把动图压进聊天软件的可动规格（最长边 ≤1000px、体积 ≤1 MiB、帧数 ≤200、总时长 ≤10 秒），只发送临时副本，库内原图不改动；规格化失败时回退原图并提示
- **分享图片尺寸偏大（#41）**：静态图超过 1920px 或 3 MiB 时先压缩再发送（带透明保持 PNG，不透明走 JPEG）

- **Animated GIFs on the library screen sometimes did not autoplay (#43)**: the visible set of animated tiles is now recomputed from the grid geometry, so playback recovers automatically after returning to the app, switching pages, scrolling, filter / sort changes and window resizes; the 8 concurrent playback limit is unchanged and slots now follow grid order
- **Sharing a GIF to chat apps turned it into a still image (#40)**: animated images are compressed into chat-app-friendly GIF specs (longest edge ≤1000px, ≤1 MiB, ≤200 frames, ≤10 s) before sharing; only a temporary copy is sent and the library original is never modified, with a fallback to the original plus a notice when normalization fails
- **Shared images were too large (#41)**: still images above 1920px or 3 MiB are compressed before sending (PNG for transparent images, JPEG otherwise)

---

## [0.1.4] - 2026-12-30 · 已发布

### 变更 · Changed

- 版本号调整为 `v0.1.4`

- Version bumped to `v0.1.4`

---

## [0.1.3] - 2026-12-29

### 变更 · Changed

- 版本号调整为 `v0.1.3`

- Version bumped to `v0.1.3`

### 新增 · Added

- **macOS 与 Linux 打包支持（实验性）**：新增 macOS 平台工程，并接入 tag → Release 的 CI 打包（Linux x64 tar.gz 绿色包；macOS universal .dmg，不签名不公证）；产物为实验性支持（未经真机验证），托盘、全局快捷键、剪贴板、开机自启动等桌面能力列为「未验证 / 待补」

- **macOS & Linux packaging (experimental)**: added the macOS platform project and wired Linux/macOS packaging into the tag → Release CI pipeline (Linux x64 tar.gz portable package; macOS universal .dmg, unsigned and unnotarized); artifacts are experimental (not verified on real hardware), with desktop features (tray, global hotkey, clipboard, launch-at-login, etc.) marked as unverified

---

## [0.1.2] - 2026-12-28

### 变更 · Changed

- 版本号调整为 `v0.1.2`（首个正式版）
- README 移除进度、规划与路线图章节，新增主要功能点介绍

- Version bumped to `v0.1.2` (first stable release)
- README drops the progress, planned features and roadmap sections and adds an overview of main features

---

## [0.1.2-beta.1] - 2026-12-27

### 变更 · Changed

- 移动端导入确认弹框改为贴底悬浮卡片（保留左右边距、垂直贴屏底、随内容自适应），移除弹框顶部的拖拽指示条；桌面端保持居中弹窗
- 手机端表情库主界面工具条第二行「最新导入」与「随机一张」同行左右等分铺满屏幕宽度；Pad / 宽屏保持现状
- 版本号调整为 `v0.1.2-beta.1`

- Mobile import confirm dialog becomes a bottom-aligned floating card (keeps side margins, sits at the bottom, sizes to content) and drops the drag handle; desktop keeps the centered dialog
- On phones, the library toolbar's second row (“Latest import” and “Random one”) split the width evenly; tablets / wide screens stay unchanged
- Version bumped to `v0.1.2-beta.1`

---

## [0.1.2-beta.0] - 待发布

### 新增 · Added

- **表情包文件目录（仅桌面）**：设置页「数据」分组可更改表情包文件目录（默认数据目录下 `memes/`）；更改时迁移已有表情包文件，成功后才切换，失败 / 取消保留原目录与原配置；数据目录仍不可修改
- **多选全选**：所有可多选图片的界面（库页网格，双端）新增「全选」，选择当前已加载的全部图片（与桌面 `Ctrl+A` 同口径）
- **移动端隐藏程序后台界面**：Android 设置页「常规」新增开关（默认关），开启前弹框提醒确认已锁定程序后台，二次确认后从系统最近任务列表移除本应用
- **移动端通知定时检测**：常驻通知栏开关开启时定时检测自身通知与服务是否存活，缺失即重建；应用回前台补检
- **非正方形图片不裁切**：图片改为 `BoxFit.contain` 居中完整显示，留边露出斜线纹图片框背景，棋盘格只垫在图片显示矩形下方

- **Meme files directory (desktop only)**: change the meme files directory in Settings → Data (defaults to `memes/` under the data directory); existing files are migrated before switching, and failures/cancellations keep the original directory and setting; the data directory itself stays fixed
- **Select all in multi-select**: every multi-select image surface (library grid, both platforms) gets a “Select all” action for the currently loaded items (same scope as desktop `Ctrl+A`)
- **Android hide-from-recents option**: new switch in Settings → General (off by default); turning it on shows a confirmation dialog reminding you to lock the app in the background, then removes the app from the system recents list
- **Android notification watchdog**: while the persistent notification switch is on, periodically checks the app's own notification and service and recreates them if missing; also checks when the app returns to foreground
- **No cropping for non-square images**: images now render with `BoxFit.contain` centered and fully visible, with the hatched frame showing in the letterbox area and the checkerboard limited to the image rect

### 变更 · Changed

- 桌面端表情库主界面移除「仅收藏」按钮（侧栏「★ 收藏」入口保留）；移动端「仅收藏」移到筛选胶囊「全部」与「未打标签」之间
- 多选操作条改为底部居中悬浮胶囊样式：保留「已选 N 张」，按钮从左到右排列，超出屏幕宽度自动换行
- 移动端移除快捷键设置入口与相关唤起逻辑（桌面端不变）
- 版本号调整为 `v0.1.2-beta.0`

- Desktop library toolbar loses the “Favorites only” button (sidebar “★ Favorites” entry remains); on mobile, “Favorites only” moves into the filter chips between “All” and “Untagged”
- Multi-select action bar becomes a centered floating capsule: keeps “N selected”, lays buttons out left to right and wraps to the next line when the screen width is exceeded
- Mobile removes the hotkey settings entry and related wake logic (desktop unchanged)
- Version bumped to `v0.1.2-beta.0`

---

## [0.1.1-beta.2] - 2026-12-25

首个版本。First release.

### 新增 · Added

- **M1 项目骨架**：Flutter 工程、主题与 8 套预设主题色、drift 数据层、中英本地化、页面框架
- **M2 导入流水线**：目录 / 文件导入、内容哈希去重、缩略图
- **M3 浏览与整理**：网格墙、标签管理（自动随机色、重命名合并、空标签清理）、批量操作、筛选排序
- **M4 取用**：点击即复制到剪贴板、Android 系统分享、Windows 全局快捷面板（`Ctrl+Shift+M`）
- **语言与自定义字体**（M5 提前）：首启语言 / 字体选择、开发者字体加载与缺字回退、设置页切换
- **深色模式与主题色**：浅色 / 深色 / 跟随系统，8 套预设主题色即点即用
- **设置页「检查新版本」**：打开 GitHub Releases 页面，失败轻提示
- **GitHub Actions**：仅 master push 检查（`flutter analyze` + `flutter test`）；推 tag 先测试再自动构建 APK 与 Windows 包并挂到 Releases
- **桌面体验与导入确认弹窗修正**：设置页去页头、单实例（二次启动唤起已有实例）、窗口位置跨重启记忆、关窗固定进托盘、透明图浅色棋盘格、导入确认弹窗改版（去标题与来源、按钮双排、重新选择重开选择器、移动端高度自适应）；版本号 `0.1.1-beta.2`

- *M1 skeleton*: Flutter project, theme with 8 preset accent colors, drift data layer, zh/en localization, page scaffolds
- *M2 import pipeline*: folder/file import, content-hash de-duplication, thumbnails
- *M3 browsing & organizing*: grid gallery, tag management (auto random colors, rename-as-merge, empty-tag cleanup), batch actions, filters and sorting
- *M4 quick access*: click-to-copy, Android system share, Windows quick panel (`Ctrl+Shift+M`)
- *Language & custom fonts* (pulled into M5 early): first-run language/font picker, bundled font loading with fallback, settings switcher
- *Dark mode & accent colors*: light / dark / follow system; 8 preset accent colors
- *Settings “Check for updates”*: opens the GitHub Releases page, with a light failure notice
- *GitHub Actions*: checks on master push only (`flutter analyze` + `flutter test`); tag push runs tests first, then builds the APK and Windows package and attaches them to the Release
- *Desktop UX & import dialog fixes*: settings header removal, single instance, window position memory, close-to-tray, checkerboard backdrop, import confirm dialog rework (no title/source, stacked full-width buttons, reselect reopens the picker, mobile height fits content); version `0.1.1-beta.2`

### 移除 · Removed

- 详情预览、840–1080px 标签滑出面板、Android SAF 目录导入、Windows 拖出文件（设计清理，Q82）
- 设置页「打开目录」占位入口（Q83）
- 需求「库统计与清理」（Q84）
- 5 个临时调试测试文件（Q87）
- 桌面快捷面板（M4）：全局快捷键改为唤起主窗并切到表情库页

- Detail preview, the 840–1080px tag slide-out panel, Android SAF folder import, Windows drag-out (design cleanup, Q82)
- The “Open directory” placeholder entry in Settings (Q83)
- The “library statistics & cleanup” requirement (Q84)
- Five temporary debug test files (Q87)
- The desktop quick panel (M4): the global hotkey now opens the main window on the memes page

### 已知限制 · Known limitations

- Android APK 为 **release 签名**（自有密钥，经 GitHub 机密变量注入），且仅提供 **arm64-v8a** 一份；其它 ABI 后续版本处理
- Windows 交付为 zip 绿色版，暂无安装器
- 手工验收遗留（Q88，不阻塞发布）：Windows M4 冒烟、Android 分享走查、点击即复制真机粘贴（T-CC06）

- The Android APK is **release-signed** (own key, injected via GitHub secrets) and **arm64-v8a only**; other ABIs will follow in later releases
- Windows is shipped as a portable zip, no installer yet
- Manual acceptance items remain open (Q88, not release-blocking): Windows M4 smoke test, Android share walkthrough, real-device paste for click-to-copy (T-CC06)
