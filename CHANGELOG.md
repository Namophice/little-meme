# Changelog

本文件记录 LittleMeme 的重要变更。格式参考 [Keep a Changelog](https://keepachangelog.com/)。

All notable changes to LittleMeme are documented here. Format based on [Keep a Changelog](https://keepachangelog.com/).

---

## [0.1.1-beta.2] - 待发布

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
