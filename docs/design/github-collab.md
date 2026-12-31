# LittleMeme GitHub 开源协作文档设计

> 日期：2026-12-17 · 状态：**已实施（配套文件同轮产出；T-GH06 仓库设置 2026-12-25 完成）** · 来源：用户要求「设计 Issue / PR 模板并放到 GitHub 可识别位置，另问还有哪些可提升协作规范的文档」（三轮问答 Q-GH01–Q-GH06）
> 关联：`cleanup.md`（Q90 / D-047 中「暂不产出 CONTRIBUTING」部分被本页 D-GH02 覆盖，CI 部分不变）、根 `README.md`（贡献段）、`docs/design/README.md`（索引）
> 编号：Q-GH（澄清问题）、D-GH（决策）、T-GH（实施拆分）、AC-GH（验收）、A-GH（假设）

## 1. 背景

仓库准备在 GitHub 开源，需要一套 GitHub 原生识别的社区健康文件（Community Health Files），把 Issue / PR 入口结构化，并补齐贡献、安全、使用支持三类协作规范。当前仓库尚无 `.github/` 目录，`CONTRIBUTING.md` / `SECURITY.md` / `SUPPORT.md` 均不存在。

## 2. 决定摘要（Q-GH01–Q-GH06 → D-GH01–D-GH06）

| 编号 | 主题 | 决定 |
| ---- | ---- | ---- |
| Q-GH01 | Issue 模板形式 | **YAML Issue Forms**（结构化字段、必填约束、自动打标签）；不用 Markdown 模板 |
| Q-GH02 | 配套文档范围 | **产出 CONTRIBUTING.md + SECURITY.md + SUPPORT.md + `.github/ISSUE_TEMPLATE/config.yml`**；本轮不做 CODE_OF_CONDUCT.md；**覆盖 Q90「CONTRIBUTING 暂不产出」**，Q90 的 CI（T-CL06）口径不变 |
| Q-GH03 | 文档语言 | **中英双语**（与根 README 双语口径一致） |
| Q-GH04 | 贡献规范强度 | **严格：全流程约束**（分支 + Conventional Commits + CI 必绿 + 文档同步义务 + i18n 成对 + 依赖锁定） |
| Q-GH05 | 使用问题承接 | **GitHub Discussions（Q&A）**；config.yml contact_link 引导，Issue 列表只留 bug / feature |
| Q-GH06 | 根 README 贡献段 | **加链接但维持「暂未正式开放」措辞**；正式开放时点仍以 v0.1 发布为准 |

## 3. 文件清单与 GitHub 识别位置

| 文件 | 路径 | GitHub 识别效果 |
| ---- | ---- | ---- |
| Bug 表单 | `.github/ISSUE_TEMPLATE/bug_report.yml` | 「New issue」下拉出现结构化表单 |
| 功能请求表单 | `.github/ISSUE_TEMPLATE/feature_request.yml` | 同上 |
| 模板引导配置 | `.github/ISSUE_TEMPLATE/config.yml` | 关闭空白 issue，提供 Discussions / Security 跳转链接 |
| PR 模板 | `.github/PULL_REQUEST_TEMPLATE.md` | 「New pull request」自动附带模板 |
| 贡献指南 | `CONTRIBUTING.md`（仓库根） | New Issue / New PR 页面顶部提示链接；仓库 Community 页展示 |
| 安全策略 | `SECURITY.md`（仓库根） | 仓库 **Security** 标签页展示入口 |
| 支持说明 | `SUPPORT.md`（仓库根） | 被 config.yml 与 README 链接引用（GitHub 无自动展示位，靠链接） |

> GitHub 对上述路径的识别规则：Issue / PR 模板认 `.github/`、仓库根、`docs/` 三处；根目录写法最直观，统一放 `.github/ISSUE_TEMPLATE/` 与 `.github/` 根下。

## 4. 文件规格

### 4.1 Issue 表单（bug_report.yml / feature_request.yml）

- `bug_report.yml`：`name`「🐛 Bug 报告 / Bug report」、`title: "[Bug]: "`、`labels: [bug]`；正文字段——平台（dropdown，必填：Windows 10/11 (x64) / Android (arm64-v8a) / macOS (arm64 / x64) / Linux (x64) / 其他 / Other —— macOS / Linux 两项为 2026-12-30 追加，见 `bug-report-platform.md` D-BRP-01）、应用版本（input，指向设置 → 关于）、问题描述（必填）、复现步骤（必填）、期望行为、实际行为、日志与截图（提示 `%APPDATA%\LittleMeme\` 日志路径）、两个必选 checkbox（已搜索重复 issue、已用最新版本）。
- `feature_request.yml`：`name`「✨ 功能请求 / Feature request」、`title: "[Feature]: "`、`labels: [enhancement]`；字段——场景与问题（必填，「什么场景下想做什么」）、期望方案（必填）、替代方案、附加上下文、必选 checkbox（已搜索重复与路线图）。
- 两个表单均含开头 markdown 引导块：先搜索重复 issue；使用问题走 Discussions；安全问题走 SECURITY.md。
- `config.yml`：`blank_issues_enabled: false`；contact_links 两条——「💬 使用问题 / Usage questions」→ `https://github.com/namophice/little-meme/discussions`；「🔒 安全漏洞 / Security vulnerability」→ `https://github.com/namophice/little-meme/security/advisories/new`。

### 4.2 PR 模板（`.github/PULL_REQUEST_TEMPLATE.md`）

- 头部：变更类型勾选（bug 修复 / 新功能 / 重构 / 文档 / 杂项）+ 关联 issue（`Closes #xx` 必填）。
- 变更内容描述（做了什么、为什么）。
- 必选 checklist：
  1. `flutter analyze` 干净、`flutter test` 全绿（本地或 CI）；
  2. 新功能 / 行为变更附带测试，未回退既有测试；
  3. 中英 ARB 成对，已运行 `flutter gen-l10n`（如涉及文案）；
  4. 文档同步：`docs/design/` 相关文档、`CHANGELOG.md`、根 `README.md` 状态（如涉及行为）；
  5. 无调试残留（临时文件、`tmp_*` 测试、废弃注释）；
  6. 新增依赖已在说明中给出理由并锁定精确版本；
  7. 涉及 UI 的改动已做浅 / 深 × 桌面 / 移动目检。
- 双语：中文为主、每节附英文短句。

### 4.3 CONTRIBUTING.md（仓库根，严格全流程）

章节顺序：引言（当前 v0.1.0 收尾、贡献入口暂未正式开放，流程先于此文档定义）→ 行为准则一行（互相尊重）→ 开发环境与常用命令（`flutter pub get` / `gen-l10n` / `build_runner` / `analyze` / `test` / 构建命令，取自根 README）→ 分支与提交规范（`master` 为集成分支；`feat/` `fix/` `docs/` `chore/` 前缀；Conventional Commits、英文 subject）→ Issue 规范（用模板、安全走 SECURITY、使用问题走 Discussions）→ PR 流程（小 PR、关联 issue、模板必填、CI 必绿、维护者评审后合并）→ 质量要求（analyze 零告警、测试不回退、新功能必带测试、无调试残留）→ **文档同步义务**（改行为必须同步 `docs/design/` 与 `CHANGELOG.md`、README 状态勾选）→ 国际化（ARB 中英成对、`gen-l10n` 重生成）→ 依赖新增（说明理由 + 精确锁版本）→ 许可证（贡献以 GPL-3.0 授权）。中英双语分节并排。

### 4.4 SECURITY.md（仓库根）

- 支持版本：`master` 与即将发布的 v0.1.x；更早版本不单独修补。
- 报告方式：**优先 GitHub 私密漏洞报告**（Security → Report a vulnerability / advisories/new），**不要开公开 Issue**；若私密通道未启用，可在 Discussions 私信维护者渠道（实现时补具体联系方式，见 A-GH02）。
- 报告需包含：版本与平台、复现步骤、影响评估、是否已有 PoC。
- 响应期望（默认口径，可调）：5 个工作日内确认收到；修复目标 30 天内，重大漏洞协同披露。
- 范围：应用本体（图片导入解析、文件读取、快捷面板、剪贴板、分享）；不含钓鱼 / 社交工程、第三方依赖上游漏洞（转报上游）。

### 4.5 SUPPORT.md（仓库根）

- 四条分流：使用问题 → Discussions Q&A；可复现错误 → bug 表单；新需求 → feature 表单；安全 → SECURITY.md。
- 提问前自检清单：已读根 README（构建 / 数据存储 / 平台状态）、已用最新版本、已搜索既有 issue 与讨论。
- 建议附带信息：应用版本、平台、已尝试步骤、日志或截图。

### 4.6 根 README 贡献段（中英两侧）

- 保留「贡献流程暂未正式开放」措辞（D-GH06），新增三个链接：`CONTRIBUTING.md`、Discussions、`SECURITY.md`；「欢迎通过 Issue 提出需求与建议」保留。

## 5. 仓库设置侧动作（非文件，需在 GitHub 网页操作）

| 动作 | 说明 |
| ---- | ---- |
| 启用 Discussions | Settings → Features → Discussions；否则 config.yml 的 Q&A 链接 404 |
| 启用私密漏洞报告 | Settings → Code security → Private vulnerability reporting |
| 创建 labels | `bug`、`enhancement`（表单自动打标签依赖同名 label，缺失时不生效也不报错） |
| 分支保护（可选） | v0.1 后如开放 PR，建议 master 要求 CI 通过 |

## 6. 实施拆分（T-GH）

| 编号 | 内容 | 状态 |
| ---- | ---- | ---- |
| T-GH01 | 新增 `.github/ISSUE_TEMPLATE/bug_report.yml` / `feature_request.yml` / `config.yml` | ✅ 已产出（2026-12-17） |
| T-GH02 | 新增 `.github/PULL_REQUEST_TEMPLATE.md` | ✅ 已产出（2026-12-17） |
| T-GH03 | 新增根 `CONTRIBUTING.md` / `SECURITY.md` / `SUPPORT.md`（双语） | ✅ 已产出（2026-12-17） |
| T-GH04 | 根 `README.md` 贡献段中英两侧加链接（措辞不变） | ✅ 已产出（2026-12-17） |
| T-GH05 | 索引回写：`docs/design/README.md`（新增条目 + 修正「暂不产出 CONTRIBUTING」）、`进展.md`、本页 | ✅ 已产出（2026-12-17） |
| T-GH06 | 仓库设置：启用 Discussions、私密漏洞报告、创建 `bug` / `enhancement` label | ✅ 已完成（2026-12-25） |

## 7. 验收（AC-GH）

| 编号 | 场景 | 期望 |
| ---- | ---- | ---- |
| AC-GH01 | 仓库页 New issue | 下拉显示 Bug 报告 / 功能请求两个表单与两条跳转链接，无「Open a blank issue」 |
| AC-GH02 | 新建 Pull request | 自动附带 PR 模板，勾选项完整 |
| AC-GH03 | 仓库 Security 标签页 | 显示 SECURITY.md 入口 |
| AC-GH04 | New Issue / New PR 页面顶部 | 出现「Please note contributing guidelines」提示并链接到 CONTRIBUTING.md |
| AC-GH05 | 根 README 贡献段 | 中英两侧均含 CONTRIBUTING / Discussions / SECURITY 链接，「暂未正式开放」措辞保留 |
| AC-GH06 | 文档一致性 | `docs/design/README.md` 索引含本页且无「暂不产出 CONTRIBUTING」残留；Q90 覆盖关系在本页 §10 注明 |

## 8. 假设（A-GH）

- **A-GH01**：主分支为 `master`（依据 `cleanup.md` T-CL06「仅 master push 触发」），模板与链接均按 master 书写。
- **A-GH02**：SECURITY.md 暂不写具体邮箱，先用 GitHub 私密漏洞报告通道；如需邮箱由用户后补一行。
- **A-GH03**：表单标签 `bug` / `enhancement` 使用 GitHub 默认标签名（见 §5，需确认存在）。
- **A-GH04**：Discussions 与私密漏洞报告将在开源发布前由用户手动启用（本角色不做仓库设置操作）。
- **A-GH05**：Issue / PR 模板不写死 Flutter / Flutter 版本号，避免与 `pubspec.yaml` 漂移；版本由填写人自报。

## 9. 未采纳与后续可选（用户问「还有哪些」的完整答复）

| 项 | 结论 |
| ---- | ---- |
| CODE_OF_CONDUCT.md | 本轮 Q-GH02 明确不做；单人早期项目优先级最低，可后补 |
| `.github/dependabot.yml` | 建议后续加（Flutter 依赖 + Actions 版本升级 PR 自动化），本轮未纳入 |
| `.github/CODEOWNERS` | 单维护者仓库无评审分流需求，暂不需要 |
| `.github/FUNDING.yml` | 无收款渠道则不加 |
| ISSUE 模板第三类「文档问题」 | 文档问题并入 feature 表单或 Discussions，避免模板过碎 |
| stale / 自动关闭机器人 | 早期 issue 量小，暂不引入 |
| CHANGELOG / LICENSE / README 双语 | 已存在，无需新增 |
| 社交预览图（Q90） | 维持暂不产出 |

## 10. 变更记录

| 日期 | 变更 | 原因 | 影响 |
| ---- | ---- | ---- | ---- |
| 2026-12-17 | **D-GH02 覆盖 Q90 / D-047 中「CONTRIBUTING 暂不产出」**，新增 CONTRIBUTING / SECURITY / SUPPORT / Issue 表单 / PR 模板 | 用户要求在 GitHub 开源前建立协作规范 | `cleanup.md` §2 Q90 行的「配套只产出 CI、CONTRIBUTING 暂不产出」部分失效；CI（T-CL06）与社交预览图口径不变 |
| 2026-12-17 | 新增本页与 7 个配套文件；根 README 贡献段加链接 | 用户三轮澄清 Q-GH01–Q-GH06 | 见 §3 清单与 §6 T-GH |
