# LittleMeme

> 😗开源、免费、跨平台的表情包管理器✨

<p align="center">
  <a href="./README.md"><img alt="简体中文" src="https://img.shields.io/badge/%E7%AE%80%E4%BD%93%E4%B8%AD%E6%96%87-FF7A45?style=for-the-badge"></a>
  <a href="./README.en.md"><img alt="English" src="https://img.shields.io/badge/English-8B949E?style=for-the-badge"></a>
</p>

[![License: GPL-3.0](https://img.shields.io/badge/license-GPL--3.0-FF7A45.svg)](./LICENSE)
![Platform](https://img.shields.io/badge/platform-Windows%20%7C%20Android%20%7C%20macOS%20%7C%20Linux-informational)
![Status](https://img.shields.io/badge/status-early%20development-yellow)

---

## 中文

LittleMeme 帮你把散落在硬盘、下载目录和聊天记录里的表情包集中管理起来：一次导入，用标签整理，需要时随手复制或分享。

当前版本为 `v0.2.0`，可从 [GitHub Releases](https://github.com/namophice/little-meme/releases) 下载。需求与设计文档见 [`docs/design/`](./docs/design/)，变更记录见 [`CHANGELOG.md`](./CHANGELOG.md)。

### 特性

- **本地优先**：所有图片保存在你自己的设备上，不联网也能用
- **批量导入**：从目录（默认递归子目录）或单个文件导入，按内容哈希自动跳过重复
- **标签整理**：以标签为唯一组织维度，多选批量打标签；标签支持颜色、重命名合并、自动清理空标签
- **网格墙浏览**：并集展示 + 交集优先的标签筛选，支持全选与多选操作条；动图可见即播、滑出即停；非正方形图片完整显示不裁切
- **快速取用**
  - 点击网格中的图片即复制到剪贴板（Windows / Android / Linux），轻提示确认
  - Windows：全局快捷键（默认 `Ctrl+Shift+M`）唤起主窗并切到表情库页
  - Android：调用系统分享，直接发送到微信/QQ 等应用
- **在线搜索**：在主界面搜索框按回车 / 搜索键显式提交关键词，接入在线表情包市场分页搜索；单击结果自动去重隐性导入本地库并执行桌面复制或移动分享
- **收藏**：标记常用表情，可从筛选按钮只看收藏
- **深色模式**：浅色 / 深色 / 跟随系统
- **主题色预设**：8 套预设主题色（默认天青 sky），即点即用并持久化
- **语言与自定义字体**：首版提供简体中文 / English；可选择开发者内置字体或系统通用字体，默认使用随包 Noto Sans SC
- **桌面端设置**：开机自启动、表情包文件目录可选、常驻托盘、窗口位置记忆
- **移动端设置**：前台服务常驻通知栏、隐藏后台界面选项

### 平台

| 平台 | 状态 |
| ---- | ---- |
| Windows 10/11 (x64) | 已支持（v0.2.0） |
| Android | 已支持（v0.2.0） |
| macOS (x64 / arm64) | 实验性支持（未经真机验证，欢迎反馈） |
| Linux (x64) | 实验性支持（未经真机验证，欢迎反馈） |
| iOS | 暂不考虑 |

### 下载

`v0.2.0` 是当前版本，各平台产物可从 [GitHub Releases](https://github.com/namophice/little-meme/releases) 下载。

> 注：Android APK 仅提供 arm64-v8a 一份，使用 release 签名。macOS 与 Linux 产物为实验性支持（未经真机验证），首次打开与运行说明见下。

### macOS 与 Linux 说明（实验性支持）

**macOS**：从 Releases 下载 `.dmg`，打开后把 `Little Meme` 拖入 `Applications` 即可。产物未签名、未公证，首次打开可能被 Gatekeeper 拦截：请在访达中右键应用 →「打开」，或在「系统设置 → 隐私与安全性」中点击「仍要打开」。托盘、全局快捷键、剪贴板粘贴、开机自启动等桌面能力尚未在真机验收，欢迎通过 Issue 反馈。

**Linux**：从 Releases 下载 `tar.gz` 绿色包，解压后进入目录，执行 `chmod +x little_meme && ./little_meme` 启动。运行依赖系统库 `libgtk-3-0` 与 `libayatana-appindicator3-1`（多数发行版已内置，缺失时用包管理器安装）。托盘在无 AppIndicator 的桌面环境、Wayland 下的全局快捷键 / 单实例等行为未经真机验证，欢迎反馈。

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
flutter build linux --release        # Linux x64（实验性支持）
flutter build macos --release        # macOS（实验性支持）
```

### 数据存储

| 平台 | 位置 |
| ---- | ---- |
| Windows | `%APPDATA%\LittleMeme\` |
| Android | 应用私有目录 |
| macOS | `~/Library/Application Support/icu.namophice.littlememe/` |
| Linux | `~/.local/share/icu.namophice.littlememe/` |

导入的文件会被复制到数据目录下的 `memes/` 统一管理（桌面端可在设置页更改「表情包文件目录」，默认在数据目录下；数据目录本身不可修改），删除原文件不会影响库内表情。

### 贡献

贡献流程暂未正式开放。贡献规范见 [CONTRIBUTING.md](./CONTRIBUTING.md)；使用问题请到 [Discussions](https://github.com/namophice/little-meme/discussions) 提问；安全问题见 [SECURITY.md](./SECURITY.md)；需求与建议欢迎开 [Issue](https://github.com/namophice/little-meme/issues)。

### 致谢

感谢 **[斗图啦（doutula.com）](https://www.doutula.com)** 提供在线表情包搜索来源与接口支持。

> 说明：LittleMeme 仅接入公开搜索能力用于个人本地收藏与取用，所有搜索结果的图片版权均归原作者及原市场所有。如相关权利人认为展示不当，请联系我们处理。

### 许可证

本项目采用 [GNU General Public License v3.0](./LICENSE) 发布。

Copyright (C) 2026 namophice

---

[English version →](./README.en.md)
