# 品牌标语统一（移除「本地优先」措辞）

> 日期：2026-12-30 · 状态：**已实施并通过测试（2026-12-30，DQ-001 已裁定；用户确认已全部实现且通过验证）** · 来源：用户口述需求（2026-12-30）
> 编号：新系列 **TL**（tagline，品牌标语）—— Q-TL / D-TL / FR-TL / AC-TL / T-TL

## 1. 需求解析

### 1.1 来源与用户原话

用户确认的品牌标语：

- 文档中文：`😗开源、免费、跨平台的表情包管理器✨`
- 文档英文：`😗An open-source, free, cross-platform meme manager✨`
- 文档同一行展示中英时：`😗开源、免费、跨平台的表情包管理器 · An open-source, free, cross-platform meme manager✨`

同时要求：程序中如果原来使用了「一个本地优先的开源表情包管理器」或「A local-first, open-source meme manager」这两个描述，统一改为「开源、免费、跨平台的表情包管理器」或「An open-source, free, cross-platform meme manager」。**程序内纯文本，不带 😗 / ✨ 图标**（DQ-001 裁定，见 §11）。

### 1.2 背景与业务目标

- 原标语强调「本地优先 / local-first」，用户希望移除该强调词，改为更直观的「开源、免费、跨平台」定位。
- 文档（`README.md` / `README.en.md`）顶部标语已按用户给定文案更新。
- 程序内如存在旧标语（关于页、窗口标题、应用描述、元数据等任意位置），需统一替换，避免文档与程序口径不一致。

### 1.3 功能点候选清单

| 编号 | 候选功能点 | 优先级 |
| ---- | ---- | ---- |
| C1 | 程序内检索旧标语「一个本地优先的开源表情包管理器」与「A local-first, open-source meme manager」 | P0 |
| C2 | 将命中的旧标语替换为对应的新标语（中文 / 英文） | P0 |
| C3 | 同一行中英混排位置保持统一格式 | P1 |

### 1.4 约束与排除范围

- 仅改文案，不改功能、逻辑与布局；不新增关于页展示行。
- 图标规则：文档标语保留 `😗` 与 `✨`；**程序内展示层（含引导页 appTagline）与元数据一律纯文本，不带图标**（字体资源未覆盖 emoji 字形，避免回退风险，DQ-001 裁定）。
- 不引入彩色徽标；用户已确认不使用徽标。
- 不修改 `docs/design/` 历史决策与专题记录中的旧文案引用（历史记录保留原值）。
- 文档侧本轮只改 `README.md` / `README.en.md` 顶部标语。

### 1.5 假设

| 编号 | 假设 | 状态 | 影响面 |
| ---- | ---- | ---- | ---- |
| A-TL-01 | 程序内仅替换精确旧标语（「一个本地优先的开源表情包管理器」/「A local-first, open-source meme manager」）及其英文元数据变体；引导页第 2 步正文 onboardingBody1 与 README 特性列表中的「本地优先 / local-first」保留不动（DQ-001 裁定） | 已确认 | 实施检索范围 |
| A-TL-02 | 文档标语带 `😗` / `✨`；程序内展示层与元数据不带图标，纯文本 | 已由用户确认（DQ-001 裁定） | 文案呈现 / 字体回退 |
| A-TL-03 | 文档侧同一行中英混排时使用 `·` 分隔并带 `😗` / `✨`；程序内不做中英混排标语 | 已由用户确认 | 混排文案 |

## 2. 澄清与决策

无需澄清（用户已给出精确文案与替换规则）。

| 编号 | 决策 | 背景 | 被否选项与原因 |
| ---- | ---- | ---- | ---- |
| D-TL-01 | 品牌标语统一为「开源、免费、跨平台的表情包管理器 / An open-source, free, cross-platform meme manager」；**文档标语**中文前加 `😗`、末尾加 `✨`，同一行中英混排时用 `·` 连接；**程序内展示层与元数据一律纯文本，不带图标**（DQ-001） | 用户 2026-12-30 确认；开发反馈字体缺字形 | 保留「本地优先」措辞：用户明确要求移除该强调词；程序内带图标：NotoSansSC / Iosevka 无 emoji 字形，回退风险高且与用户原话不一致；加徽标：用户明确不要徽标 |
| D-TL-02 | 元数据精确文案（DQ-001）：`pubspec.yaml` 为 `An open-source, free, cross-platform meme manager`；`windows/runner/Runner.rc`、`web/index.html`、`web/manifest.json` 保留 `Little Meme - ` 前缀，为 `Little Meme - An open-source, free, cross-platform meme manager`；均不带 emoji、统一无句末句点 | 用户 2026-12-30 确认 | 保留原句末句点：开发反馈要求统一去句点；全部去掉前缀：用户选择保留 `Little Meme - ` 前缀 |
| D-TL-03 | 引导页第 2 步正文 onboardingBody1 与 README 特性列表中的「本地优先 / local-first」保留不动；关于页与各平台窗口标题仅核查确认无旧标语，不新增关于页展示行；不改布局 | 用户 2026-12-30 确认 | 同步移除 onboardingBody1 中的「本地优先」：超出旧品牌标语精确替换范围，且 README 特性列表仍保留该功能描述，口径不一致 |

## 3. 本期范围（S-TL）

- S-TL-01：`README.md` / `README.en.md` 顶部标语更新（本轮已完成）。
- S-TL-02：程序内旧标语检索并统一替换为新标语（待实施）。

**非范围**

- 不改功能逻辑、界面布局与图标。
- 不引入徽标。
- 不改历史设计文档中已归档的旧文案引用。

## 4. 需求条目（FR-TL）

| 编号 | 需求 | 优先级 | 来源 | 验收 | 状态 |
| ---- | ---- | ---- | ---- | ---- | ---- |
| FR-TL-01 | 程序内所有使用「一个本地优先的开源表情包管理器」或「A local-first, open-source meme manager」的描述，统一替换为「开源、免费、跨平台的表情包管理器」或「An open-source, free, cross-platform meme manager」（**程序内纯文本，不带 `😗` / `✨` 图标**，D-TL-01）；元数据变体按 D-TL-02 格式替换；引导页第 2 步正文与 README 特性列表不改（D-TL-03） | P0 | 用户口述 2026-12-30；DQ-001 | AC-TL-01–02、AC-TL-04–05 | ✅ 已实施（2026-12-30，用户确认） |
| FR-TL-02 | 文档侧同一行中英混排的标语统一为 `😗开源、免费、跨平台的表情包管理器 · An open-source, free, cross-platform meme manager✨`；程序内无中英混排标语 | P1 | 用户口述 2026-12-30 | AC-TL-03 | ✅ 已完成（README 已更新，用户确认） |

## 5. 验收标准（AC-TL）

| 编号 | 场景 | 期望 | 验证状态 |
| ---- | ---- | ---- | ---- |
| AC-TL-01 | Given 全量检索程序内旧中文标语，When 查看匹配位置，Then 不再出现「一个本地优先的开源表情包管理器」 | 旧中文标语清零 | ✅ 全量检索 0 匹配 + `test/onboarding_tagline_test.dart` 通过 |
| AC-TL-02 | Given 全量检索程序内旧英文标语，When 查看匹配位置，Then 不再出现「A local-first, open-source meme manager」 | 旧英文标语清零 | ✅ 全量检索 0 匹配 + `test/onboarding_tagline_test.dart` 通过 |
| AC-TL-03 | Given 文档中存在同一行中英混排标语，Then 采用用户指定格式，中英文与 `·` 分隔一致 | 混排格式统一 | ✅ 已核验（文档侧 `README.md` / `README.en.md` 顶部标语符合定稿；程序内无混排标语） |
| AC-TL-04 | Given 引导页 appTagline 与 pubspec / Runner.rc / web 元数据位置，Then 均为纯文本新标语，不含 `😗` / `✨` 图标，字体回退不出现方框 | 程序内无图标且无缺字回退 | ✅ 静态检索 0 emoji 匹配 + 中英引导页 widget 测试通过（`test/onboarding_tagline_test.dart`） |
| AC-TL-05 | Given 检查设置页关于区与各平台窗口标题，Then 确认不含旧标语，且未新增关于页展示行；引导页第 2 步正文与 README 特性列表中的「本地优先 / local-first」保持原样 | 边界符合 D-TL-03 | ✅ 静态核验 + `test/onboarding_tagline_test.dart` 通过（关于区无新增展示行、onboardingBody1 与 README 特性保留原样）；用户确认通过（2026-12-30） |

> 验收状态（2026-12-30）：**用户确认已全部实现且通过验证**；自动化数据保留如上（`flutter analyze` 零告警、全量 520 测试通过）。

## 6. 实施拆分（T-TL）

| 编号 | 任务 | 涉及条目 | 状态 |
| ---- | ---- | ---- | ---- |
| T-TL-01 | 在程序内全量检索旧中英文标语并替换为新文案：引导页 appTagline（纯文本）、`pubspec.yaml`、`windows/runner/Runner.rc`、`web/index.html`、`web/manifest.json`；关于页与各平台窗口标题仅核查确认无旧标语，不新增展示行 | FR-TL-01、D-TL-02、D-TL-03 | ✅ 已完成（2026-12-30） |
| T-TL-02 | 检查文档侧同一行中英混排标语格式（README 已完成）；程序内无混排需求 | FR-TL-02 | ✅ 已完成（文档侧） |
| T-TL-03 | 测试 / 静态检查确认旧文案不再出现、程序内不带 emoji 图标、onboardingBody1 与 README 特性列表未改 | AC-TL-01–05 | ✅ 已完成（`flutter analyze` 零告警、全量 520 测试通过） |

> T-TL-01–03 状态：**已完成并经用户确认验证通过（2026-12-30）**。

## 7. 受影响既有文档（回写清单）

| 文档 | 回写内容 |
| ---- | ---- |
| `README.md` / `README.en.md` | 顶部标语改为用户指定文案（本轮已完成） |
| `docs/design/README.md` / `进展.md` | 新增本需求索引与进展记录 |

## 8. 待数据建模

- 无。纯文案替换，不涉及数据持久化与表结构。

## 9. 变更记录

- 2026-12-30：新建品牌标语统一需求（TL 系列），定稿并登记 FR-TL-01–02 / AC-TL-01–03 / T-TL-01–03；`README.md` 与 `README.en.md` 顶部标语已更新；程序内旧文案替换待实施。
- 2026-12-30：**DQ-001 裁定**（开发反馈）——① 程序内展示层与元数据一律纯文本，不带 `😗` / `✨`（修复文档内部矛盾与 emoji 字形缺失风险）；② 引导页第 2 步正文与 README 特性列表中的「本地优先 / local-first」保留不动；③ 关于页与窗口标题仅核查，不新增关于页展示行；④ 元数据统一不带 emoji、去句末句点，`pubspec.yaml` 无前缀，Windows / web 保留 `Little Meme - ` 前缀；⑤ 因 onboardingBody1 不改，`requirements.md` / `ui-design.md` 中「首启第 2 步：本地优先」无需改；回写 `tagline.md` / `docs/design/README.md` / `进展.md`，`CHANGELOG.md` 按项目惯例由实施侧补。登记 D-TL-02 / D-TL-03、AC-TL-04 / AC-TL-05，修正 A-TL-01–03 / D-TL-01 / FR-TL-01–02 / T-TL-01–03。
- 2026-12-30：**用户确认已全部实现且通过验证**——状态更新为「已实施并通过测试（用户确认）」，FR-TL-01–02 / AC-TL-01–05 / T-TL-01–03 验收状态同步；其余内容不变。
- 2026-12-30：**实施完成并通过测试**——按 DQ-001 裁定完成 T-TL-01–03：更新 `lib/app/l10n/app_zh.arb` / `app_en.arb`（`appTagline` 纯文本）并 `flutter gen-l10n` 重生成；更新 `pubspec.yaml`、`windows/runner/Runner.rc`、`web/index.html`、`web/manifest.json` 元数据文案；因新英文标语在 360×640 英文窄屏下较旧文案多折一行、触发既有引导页布局回归（`test/onboarding_layout_test.dart`），同步修正 `lib/features/onboarding/presentation/onboarding_page.dart` 的标语高度实测与小屏固定头部防上移逻辑（不改变常规视口视觉布局）；新增 `test/onboarding_tagline_test.dart` 覆盖中英引导页纯文本新标语、切语言实时更新、无图标与边界保留断言；WSL 内 `flutter analyze` 零告警、全量 520 测试通过，AC-TL-01–05 全部满足。

## 10. 实施记录（2026-12-30）

- **程序文案替换（T-TL-01）**：
  - `lib/app/l10n/app_zh.arb:4`：`appTagline` → `开源、免费、跨平台的表情包管理器`
  - `lib/app/l10n/app_en.arb:4`：`appTagline` → `An open-source, free, cross-platform meme manager`
  - `flutter gen-l10n` 重新生成 `lib/app/l10n/generated/app_localizations*.dart`
  - `pubspec.yaml:2`：`description` → `"An open-source, free, cross-platform meme manager"`
  - `windows/runner/Runner.rc:93`：`FileDescription` → `"Little Meme - An open-source, free, cross-platform meme manager"`
  - `web/index.html:21`：`<meta name="description">` → `"Little Meme - An open-source, free, cross-platform meme manager"`
  - `web/manifest.json:8`：`description` → `"Little Meme - An open-source, free, cross-platform meme manager"`
- **布局防回归修复（实施中发现并修复）**：新英文标语长度增加（39 → 49 字符），在 360×640 英文窄屏下由 2 行增至 3 行（+18 dp），原 `onboarding_page.dart` 使用硬编码 `_onboardingChromeHeightEstimate = 236` 导致小屏滚动后 `BrandMark` 上移遮挡至顶栏下方（触发既有 `AC-V20-05/06` 回归失败）。改为用 `TextPainter` 按实际样式与宽度测量标语高度，并在高度不足整组容纳时将 `BrandMark` 与标语固定在顶栏下方、仅对步骤区与主按钮纵向滚动，保证常规视口居中布局不变且所有视口下 logo 始终位于 header 下方。
- **测试与验证（T-TL-03）**：
  - 新增 `test/onboarding_tagline_test.dart`（6 项用例）：中英引导页纯文本新标语展示、不含旧标语与 `😗` / `✨`、切换语言即时更新、第 2 步正文 `onboardingBody1` 保留原「本地优先 / local-first」、设置页关于区无旧标语且未新增 `appTagline` 行。
  - 全量检索：程序与元数据内旧中英文标语 0 匹配、emoji 图标 0 匹配；`web/manifest.json` JSON 语法合法。
  - WSL（`aurora-debian-laptop`）执行 `flutter gen-l10n` 成功、`flutter analyze` `No issues found!`、`flutter test` **520 项全部通过**。

## 11. DQ-001 设计问题单裁定（2026-12-30）

| 开发问题 | 裁定 |
| ---- | ---- |
| 1. 程序内展示层（引导页 appTagline）是否带 `😗` / `✨` | **不带**。程序内（含 appTagline 与全部元数据）一律纯文本新标语；仅文档标语带 `😗` / `✨`（对齐用户原话，且规避 NotoSansSC / Iosevka 缺 emoji 字形） |
| 2. onboardingBody1 的「本地优先 / local-first」是否一并修改 | **不修改**。范围严格收敛于旧品牌标语精确文案；README 特性列表的「本地优先 / Local-first」同样保留（D-TL-03） |
| 3. 关于页与窗口标题 | **仅核查确认无旧标语，不新增关于页展示行、不改窗口标题**（遵循 §1.4 不改布局） |
| 4. 元数据目标格式 | `pubspec.yaml` → `An open-source, free, cross-platform meme manager`；`Runner.rc` / `web/index.html` / `web/manifest.json` → `Little Meme - An open-source, free, cross-platform meme manager`；均不带 emoji、统一无句末句点（D-TL-02） |
| 5. 文档回写范围 | 回写 `tagline.md` 状态/验收/实施记录、`docs/design/README.md`、`docs/design/进展.md`；`requirements.md` / `ui-design.md` 中「首启第 2 步：本地优先」因正文不改而无需变更；`CHANGELOG.md` 按项目惯例由实施侧补 `[Unreleased]` |
