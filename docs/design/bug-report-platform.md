# Bug 报告表单补充 macOS / Linux 平台选项（需求梳理）

> 日期：2026-12-30 · 状态：**已实施（2026-12-30，T-BRP-01–02 完成，见 §10；与 v0.2.0 批次 #38 下的 #43 / #40 / #41 修复**同批实施于分支 `38-feature`**，见 §10.1）** · 来源：用户口述「BugReport模板中平台选择框架上mac和linux」（2026-12-30 会话）
> 编号：新系列 **BRP**（bug report platform，Bug 报告表单平台选项）—— A-BRP / Q-BRP / D-BRP / FR-BRP / AC-BRP / T-BRP / R-BRP
> 关联：`github-collab.md`（§4.1 表单规格，本次变更回写）、`macos-linux-packaging.md`（平台口径与产物形态，D-PKG-05 / D-PKG-08）
> 说明：简短变更专题，含 §1 需求解析、§2 澄清与决策、§3 范围、§4 需求条目、§5 验收标准、§6 假设与风险、§7 回写清单、§8 待数据建模、§9 实施拆分、§10 变更记录。

## 1. 需求解析

### 1.1 来源与用户原话

| 项 | 内容 |
| ---- | ---- |
| 来源 | 用户口述（本会话，2026-12-30） |
| 原话 | 「BugReport模板中平台选择框架上mac和linux」 |
| 指向文件 | `.github/ISSUE_TEMPLATE/bug_report.yml`（GitHub Issue Form 的「平台 / Platform」下拉字段） |

### 1.2 背景与现状基线（只读设计文档与模板文件；未读源码）

- 现状：`bug_report.yml` 的 `platform` 下拉字段只有 3 项——`Windows 10/11 (x64)`、`Android (arm64-v8a)`、`其他 / Other`，必填。
- macOS / Linux 已随 Issue #19 交付（`macos-linux-packaging.md`，已实施）：平台定位为**实验性 / 预览支持**（D-PKG-08），产物形态为 macOS 双架构（x64 + arm64）universal `.dmg`、Linux x64 tar.gz（D-PKG-04 / D-PKG-05）。
- `github-collab.md` §4.1 的字段规格仍写着「平台（dropdown：Windows 10/11 x64 / Android arm64-v8a / 其他）」，与已交付平台不一致。
- 表单「日志与截图」字段只写 Windows / Android 的日志位置说明。

### 1.3 功能点候选清单

| # | 候选功能点 | 优先级 | 来源 |
| ---- | ---- | ---- | ---- |
| C1 | Bug 报告表单「平台」下拉新增 macOS 与 Linux 选项 | P0 | 用户原话 |
| C2 | 新增选项的文字口径（是否带架构 / 是否标注实验性） | P0 | 由 C1 引出，需澄清 |
| C3 | 「日志与截图」字段是否同步补 macOS / Linux 日志位置说明 | 低影响 | 由 C1 引出，需澄清 |

### 1.4 约束与排除范围

- 只改 `.github/ISSUE_TEMPLATE/bug_report.yml` 的平台字段；不动 `feature_request.yml`、`config.yml`、PR 模板与其他 GitHub 协作文档。
- 不写业务代码，不改应用源码。

### 1.5 缺失信息（待澄清）

1. 选项文字写法：带架构（`macOS (arm64 / x64)` / `Linux (x64)`）、纯平台名、或标注实验性（Q-BRP-01）。
2. 日志位置说明是否本轮同步补 macOS / Linux（Q-BRP-02）。

## 2. 澄清记录（Q-BRP）与决策（D-BRP）

### 2.1 澄清记录

| 编号 | 问题 | 候选答案 | 结论 |
| ---- | ---- | ---- | ---- |
| Q-BRP-01 | 平台下拉新增 macOS / Linux 时，选项文字采用哪种写法？ | A 带架构：`macOS (arm64 / x64)`、`Linux (x64)`（与 D-PKG-05 打包口径一致）；B 纯平台名 `macOS` / `Linux`；C 标注实验性（如 `macOS（实验性支持）`）；**暂停** | ✅ 选 **A 带架构**（2026-12-30，→ D-BRP-01） |
| Q-BRP-02 | 「日志与截图」字段目前只写 Windows / Android 的日志位置，本轮是否同步补 macOS / Linux？ | A 暂不动，本轮只改平台选项（日志路径另行确认）；B 同步补 macOS / Linux 路径（需用户提供路径，本角色不读源码）；C 改为不列绝对路径的通用表述；**暂停** | ✅ 选 **A 暂不动**（2026-12-30，→ D-BRP-02） |

### 2.2 决策记录（D-BRP）

| 编号 | 决策 | 背景 | 被否选项与原因 |
| ---- | ---- | ---- | ---- |
| D-BRP-01 | **平台下拉新增两项**：`macOS (arm64 / x64)`、`Linux (x64)`，位置在 Android 之后、`其他 / Other` 之前；Windows / Android / 其他三项文字不变，仍必填 | Q-BRP-01 选 A | B 纯平台名：丢失架构信息，与 README 平台表 / 产物口径不一致；C 标注实验性：选项文字冗长，实验性定位已在 README 平台表与 Release 说明标注，无需在表单重复 |
| D-BRP-02 | **日志位置说明本轮不变**：仍为 Windows / Android 两条；macOS / Linux 日志路径留待用户提供后另轮补充（本角色不读源码，不猜测路径） | Q-BRP-02 选 A | B 同步补路径：缺少可靠路径来源；C 改为通用表述：会丢失现有 Windows / Android 的具体路径提示，体验回退 |

## 3. 本期范围（S-BRP）

- S-BRP-01：`bug_report.yml` 的 `platform` 下拉字段新增 `macOS (arm64 / x64)` 与 `Linux (x64)`（D-BRP-01）。
- S-BRP-02：`github-collab.md` §4.1 的表单规格与索引同步（把平台列表写全）。

### 非范围

- 「日志与截图」字段文字（D-BRP-02）。
- `feature_request.yml`、`config.yml`、PR 模板、CONTRIBUTING / SECURITY / SUPPORT。
- 平台定位口径（D-PKG-08 保持：实验性支持）。

## 4. 需求条目（FR-BRP）

| 编号 | 需求 | 优先级 | 来源 | 状态 |
| ---- | ---- | ---- | ---- | ---- |
| FR-BRP-01 | **平台下拉新增 macOS / Linux**：`bug_report.yml` 的 `platform` 字段 options 在 `Android (arm64-v8a)` 之后、`其他 / Other` 之前，依次插入 `macOS (arm64 / x64)`、`Linux (x64)`；其余三项文字、`required: true` 与字段 id 均不变（D-BRP-01） | P0 | 用户原话、Q-BRP-01 | ✅ 已实施（2026-12-30） |
| FR-BRP-02 | **规格文档同步**：`github-collab.md` §4.1 的 `bug_report.yml` 平台字段描述改为含 macOS / Linux 的完整五项（D-BRP-01）；日志说明按 D-BRP-02 保持不变 | P1 | 变更一致性 | ✅ 已实施（2026-12-30，随设计轮完成 §4.1 回写） |

## 5. 验收标准（AC-BRP）

| 编号 | 场景 | 期望 |
| ---- | ---- | ---- |
| AC-BRP-01 | Given 打开 GitHub「New issue → Bug 报告」表单，Then「平台 / Platform」下拉依次显示 `Windows 10/11 (x64)`、`Android (arm64-v8a)`、`macOS (arm64 / x64)`、`Linux (x64)`、`其他 / Other` 五项，字段仍必填 | 五项齐全、顺序正确、必填不变（FR-BRP-01） |
| AC-BRP-02 | Given 表单提交不含平台选择，Then 被必填校验拦截；Given 选 macOS 或 Linux 提交，Then 报告正常生成且标签仍为 `bug` | 必填与提交流程无回归（FR-BRP-01） |
| AC-BRP-03 | Given 阅读 `github-collab.md` §4.1，Then 平台字段描述与表单实际选项一致（含 macOS / Linux），无「仅 Windows / Android」残留 | 文档一致（FR-BRP-02） |

## 6. 假设与风险（A-BRP / R-BRP）

| 编号 | 假设 / 风险 | 说明 |
| ---- | ---- | ---- |
| A-BRP-01 | 「框架」指下拉选择框（dropdown），即 `platform` 字段 | 依用户原话语境与表单结构推导 |
| R-BRP-01 | macOS / Linux 为实验性支持，若用户在表单中大量反馈这两平台问题，需有维护者承接能力 | 属维护侧事务，不影响本次改动；D-PKG-08 实验性口径不变 |
| R-BRP-02 | macOS / Linux 日志路径缺失，反馈者可能不知附什么日志 | 已登记为后续补充点（D-BRP-02），本轮不阻塞 |

## 7. 受影响既有文档（回写清单）

| 文档 | 回写内容 | 状态 |
| ---- | ---- | ---- |
| `github-collab.md` | §4.1 `bug_report.yml` 平台字段描述补 macOS / Linux；加注变更来源 | ✅ 已回写（设计轮完成） |
| `docs/design/README.md` | 索引、阅读顺序、实现状态 | ✅ 已回写（实施轮更新状态为已实施） |
| `进展.md` | 本轮变更记录 | ✅ 已回写（实施轮补记） |

## 8. 待数据建模

无（不改数据层；不涉及表、字段、迁移）。

## 9. 实施拆分（T-BRP）

| 编号 | 任务 | 涉及设计条目 |
| ---- | ---- | ---- |
| T-BRP-01 | 编辑 `.github/ISSUE_TEMPLATE/bug_report.yml`：`platform.options` 在 Android 与「其他 / Other」之间插入 `macOS (arm64 / x64)`、`Linux (x64)`；其余不动 | FR-BRP-01、D-BRP-01 | ✅ 已完成（2026-12-30） |
| T-BRP-02 | 回写 `github-collab.md` §4.1 平台字段描述 + `docs/design/README.md` / `进展.md` | FR-BRP-02、AC-BRP-03 | ✅ 已完成（2026-12-30） |

## 10. 变更记录

- 2026-12-30：初稿（需求解析）。定位 `.github/ISSUE_TEMPLATE/bug_report.yml` 平台下拉现状（Windows / Android / 其他三项）；读取 `macos-linux-packaging.md` 确认 macOS / Linux 平台口径（实验性支持、macOS arm64 / x64 universal dmg、Linux x64 tar.gz）。
- 2026-12-30：一轮澄清完成——**Q-BRP-01 选 A 带架构**（→ D-BRP-01：`macOS (arm64 / x64)`、`Linux (x64)`）；**Q-BRP-02 选 A 暂不动日志说明**（→ D-BRP-02）。补全 S / FR / AC / T；状态改为 **已定稿（待实施）**；回写 `docs/design/README.md` 与 `进展.md`。
- 2026-12-30：**用户确认已与 v0.2.0 #38 bug 修复（#43 / #40 / #41）一并实施**——补 §10.2 同批实施注记；头部状态、`README.md`（索引 + 实现状态）与 `进展.md` 同步。

### 10.1 实施记录（2026-12-30）

- **T-BRP-01 完成**：`.github/ISSUE_TEMPLATE/bug_report.yml` 的 `platform.options` 在 `Android (arm64-v8a)` 与 `其他 / Other` 之间插入 `macOS (arm64 / x64)`、`Linux (x64)`；`Windows 10/11 (x64)` / `Android (arm64-v8a)` / `其他 / Other` 三项文字、`required: true`、字段 id `platform`、`labels: ["bug"]`、`title: "[Bug]: "` 与其余字段（含「日志与截图」说明，D-BRP-02）均未改动。
- **T-BRP-02 完成**：`github-collab.md` §4.1 平台字段描述为五项（设计轮已回写，本轮核对无「仅 Windows / Android」残留，AC-BRP-03）；`docs/design/README.md` 索引与 `进展.md` 已同步状态。
- **验证**：YAML 解析通过——`platform` 为 dropdown、`required: true`、`options` 依次为 `Windows 10/11 (x64)`、`Android (arm64-v8a)`、`macOS (arm64 / x64)`、`Linux (x64)`、`其他 / Other` 五项（AC-BRP-01）；`labels: ["bug"]` 与两个必选 checkbox 未变（AC-BRP-02 静态部分）。**未验证**：GitHub 网页端实际渲染下拉顺序与提交流程（需推送后在 GitHub 上目检）。

### 10.2 同批实施注记（2026-12-30，用户确认）

- **用户确认**：本需求（BRP）**已与 v0.2.0 批次 #38 下的 bug 修复（#43 动图偶发不自动播放、#40 分享 GIF 变静图、#41 分享图片尺寸偏大）一并实施**（分支 `38-feature`，2026-12-30）。相关设计：`library-organize.md`（2026-12-30 修订 §2.7，Issue #43）、`take-out.md`（§12 分享规格化，Issue #40 / #41）、`progress-dialog.md` 等见 `README.md` 实现状态。
- 回写：本文件头部状态 / §10.2、`docs/design/README.md`（索引 + 实现状态补 v0.2.0 条目）、`进展.md`（同批实施注记）——均已于 2026-12-30 更新。
- 验证沿用同批全量回归：`flutter analyze` 干净、全量 `flutter test` 490 项通过（纯 YAML / 文档改动，无源码影响）；AC-BRP-03 通过（`github-collab.md` §4.1 与表单一致）。**未验证**：推送后 GitHub 网页端下拉实际渲染与提交流程。
