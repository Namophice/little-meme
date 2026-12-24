# LittleMeme

> 一个本地优先的开源表情包管理器 · A local-first, open-source meme manager

[![License: GPL-3.0](https://img.shields.io/badge/license-GPL--3.0-FF7A45.svg)](./LICENSE)
![Platform](https://img.shields.io/badge/platform-Windows%20%7C%20Android-informational)
![Status](https://img.shields.io/badge/status-early%20development-yellow)

---

## 中文

LittleMeme 帮你把散落在硬盘、下载目录和聊天记录里的表情包集中管理起来：一次导入，用标签整理，需要时随手复制或分享。

M1–M4 已完成：导入、标签整理、网格浏览与取用（复制 / 分享 / 快捷键唤起）均已可用；当前正在做 v0.1.1-beta.1 发布收尾，首个版本即将通过 [GitHub Releases](https://github.com/namophice/little-meme/releases) 提供。需求与设计文档见 [`docs/design/`](./docs/design/)，变更记录见 [`CHANGELOG.md`](./CHANGELOG.md)。

### 开发进度

- [x] M1 项目骨架：Flutter 工程、主题、数据层、本地化、页面框架
- [x] 语言与字体（M5 提前）：首启语言/字体选择、开发者字体加载与缺字回退、设置页切换
- [x] 视觉迭代：`prism_ui` 外观重构、8 套预设主题色、桌面分组侧栏 / 移动 dock、二次元 Logo
- [x] M2 导入流水线：目录 / 文件导入、哈希去重、缩略图（已实施；Windows 导入冒烟 2026-12-17 通过）
- [x] 点击即复制（优先）：网格单击 / 点按复制原图到剪贴板、移除库页顶栏导入按钮（`docs/design/click-copy.md`，已实施；T-CC06 真机粘贴暂未测）
- [x] M3 浏览与整理：网格墙、标签管理、批量操作、筛选排序（已实施 2026-12-15）
- [x] M4 取用：Android 分享、Windows 快捷面板（已实施 2026-12-15；双端浅 / 深目检通过，Windows M4 冒烟与 Android 分享走查暂未测；快捷面板已于 2026-12-17 移除，改快捷键唤起主窗）
- [x] 桌面体验与导入确认弹窗修正：设置页去页头、单实例、快捷面板移除改快捷键唤起主窗、窗口记忆、关窗固定托盘、棋盘格、导入确认弹窗改版、版本号 v0.1.1-beta.0（已实施 2026-12-17，`docs/design/ux-fixes.md`、`import-confirm.md`）
- [ ] M5 收尾：设置、日志、打包与发布（进行中：v0.1.1-beta.1 发布收尾）

### 特性（规划）

- **本地优先**：所有图片保存在你自己的设备上，不联网也能用
- **批量导入**：从目录（默认递归子目录）或单个文件导入，按内容哈希自动跳过重复
- **标签整理**：以标签为唯一组织维度，多选批量打标签；标签支持颜色、重命名合并、自动清理空标签
- **网格墙浏览**：并集展示 + 交集优先的标签筛选，动图可见即播、滑出即停
- **快速取用**
  - 点击网格中的图片即复制到剪贴板（Windows / Android / Linux），轻提示确认
  - Windows：全局快捷键（默认 `Ctrl+Shift+M`）唤起主窗并切到表情库页
  - Android：调用系统分享，直接发送到微信/QQ 等应用
- **收藏与置顶**：常用表情优先展示
- **深色模式**：浅色 / 深色 / 跟随系统
- **主题色预设**：8 套预设主题色（默认天青 sky），即点即用并持久化
- **语言与自定义字体**：首版提供简体中文 / English；可选择开发者内置字体或系统通用字体，默认使用随包 Noto Sans SC

### 平台

| 平台 | 状态 |
| ---- | ---- |
| Windows 10/11 (x64) | 规划中 |
| Android | 规划中 |
| macOS / Linux / iOS | 暂不考虑 |

### 下载

尚未发布。首个版本将通过 [GitHub Releases](https://github.com/namophice/little-meme/releases) 提供 Windows 包与 Android APK。

> 注：Android APK 仅提供 arm64-v8a 一份（首版为 debug 签名）。

### 技术栈

Flutter（Windows + Android 单代码库，UI 基于 `prism_ui`，`material_ui` 仅用于生成代码兼容） · SQLite（drift + sqlite3 3.x） · Riverpod

### 从源码构建

```bash
# 需要 Flutter stable 与对应平台工具链
flutter pub get

# 修改数据库表或 ARB 文案后重新生成代码
flutter gen-l10n
dart run build_runner build

flutter run -d windows   # 或 flutter run -d android
flutter test             # 运行单元与界面测试
```

构建发布产物：

```bash
flutter build windows --release
flutter build apk --release --split-per-abi
```

### 数据存储

| 平台 | 位置 |
| ---- | ---- |
| Windows | `%APPDATA%\LittleMeme\` |
| Android | 应用私有目录 |

导入的文件会被复制到上述目录统一管理，删除原文件不会影响库内表情。

### 路线图

| 阶段 | 内容 |
| ---- | ---- |
| v0.1 | 导入、标签管理、网格浏览、复制/分享、快捷面板、语言与自定义字体 |
| 后续 | WebDAV 多端同步、更多语言、系统字体全量枚举、更多平台 |

### 贡献

项目处于 v0.1.1-beta.1 发布收尾阶段，贡献流程暂未正式开放。贡献规范见 [CONTRIBUTING.md](./CONTRIBUTING.md)；使用问题请到 [Discussions](https://github.com/namophice/little-meme/discussions) 提问；安全问题见 [SECURITY.md](./SECURITY.md)；需求与建议欢迎开 [Issue](https://github.com/namophice/little-meme/issues)。

### 许可证

本项目采用 [GNU General Public License v3.0](./LICENSE) 发布。

Copyright (C) 2026 namophice

---

## English

LittleMeme keeps your memes in one place: import them once, organize them with tags, and grab them whenever you need them.

**Status: M1–M4 are complete — import, tag organizing, grid browsing and quick access (copy / share / hotkey) all work today; v0.1.1-beta.1 release wrap-up is in progress and the first build will ship via [GitHub Releases](https://github.com/namophice/little-meme/releases) soon.** See [`docs/design/`](./docs/design/) for requirements and design docs (written in Chinese), and [`CHANGELOG.md`](./CHANGELOG.md) for the change log.

### Progress

- [x] M1 Skeleton: Flutter project, theme, data layer, localization, page scaffolds
- [x] Language & custom fonts (M5, early): first-run language/font picker, bundled font loading with fallback, settings switcher
- [x] M2 Import pipeline: folder/file import, hash de-duplication, thumbnails (implemented; Windows import smoke test passed 2026-12-17)
- [x] M3 Browsing and organizing: grid, tag management, batch actions, filters (implemented 2026-12-15)
- [x] M4 Quick access: clipboard copy, Android share, Windows quick panel (implemented 2026-12-15; Windows M4 smoke test and Android share walkthrough not yet run; the quick panel was removed 2026-12-17 in favor of the hotkey opening the main window)
- [x] Desktop UX & import dialog fixes: settings header removal, single instance, hotkey opening the main window, window position memory, close-to-tray, checkerboard backdrop, import confirm dialog rework, version v0.1.1-beta.0 (implemented 2026-12-17, see `docs/design/ux-fixes.md` and `import-confirm.md`)
- [ ] M5 Wrap-up: settings, logging, packaging and release (in progress: v0.1.1-beta.1 release wrap-up)

### Planned features

- **Local-first**: your images stay on your device; no network required
- **Bulk import**: import from a folder (recursive by default) or individual files; duplicates are skipped by content hash
- **Tag-based organization**: multiple tags per meme, batch tagging, tag colors, rename-as-merge, automatic cleanup of unused tags
- **Grid gallery**: tag filtering with union results and intersection-first ordering; animated images play only while visible
- **Quick access**
  - Windows: global hotkey (`Ctrl+Shift+M` by default) opens the main window on the memes page
  - Android: share to other apps via the system share sheet
- **Favorites**: pin frequently used memes
- **Dark mode**: light / dark / follow system
- **Language & custom fonts**: Simplified Chinese / English; choose developer-bundled fonts or generic system families, with bundled Noto Sans SC as the default

### Platforms

| Platform | Status |
| ---- | ---- |
| Windows 10/11 (x64) | Planned |
| Android | Planned |
| macOS / Linux / iOS | Not planned |

### Download

No release yet. The first version will be published on [GitHub Releases](https://github.com/namophice/little-meme/releases) as a Windows package and an Android APK.

> Note: the Android APK is arm64-v8a only (debug-signed for the first release).

### Tech stack

Flutter (single codebase for Windows + Android, Material 3 via `material_ui`) · SQLite (drift + sqlite3 3.x) · Riverpod

### Build from source

```bash
# Requires Flutter stable and the platform toolchains
flutter pub get

# Regenerate code after changing database tables or ARB strings
flutter gen-l10n
dart run build_runner build

flutter run -d windows   # or: flutter run -d android
flutter test             # unit and widget tests
```

Release builds:

```bash
flutter build windows --release
flutter build apk --release --split-per-abi
```

### Data location

| Platform | Location |
| ---- | ---- |
| Windows | `%APPDATA%\LittleMeme\` |
| Android | App-private storage |

Imported files are copied into the app directory, so deleting the originals does not affect your library.

### Roadmap

| Milestone | Scope |
| ---- | ---- |
| v0.1 | Import, tag management, grid browsing, copy/share, quick panel, language & custom fonts |
| Later | WebDAV sync, more languages, full system font enumeration, more platforms |

### Contributing

Little Meme is in v0.1.1-beta.1 release wrap-up; the contribution window is not officially open yet. See [CONTRIBUTING.md](./CONTRIBUTING.md) for the process, ask usage questions in [Discussions](https://github.com/namophice/little-meme/discussions), report security issues via [SECURITY.md](./SECURITY.md), and open an [issue](https://github.com/namophice/little-meme/issues) with ideas or feature requests.

### License

Licensed under the [GNU General Public License v3.0](./LICENSE).

Copyright (C) 2026 namophice
