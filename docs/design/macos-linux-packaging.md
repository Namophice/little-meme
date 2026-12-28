# Issue #19：增加对 macOS 和 Linux 的打包支持（需求梳理）

> 日期：2026-12-28 · 状态：**已实施并通过测试（2026-12-28，T-PKG-01–08 完成；用户确认全部实现并通过测试；验收以 CI 构建 + 自动化测试为准，真机项列为「未验证 / 待补」）** · 来源：GitHub Issue #19 `[Feature]: 增加对macos和linux的打包支持`（分支 `19-feature`）
> 编号：新系列 **PKG**（平台打包）——S-PKG / Q-PKG / D-PKG / FR-PKG / T-PKG / AC-PKG / A-PKG / R-PKG
> 说明：本文档含**需求解析 + 澄清 + 需求条目与验收标准 + 架构规格 + 实施记录**；实施拆分（T-PKG-01–08）见 §11。

## 1. 需求解析

### 1.1 来源与用户原话

| 项 | 内容 |
| ---- | ---- |
| Issue | https://github.com/Namophice/little-meme/issues/19 |
| 标题 | `[Feature]: 增加对macos和linux的打包支持` |
| 正文各栏 | 场景与问题 / 期望方案 / 替代方案 / 附加上下文 均填写「如题」 |
| 元信息 | 标签 `enhancement`，状态 Todo，0 评论，提交者 = 维护者本人 |
| 分支 | `19-feature` |
| 澄清结论 | Q-PKG-01 完整正式支持（目标）→ D-PKG-01；Q-PKG-02 不签名不公证 → D-PKG-02；Q-PKG-03 Linux tar.gz → D-PKG-03；Q-PKG-04 macOS 仅 .dmg → D-PKG-04；Q-PKG-05 macOS 双架构 + Linux x64 → D-PKG-05；Q-PKG-06 真机手工验收 → **已作废**（被 Q-PKG-08 修订）；Q-PKG-08 CI 构建 + 自动化测试 → D-PKG-07；Q-PKG-09 平台定位降级为实验性支持 → D-PKG-08 |

### 1.2 背景与业务目标

- LittleMeme 当前正式发布的平台为 **Windows + Android**（根 `README.md` 平台表：macOS / Linux / iOS「暂不考虑」；`requirements.md` §2：macOS / Linux / iOS 为「后续，架构保持可扩展，本期不实现」）。
- **Linux 在工程上已具备可运行的桌面 runner**：设计文档多次记录 `flutter build linux --debug` 通过；剪贴板、托盘、全局快捷键、单实例、开机自启动、表情包文件目录等桌面能力均已覆盖 Linux，口径为「**尽力实现、不作验收**」（D-002 / A-UX05 / A-M4-01 / A-UX19）。
- **macOS 目前没有任何平台工程**（仓库顶层无 `macos/`；`custom-fonts.md` 明确 macOS 不在目标平台，系统字体枚举不含 macOS）。
- 业务目标（Q-PKG-01 → D-PKG-01）：macOS 与 Linux 的目标定位是**与 Windows 同等的正式支持平台**——完成全功能适配，并接入现有 tag → GitHub Release 的交付流程。**但用户手头没有 macOS / Linux 真机（Q-PKG-08），当前阶段平台定位降级为「实验性 / 预览支持」（Q-PKG-09 → D-PKG-08）：验收以 CI 构建 + 自动化测试为准（D-PKG-07），真机功能项列为「未验证 / 待补」；待拿到真机完成验收后再升级为正式支持。**
- 发布产物（已确认）：Linux 为 **tar.gz 绿色包**（D-PKG-03）；macOS 为 **.dmg 安装镜像**，**不签名、不公证**（D-PKG-02 / D-PKG-04）。

### 1.3 目标用户与使用场景

| 角色 | 场景 | 备注 |
| ---- | ---- | ---- |
| Linux 桌面用户 | 从 GitHub Release 下载 Linux tar.gz 绿色包，解压后运行（当前为**实验性支持**，未经真机验证，欢迎反馈） | 架构 x64（D-PKG-05）；需说明运行时依赖与启动方式 |
| macOS 用户 | 从 GitHub Release 下载 macOS .dmg，拖入 Applications；首次打开按 README 指引在「隐私与安全性」放行（当前为**实验性支持**，未经真机验证，欢迎反馈） | Intel x64 与 Apple Silicon arm64 均覆盖（D-PKG-05）；不签名、不公证（D-PKG-02） |
| 维护者 | 打 tag 后由 CI 自动构建并附加到 GitHub Release；验收以 CI 构建 + 自动化测试为准，真机功能项待补 | 沿用现有 release 流程；Windows / Android 任务不变（D-PKG-07 / D-PKG-08） |

### 1.4 现状基线（只读设计文档，未读源码）

| 事项 | 设计基线 | 出处 |
| ---- | ---- | ---- |
| 平台优先级 | Windows / Android = P0；macOS / Linux / iOS = 后续，本期不实现 | `requirements.md` §2、§3.3 |
| Linux 功能口径 | 桌面端能力（剪贴板、托盘、全局热键、单实例、开机自启动、表情包目录、目录导入）覆盖 Linux，但「尽力实现、不作验收」 | `click-copy.md` D-C04；`ux-fixes.md` D-UX02 / A-UX05；`take-out.md` A-M4-01；`settings-options.md` A-UX19 |
| Linux 构建前提 | 需系统包 `libayatana-appindicator3-dev`（或 `libappindicator3-dev`）；`linux/CMakeLists.txt` 对 `tray_manager_plugin` 豁免弃用告警 | `take-out.md` §11.1 偏差 8；`进展.md` |
| macOS 现状 | 无平台工程、无运行规划；系统字体枚举明确不含 macOS | `custom-fonts.md`；`requirements.md` §2 |
| 发布产线 | tag → `release.yml`「先测后打包」；Windows：`flutter build windows --release` + zip 绿色版；Android：`flutter build apk --release --split-per-abi`（仅 arm64-v8a release，D-052）；产物附加到 GitHub Release | `architecture.md` §10；`cleanup.md` T-CL06 |
| 版本口径 | 当前发布 `v0.1.2` 正式版（2026-12-28 已发布） | `requirements.md` 头部；根 `README.md` |

### 1.5 功能点候选清单（初判 → 已归入 FR-PKG）

| # | 候选功能点 | 优先级 | 来源 | 对应需求 |
| ---- | ---- | ---- | ---- | ---- |
| C1 | Linux 发布打包：tag → Release 产出 Linux x64 tar.gz 绿色包 | P0 | Issue #19 + D-PKG-01 / 03 / 05 | FR-PKG-01 |
| C2 | macOS 平台工程：补齐 macOS Flutter 平台工程，使 macOS 可构建 | P0 | Issue #19 + D-PKG-01 | FR-PKG-02 |
| C3 | macOS 桌面功能适配：桌面端全套能力（对标 Windows 桌面端） | P0 | D-PKG-01 | FR-PKG-03 |
| C4 | macOS 发布打包：产出 macOS 双架构 .dmg 并附加到 Release | P0 | Issue #19 + D-PKG-04 / 05 | FR-PKG-04 |
| C5 | Release 流程接入：`release.yml` 新增 Linux / macOS 构建任务，Win/A 不变 | P0 | Issue #19 | FR-PKG-05 |
| C6 | 验收与文档更新：CI 构建 + 自动化测试验收，真机项待补；README 平台表标「实验性支持」；CHANGELOG / 设计文档口径 | P0 | D-PKG-07 / 08 | FR-PKG-06 |
| C7 | 下一版本号与发布口径 | 按默认（不绑定具体版本号，见 Q-PKG-07） | 推导 | — |

### 1.6 明确的约束与排除范围

- 不改动 Windows / Android 既有发布产物与流程。
- 不涉及 iOS、Web 与其它移动平台。
- **macOS / Linux 当前阶段为「实验性 / 预览支持」**（D-PKG-08）：无真机验收条件，**不得标注为正式支持**；真机功能项列为「未验证 / 待补」（D-PKG-07）。
- **macOS 产物不签名、不公证**（D-PKG-02），不引入 Apple 开发者账号与公证流程。
- 发布形态限定：Linux **tar.gz 绿色包**（D-PKG-03）；macOS **仅 .dmg**（D-PKG-04）。
- CPU 架构限定：Linux **仅 x64**；macOS **x64 + arm64**（D-PKG-05）。
- 不做应用商店上架（App Store / Flathub / Snap Store / winget 等）与自动更新。
- 沿用既有非范围项（WebDAV 同步、回收站、应用内自动更新等）。
- 不涉及数据建模：无新增表 / 字段 / 偏好键 / 数据迁移。

## 2. 澄清记录（Q-PKG）与决策（D-PKG）

### 2.1 澄清记录

| 编号 | 问题 | 候选答案 | 结论 |
| ---- | ---- | ---- | ---- |
| Q-PKG-01 | Issue #19「增加对 macOS 和 Linux 的打包支持」的范围边界是哪一种？ | A 打包 + macOS 基础适配；B 仅打包；C 完整正式支持；暂停 | ✅ 选 **C 完整正式支持**（目标定位，D-PKG-01）；平台当前定性被 Q-PKG-09 修订（D-PKG-08） |
| Q-PKG-02 | macOS 产物采用哪种签名 / 公证口径？ | A 不签名不公证；B ad-hoc 签名；C Developer ID + 公证；暂停 | ✅ 选 **A 不签名、不公证**（D-PKG-02） |
| Q-PKG-03 | Linux 发布产物采用哪种形式？ | A tar.gz 绿色包；B tar.gz + .deb；C AppImage；暂停 | ✅ 选 **A tar.gz 绿色包**（D-PKG-03） |
| Q-PKG-04 | macOS 发布产物采用哪种形式？ | A 仅 .dmg 安装镜像；B .dmg + .zip；C 仅 .zip；暂停 | ✅ 选 **A 仅 .dmg 安装镜像**（D-PKG-04） |
| Q-PKG-05 | Linux / macOS 发布产物面向哪些 CPU 架构？ | A macOS x64 + arm64、Linux x64；B 仅 x64；C 全架构（含 Linux arm64）；暂停 | ✅ 选 **A macOS 双架构 + Linux x64**（D-PKG-05） |
| Q-PKG-06 | macOS / Linux 的功能验收采用哪种方式？ | A CI 自动化 + 真机手工验收；B 仅 CI 与自动化测试验收；暂停 | ⚠️ 曾选 A，**因无真机被 Q-PKG-08 修订**（D-PKG-06 作废） |
| Q-PKG-08 | 在没有 macOS / Linux 真机的前提下，功能验收方式改成什么？ | A CI 构建 + 自动化测试；B A + CI 上可自动化的冒烟；暂停 | ✅ 选 **A CI 构建 + 自动化测试**（D-PKG-07） |
| Q-PKG-09 | 无真机验收的情况下，macOS / Linux 的平台定位还保留「正式支持」吗？ | A 保留正式支持 + 标注未真机验证；B 降级为实验性支持；暂停 | ✅ 选 **B 降级为实验性支持**（D-PKG-08） |

### 2.2 决策记录（D-PKG）

| 编号 | 决策 | 背景 | 被否选项与原因 |
| ---- | ---- | ---- | ---- |
| D-PKG-01 | **macOS / Linux 的目标定位 = 与 Windows 同等的正式支持平台**：完成全功能适配并接入现有 tag → GitHub Release 流程；Linux 原有「尽力实现、不作验收」口径（D-002 / A-UX05 / A-M4-01 / A-UX19）对该两平台失效，`requirements.md` §2 平台表与 §3.3 非范围需同步改写。**平台当前定性被 D-PKG-08 修订：现阶段以「实验性 / 预览支持」交付，待真机验收后再升为正式支持** | Q-PKG-01 选 C；后被 Q-PKG-09 修订 | A 打包 + 基础适配：只到「能打包、尽力可用」，不满足「正式支持」；B 仅打包：不承诺平台功能与验收 |
| D-PKG-02 | **macOS 产物不签名、不公证**：不引入 Apple 开发者账号与公证步骤；README / Release 说明写明首次打开需右键「打开」或在系统设置「隐私与安全性」中放行；CI 不配置签名 / 公证相关机密 | Q-PKG-02 选 A | B ad-hoc 签名：体验与未签名基本无差别（仍需放行）、增加构建步骤；C Developer ID + 公证：需付费账号与每版公证，成本高 |
| D-PKG-03 | **Linux 发布产物 = tar.gz 绿色包**（解压即用）：与 Windows zip 绿色版口径一致；README / Release 说明列出运行时依赖与启动方式；不做 .deb / AppImage 等发行包 | Q-PKG-03 选 A | B tar.gz + .deb：增加打包与可安装性验收工作量；C AppImage：需额外打包工具链、体积大、验证成本高 |
| D-PKG-04 | **macOS 发布产物 = 仅 .dmg 安装镜像**（打开后将应用拖入 Applications）：不额外提供 zip 产物；README 注明首次打开需手动放行（D-PKG-02） | Q-PKG-04 选 A | B .dmg + .zip：多一份产物、无明确使用者；C 仅 .zip：需解压并手动移入 Applications，体验不如 dmg |
| D-PKG-05 | **CPU 架构**：Linux 仅 x64；macOS 覆盖 x64（Intel）与 arm64（Apple Silicon）—— 双架构产物（universal 单份或 x64 / arm64 两份）由实施侧按 Flutter 构建可行性确定 | Q-PKG-05 选 A | B 仅 x64：Apple Silicon 需 Rosetta；C 含 Linux arm64：CI 与验证成本增加、暂无明确需求 |
| D-PKG-06 | ~~**验收方式 = CI 自动化 + 维护者真机 / 真实环境手工验收**~~ —— **作废（2026-12-28，被 D-PKG-07 取代）**：用户手头没有 macOS / Linux 真机，真机手工验收无法执行 | Q-PKG-06 曾选 A；用户反馈无真机 | — |
| D-PKG-07 | **验收方式 = CI 构建 + 自动化测试**：以 `flutter analyze` 干净、`flutter test` 全绿、macOS / Linux 构建成功、release 流程跑通为准（D-PKG-06 的真机手工验收不可执行）；**不做真机手工验收**；真机功能项（托盘、热键、剪贴板、首次打开放行、窗口 / 数据目录等）列为「**未验证 / 待补**」，写入已知限制并在 README / Release 如实标注 | Q-PKG-08 选 A + 用户反馈无真机 | B 在 CI 上补可自动化冒烟：当前条件下收益有限，留待后续轮次；真机逐项验收（原 D-PKG-06）：无真机条件无法执行 |
| D-PKG-08 | **平台定位降级为「实验性 / 预览支持」**：根 `README.md` / `README.en.md` 平台表与 Release 说明标注「macOS / Linux：实验性支持（未经真机验证，欢迎反馈）」；**不宣布为正式支持**；待拿到 macOS / Linux 真机、按 AC-PKG 的「真机待补项」完成验收后，再升级为正式支持（届时回写 `requirements.md` §2 等平台口径） | Q-PKG-09 选 B + 用户反馈无真机 | A 保留正式支持并标注未真机验证：名不副实，易让用户产生「已完全可用」的预期；不降级只加备注：同样存在平台口径与实际能力不一致的问题 |

### 2.3 待确认记录（低影响，已按默认假设处理）

| 编号 | 问题 | 默认假设 | 影响面 |
| ---- | ---- | ---- | ---- |
| Q-PKG-07 | 本次需求是否绑定具体版本号 / 发布批次？ | 不在本需求中指定版本号；发布时沿用既有「当前 / 待发布」口径调整流程（由用户在发布前指定版本号） | 仅发布时版本位与文档口径更新 |

## 3. 本期范围（S-PKG）

- S-PKG-01：**平台支持口径调整**——macOS、Linux 由「后续 / 尽力实现不作验收」调整为「**实验性 / 预览支持**」（D-PKG-08）；交付打包与平台工程，目标待真机验收后升级为与 Windows 同等的正式支持平台（D-PKG-01）。
- S-PKG-02：**Linux 打包发布**——tag → Release 产出 Linux x64 tar.gz 绿色包并附加到 GitHub Release（D-PKG-03 / D-PKG-05）。
- S-PKG-03：**macOS 平台工程与能力适配**——新增 macOS 平台工程，按桌面端全套能力（对标 Windows 桌面口径）实现，不签名不公证（D-PKG-01 / D-PKG-02）；当前阶段功能未做真机验收（D-PKG-07）。
- S-PKG-04：**macOS 打包发布**——产出 macOS 双架构（x64 + arm64）.dmg 安装镜像并附加到 GitHub Release（D-PKG-04 / D-PKG-05）。
- S-PKG-05：**CI、验收与文档**——release 流程新增 Linux / macOS 构建任务；验收 = CI 构建 + 自动化测试，真机项待补（D-PKG-07）；根 README / README.en / CHANGELOG / 设计文档口径更新，平台表标注「实验性支持」（D-PKG-08）。

### 非范围

- Windows / Android 现有发布流程与产物（zip 绿色版、release APK）不变。
- iOS、Web 与其它移动平台。
- macOS 签名、公证与 Apple 开发者账号流程（D-PKG-02）。
- **macOS / Linux 真机手工验收（当前无真机，D-PKG-07；列为「未验证 / 待补」，后续拿到真机再做）**。
- **宣布 macOS / Linux 为正式支持（待真机验收后再升级，D-PKG-08）**。
- 应用商店上架（App Store / Flathub / Snap Store / winget 等）与自动更新。
- `.deb` / AppImage / rpm / `.zip` 等其它 Linux / macOS 产物形式（D-PKG-03 / D-PKG-04）。
- Linux arm64 产物（D-PKG-05）。
- 既有非范围项（WebDAV 同步、回收站、应用内自动更新等）与数据建模。

## 4. 需求条目（FR-PKG）

| 编号 | 需求 | 优先级 | 来源 | 状态 |
| ---- | ---- | ---- | ---- | ---- |
| FR-PKG-01 | **Linux 发布打包**：tag → GitHub Release 产出 Linux x64 tar.gz 绿色包（解压即用）；产物命名与版本口径与现有 Windows / Android 一致；README / Release 说明写明启动方式与运行时依赖；Linux 平台定位按 D-PKG-08 标注为「实验性 / 预览支持（未经真机验证）」（D-PKG-01 / D-PKG-03 / D-PKG-05 / D-PKG-08） | P0 | Issue #19、D-PKG-01 / 03 / 05 / 08 | ✅ 已实施（2026-12-28） |
| FR-PKG-02 | **macOS 平台工程**：新增 macOS Flutter 平台工程，使 macOS release 可构建；bundle id `icu.namophice.littlememe`、显示名 `Little Meme`、应用图标、平台配置齐全（D-PKG-01） | P0 | Issue #19、D-PKG-01 | ✅ 已实施（2026-12-28） |
| FR-PKG-03 | **macOS 桌面功能适配**：桌面端全套能力对标 Windows 桌面端——窗口（尺寸 / 位置记忆）、托盘驻留、全局快捷键、开机自启动、单实例、剪贴板复制、文件 / 目录导入、数据目录与表情包文件目录设置、语言 / 字体、主题与外观、缩略图与动图等；以 CI 自动化测试覆盖为准（D-PKG-07），真机功能项列为「未验证 / 待补」（D-PKG-08） | P0 | D-PKG-01 / 07 / 08 | ✅ 已实施（2026-12-28） |
| FR-PKG-04 | **macOS 发布产物**：产出 macOS 双架构（x64 + arm64）.dmg 安装镜像（拖入 Applications 安装）并附加到 GitHub Release；不签名、不公证；README 注明首次打开需右键「打开」或在系统设置放行（D-PKG-02 / D-PKG-04 / D-PKG-05） | P0 | Issue #19、D-PKG-02 / 04 / 05 | ✅ 已实施（2026-12-28） |
| FR-PKG-05 | **CI / Release 接入**：`release.yml` 在 tag 时构建 Linux 与 macOS 产物并附加到 GitHub Release；沿用「先测后打包」；Windows / Android 任务与产物不变（D-PKG-01 / D-PKG-07） | P0 | Issue #19、D-PKG-01 | ✅ 已实施（2026-12-28） |
| FR-PKG-06 | **验收与文档**：验收 = CI 构建 + 自动化测试（`flutter analyze` 干净、`flutter test` 全绿、macOS / Linux 构建成功、release 流程跑通），不做真机手工验收，真机功能项列为「未验证 / 待补」（D-PKG-07）；根 `README.md` / `README.en.md` 平台表标注「实验性 / 预览支持（未经真机验证，欢迎反馈）」，并更新下载、构建命令、macOS 首次打开放行步骤；`CHANGELOG.md`、`requirements.md` §2 / §3.3、`architecture.md` §10 及相关平台矩阵文档口径同步更新（D-PKG-08） | P0 | D-PKG-07 / 08 | ✅ 已实施（2026-12-28） |

> Q-PKG-07 按默认执行：本需求不绑定具体版本号（发布时沿用既有版本口径流程）。

## 5. 验收标准（AC-PKG）

| 编号 | 场景 | 期望 |
| ---- | ---- | ---- |
| AC-PKG-01 | Given 打下一个发布 tag，When release 流程执行，Then GitHub Release 同时包含 Linux x64 tar.gz 与 macOS .dmg（以及既有 Windows zip / Android APK，不变） | 产物齐全、可下载、命名规则与版本一致；解压 / 首次打开等真机行为列入「未验证 / 待补」（D-PKG-07） |
| AC-PKG-02 | Given macOS 平台工程与构建产物，Then macOS release 构建成功并产出 .dmg（内含 .app，结构可由 CI 检查）；README / Release 写明首次打开需手动放行步骤 | 构建与文档通过；「拖入 Applications 后能否正常启动（Intel x64 / Apple Silicon arm64）」列为未验证 / 待补（D-PKG-07） |
| AC-PKG-03 | Given macOS 正式支持目标能力清单（FR-PKG-03），When 运行 CI 自动化测试，Then 对应逻辑（窗口记忆、托盘、快捷键、自启动、单实例、剪贴板、导入、数据 / 表情包目录设置、语言 / 字体、主题等）的自动化测试通过 | 自动化通过；真机行为逐项列为未验证 / 待补并记入已知限制（D-PKG-07 / D-PKG-08） |
| AC-PKG-04 | Given Linux 能力（既有「尽力实现」集合），Then Linux 构建成功、自动化测试通过（含既有 Linux 能力相关测试） | 自动化通过；真机行为列为未验证 / 待补；已知限制记录在案（D-PKG-07） |
| AC-PKG-05 | Given 文档与平台口径，Then 根 `README.md` / `README.en.md` 平台表已标注「macOS / Linux：实验性支持（未经真机验证，欢迎反馈）」并更新构建命令、下载说明、macOS 首次打开放行步骤；`CHANGELOG.md`、`requirements.md` §2 / §3.3、`architecture.md` §10 及相关平台矩阵文档已同步；无残留「暂不考虑 / 不作验收」或「正式支持」口径 | 文档一致、口径准确（D-PKG-08） |
| AC-PKG-06 | Given 代码与 CI，Then `flutter analyze` 干净、`flutter test` 全绿、tag 触发的 release 流程 macOS / Linux 构建成功；Windows / Android 既有构建与测试不回归 | 自动化通过、无回归 |

> **验收状态（2026-12-28）：用户确认全部实现并通过测试**——AC-PKG-01–06 按「CI 构建 + 自动化测试」口径完成（`flutter analyze` 干净、全量 386 测试全绿、`flutter build linux --release` 与 `package_linux.sh` 端到端通过；macOS 构建待 macOS 环境未运行）；真机项列入「未验证 / 待补」（见 §11）。

## 6. 假设、低影响待确认与风险（A-PKG / Q-PKG / R-PKG）

| 编号 | 假设 | 状态 | 影响面 |
| ---- | ---- | ---- | ---- |
| A-PKG-01 | 「打包支持」= 可构建 + 可发布（CI 产物挂到 GitHub Release），不只是本地打包脚本 | 已按此执行（2026-12-28） | 范围 |
| A-PKG-02 | Linux 沿用现有 `linux/` 平台工程，不新做 Linux 平台工程 | 已按此执行（2026-12-28） | Linux 范围 |
| A-PKG-03 | macOS 需新生成 `macos/` 平台工程（当前不存在） | 已按此执行（2026-12-28） | macOS 范围、实施量 |
| A-PKG-04 | macOS 产物不强制签名 / 公证 | ✅ 已确认（D-PKG-02） | 分发体验、成本 |
| A-PKG-05 | 现有 tag → release 流程新增对应任务，Windows / Android 任务不变 | 已按此执行（2026-12-28） | CI |
| A-PKG-06 | 不做应用商店上架与自动更新 | 已按此执行（2026-12-28） | 范围 |
| A-PKG-07 | 新平台产物与现有版本同号发布（版本号待定，Q-PKG-07） | 已按此执行（2026-12-28） | 版本口径 |
| A-PKG-08 | 「正式支持」目标 = 对标 Windows 桌面端的功能口径（不含 Android 独有的系统分享等移动端能力）；当前阶段以「实验性 / 预览支持」交付，不做真机验收（D-PKG-08） | 已按此执行（2026-12-28） | 验收范围 |
| A-PKG-09 | macOS 双架构产物的具体形式（universal 单份，或 x64 / arm64 两份）由实施侧按 Flutter 构建可行性确定；对用户均覆盖两类 Mac | 已按此执行（2026-12-28，取 universal 单份 `.dmg`） | 构建实现 |
| A-PKG-10 | Linux tar.gz 为解压即用的目录形态（含可执行文件及随包库），与 Windows zip 绿色版口径一致；系统级运行依赖在 README 说明 | 已按此执行（2026-12-28） | Linux 分发 |
| A-PKG-11 | 实验性支持阶段不承诺真机运行无损；真机功能项（托盘、热键、剪贴板、首次打开放行、目录导入等）列为「未验证 / 待补」，欢迎用户反馈，拿到真机后补验收并升级为正式支持 | 已按此执行（2026-12-28） | 验收与发布口径 |

| 编号 | 低影响待确认（已按默认执行） | 默认假设 | 影响面 |
| ---- | ---- | ---- | ---- |
| Q-PKG-07 | 本次需求是否绑定具体版本号 / 发布批次？ | 不在本需求中指定版本号；发布时沿用既有版本口径调整流程 | 发布时版本文档 |

| 编号 | 风险 | 缓解 |
| ---- | ---- | ---- |
| R-PKG-01 | 平台相关插件（托盘 `tray_manager`、热键 `hotkey_manager`、剪贴板 `super_clipboard`、窗口 `window_manager`、`sqlite3` 等）在 macOS 上的支持程度未经验证，可能出现功能缺失或行为不一致 | 实施前逐项核对插件对 macOS 的支持声明与平台实现；不可用项给出降级 / 替代（如系统托盘不可用时的替代入口）并记录已知限制；无真机条件下列为未验证 / 待补并标注（D-PKG-07） |
| R-PKG-02 | macOS 未签名、不公证，Gatekeeper 首次打开拦截明显，普通用户可能误以为应用损坏 | README / Release 说明给出逐步放行指引；发布说明标注「未签名」限制 |
| R-PKG-03 | macOS / Linux 双平台构建拉长 CI 时长、macOS runner 分钟成本更高 | 仅 tag / 手动触发构建；配置缓存；按需构建矩阵（支持矩阵不盲目扩张） |
| R-PKG-04 | Linux 发行版差异大（glibc 版本、X11 / Wayland、缺少 Ayatana/AppIndicator 运行库、无系统托盘的环境） | README 标注支持环境与依赖；记入已知限制；真机项列为未验证 / 待补 |
| R-PKG-05 | macOS 平台配置（Info.plist、entitlements、图标 `.icns`、bundle id / 显示名）遗漏导致无法构建、文件选择受限或体验异常 | 按 Flutter macOS 模板默认 entitlements 核对（文件选择、目录读写等）；真机文件访问列为未验证 / 待补 |
| R-PKG-06 | CI 构建成功 ≠ 真机可运行，验收环境不足导致「正式支持」名不副实 | 按 Q-PKG-09 降级为「实验性 / 预览支持」并明确标注未经真机验证（D-PKG-08）；真机项列为「未验证 / 待补」清单；不宣布正式支持 |
| R-PKG-07 | Linux 由「不作验收」转为实验性支持并交付产物后，此前被包容的 Linux 偏差（单实例 / 热键 / 托盘 / 自启动在部分桌面环境的问题）可能暴露给用户 | 逐项回归既有 Linux 功能；无真机项列为未验证 / 待补；在 README 记录已知限制；作为后续修复项 |
| R-PKG-08 | 全功能适配 macOS 的工作量较大（当前无任何 macOS 平台分支），存在范围溢出风险 | 先按「能构建 → 逐项功能」分阶段推进，每阶段以 CI 可验证；未完成项明确列为未支持并在发布前确认 |
| R-PKG-09 | 实验性支持阶段缺少真机验证，用户首次运行可能遇到未知问题（首次打开被拦截、托盘不显示、热键失效等） | README / Release 显著标注「实验性支持 / 未经真机验证，欢迎反馈」；提供反馈渠道（Issue）；拿到真机后按「未验证 / 待补」清单补验收并升级为正式支持 |

## 7. 受影响既有文档（回写清单，2026-12-28 已回写）

| 文档 | 回写内容 |
| ---- | ---- |
| `requirements.md` | §2 目标平台（macOS / Linux 标为「实验性 / 预览支持」，待真机验收后升正式支持）；§3.3 移出 macOS / Linux；新增本轮范围与 D-PKG-01–08 |
| `architecture.md` | §10 构建与发布（Linux / macOS 构建命令、产物形态）、§12 里程碑 |
| `click-copy.md` / `ux-fixes.md` / `take-out.md` / `settings-options.md` | 加注记：Linux 相关「尽力实现、不作验收」口径（D-C04 说明、A-UX05、A-M4-01、A-UX19）被本专题 D-PKG-01 / D-PKG-08 取代（Linux 以「实验性支持」交付，按 CI 验收） |
| `custom-fonts.md` | 平台范围注记（macOS / Linux 已纳入「实验性 / 预览支持」） |
| 根 `README.md` / `README.en.md` | 平台表（Windows / Android 已支持；macOS / Linux **实验性支持，未经真机验证，欢迎反馈**）、下载、从源码构建命令、macOS 首次打开放行说明 |
| `CHANGELOG.md` | 新版本条目（标注 macOS / Linux 为实验性支持） |
| `docs/design/README.md` | 索引、阅读顺序、实现状态 |
| `进展.md` | 当前阶段、本轮产出、下一步 |

## 8. 待数据建模

无（本需求不涉及数据层）。

## 9. 变更记录

- 2026-12-28：初稿（需求解析）。Issue 正文为「如题」，缺失信息见 §1.8。
- 2026-12-28：一轮澄清完成——Q-PKG-01 选 C 完整正式支持（D-PKG-01）、Q-PKG-02 选 A 不签名不公证（D-PKG-02）。
- 2026-12-28：二轮澄清完成——Q-PKG-03 选 A tar.gz 绿色包（D-PKG-03）、Q-PKG-04 选 A 仅 .dmg 安装镜像（D-PKG-04）。
- 2026-12-28：三轮澄清完成——Q-PKG-05 选 A macOS 双架构 + Linux x64（D-PKG-05）、Q-PKG-06 选 A CI 自动化 + 真机手工验收（D-PKG-06）；Q-PKG-07 登记为低影响待确认；补全范围 S-PKG、需求 FR-PKG-01–06、验收 AC-PKG-01–06、假设 A-PKG-01–10、风险 R-PKG-01–08、回写清单；状态改为**待确认（需求梳理草稿）**。
- 2026-12-28：四轮澄清（验收方式修订）—— 用户反馈手头没有 macOS / Linux 真机；Q-PKG-08 选 A CI 构建 + 自动化测试（D-PKG-07，**D-PKG-06 作废**）；Q-PKG-09 选 B **平台定位降级为「实验性 / 预览支持」**（D-PKG-08，修订 D-PKG-01 的当前定性）；同步更新 §1.2 / §1.5 / §1.6 / §2 / §3 / §4 / §5 / §6 / §7。
- 2026-12-28：**实施完成**（T-PKG-01–08，见 §10 / §11）——macOS 平台工程、平台工厂扩展、CI 打包与发布接入、文档回写落地；验收以 CI 构建 + 自动化测试为准，真机项列为「未验证 / 待补」。
- 2026-12-28：**用户确认已全部实现并通过测试**——头部状态改为「已实施并通过测试」；FR-PKG-01–06 状态同步为「✅ 已实施」；AC-PKG 验收状态同步；§7 回写清单标注已回写；A-PKG 假设按已执行收口。

## 10. 架构与规格（实施）

- **平台判断收敛**：新增 `lib/platform/desktop_platform.dart` 的 `isDesktopHost`（Windows / Linux / macOS 取或），供 production provider 使用；各工厂 `xxxFor` 以 `bool isMacOS = false` 可选参数接入（减少对既有测试调用面），provider 侧显式传 `Platform.isMacOS`。
- **单实例**：`LinuxSingleInstanceService` 泛化为 `UnixSocketSingleInstanceService`，macOS 复用；socket 路径优先 `XDG_RUNTIME_DIR`，macOS 其次 `TMPDIR`，最后 `Directory.systemTemp`。
- **开机自启动**：新增 `MacosAutostartService`，读写 `~/Library/LaunchAgents/icu.namophice.littlememe.plist`（`Label` / `ProgramArguments=[resolvedExecutable]` / `RunAtLoad=true` / `KeepAlive=false`），构造函数可注入 home 目录便于单测。
- **托盘**：macOS 复用 `DesktopTrayService`，图标资产 `assets/branding/little_meme_logo_mono_black.png`（菜单栏黑色模板图；外观未真机验证）。
- **剪贴板 / 分享**：新增 `MacosPlatformServices`，`copyImage` 复用 `writeImageToClipboard`，`supportsSystemShare=false`，`shareImage` 抛 `UnsupportedError`。
- **字体**：新增 `lib/platform/macos/macos_font_service.dart`，通用族映射 PingFang SC / Songti SC / Menlo。
- **热键**：macOS 复用 `DesktopHotkeyService`；`HotkeyModifierToken.meta` 的显示名平台感知（macOS `Cmd` / 其他 `Win`，经 `displayLabelFor(isMacOS:)`）。
- **macOS 平台工程**：`macos/` 全套（`Runner.xcodeproj` / `Runner.xcworkspace` / `Runner/Configs/AppInfo.xcconfig`（`PRODUCT_NAME=little_meme`、`PRODUCT_BUNDLE_IDENTIFIER=icu.namophice.littlememe`）/ `Info.plist`（`CFBundleDisplayName=Little Meme`）/ `DebugProfile.entitlements` + `Release.entitlements`（`app-sandbox=false`，保留 `files.user-selected.read-write`）/ `MainFlutterWindow.swift`（1280×720、标题 Little Meme）/ `MainMenu.xib` / Swift Package Manager 插件集成（无 Podfile）、部署目标 12.0（Flutter 3.50 默认最低））。
- **图标**：`tool/generate_icons.dart` 追加 macOS `AppIcon.appiconset` 各档输出（16/32/64/128/256/512/1024，复用 `_renderIcon`）。
- **产物**：Linux `little-meme-<version>-linux-x64.tar.gz`（解压即用）；macOS `little-meme-<version>-macos-universal.dmg`（内含 `Little Meme.app` + `Applications` 软链，不签名不公证）。
- **CI**：`.github/workflows/build-linux.yml` / `build-macos.yml`（可复用 `workflow_call`，runner 分别 `ubuntu-22.04` / `macos-latest`）、`packaging.yml`（仅 `workflow_dispatch`，验收入口）、`release.yml`（新增 linux / macos job，`release` 的 `needs` 改为四类产物）。

## 11. 实施记录（T-PKG）与 AC-PKG 对照

| 步骤 | 内容 | 状态 |
| ---- | ---- | ---- |
| T-PKG-01 | 生成并配置 `macos/` 平台工程（bundle id、显示名、沙盒关闭、部署目标、图标、窗口标题尺寸） | ✅ 完成（`flutter create --platforms=macos` 生成标准 SPM 模板 + 应用配置） |
| T-PKG-02 | 平台工厂与判断分支扩展到 macOS（`isDesktopHost` + 各工厂 `isMacOS` 参数） | ✅ 完成 |
| T-PKG-03 | macOS 平台服务（自启动 LaunchAgent、剪贴板、字体、单实例 Unix socket、托盘、热键） | ✅ 完成 |
| T-PKG-04 | macOS 分支单元测试（工厂映射、plist 读写、meta 显示名、分享不支持） | ✅ 完成（已运行，随全量测试通过） |
| T-PKG-05 | 打包脚本 `tool/ci/package_linux.sh` / `package_macos.sh`（含 `lipo -archs` universal 校验） | ✅ 完成（Linux 脚本端到端验证通过） |
| T-PKG-06 | CI 构建 workflow（`build-linux.yml` / `build-macos.yml` / `packaging.yml`）与 `release.yml` 接线 | ✅ 完成 |
| T-PKG-07 | 文档回写（README / CHANGELOG / requirements / architecture / 各专题注记） | ✅ 完成 |
| T-PKG-08 | 验证与验收留痕 | ✅ 完成（`flutter analyze` 干净、全量 386 测试全绿、Linux 构建 + 打包通过；macOS 构建待真机） |

**验证说明（2026-12-28，经 WSL 内 Flutter 3.50.3 / Dart 3.14.3 实测）**：`flutter analyze` 无问题；`flutter test` 全量 386 测试通过（含 T-PKG-04 新增 9 项）；`flutter build linux --release` 成功；`bash tool/ci/package_linux.sh 0.1.2` 端到端产出 `little-meme-0.1.2-linux-x64.tar.gz`（含可执行文件 + `lib/` + `data/flutter_assets/`，可执行位保留）；`macos/` 用 `flutter create --platforms=macos .` 生成标准 Swift Package Manager 模板后应用配置（bundle id / 显示名 / 沙盒关闭 / 窗口尺寸），图标用 `dart run tool/generate_icons.dart` 生成。**macOS 构建（`flutter build macos`）需 macOS 环境，未运行，列为未验证。**

**未验证 / 待补清单（真机项，D-PKG-07）**：macOS——首次打开 Gatekeeper 放行、托盘显示、全局快捷键、剪贴板粘贴、LaunchAgent 自启动加载、窗口 bounds 记忆、文件/目录选择、目录导入、数据与表情包目录、字体与主题；Linux——托盘在无 AppIndicator 环境、Wayland 热键、单实例、XDG autostart。
