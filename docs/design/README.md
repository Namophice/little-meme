# LittleMeme 设计文档

本目录存放 LittleMeme 的需求与设计文档。需求访谈已完成，文档进入设计与实施阶段。

| 文档 | 说明 | 状态 |
| ---- | ---- | ---- |
| [requirements.md](./requirements.md) | 需求文档（含决策记录 D-001 ~ D-047） | 草稿 · 访谈完成（Q1–Q90） |
| [data-model.md](./data-model.md) | 数据模型：存储布局、SQLite 表结构、核心查询、迁移与同步预留 | 初稿 · 含字体/语言偏好与缩略图时序 |
| [architecture.md](./architecture.md) | 技术架构：选型、分层、导入流水线、平台集成、性能预算、里程碑 | 初稿 · 含字体/语言、视觉重构与导入专题 |
| [ui-design.md](./ui-design.md) | 界面与交互：双端布局、批量操作、导入流程、快捷面板、品牌与图标 | 初稿 · 含字体/语言、视觉迭代与 Android 导入限制 |
| [import.md](./import.md) | M2 导入流水线：四步向导、扫描规则、单文件流水线、缩略图、错误码、验收与实施拆分 | ✅ 已实施 · T-IM-01..11 完成（2026-12-13） |
| [custom-fonts.md](./custom-fonts.md) | 自定义字体与首启语言/字体选择：字体来源、开发者字体、默认字体配置、回退与验收 | 访谈完成 · 已实现 |
| [visual-refresh.md](./visual-refresh.md) | 主题色预设、FlClash 预览版视觉风格、导航重构与二次元品牌图标：决策、规格、实施拆分与验收 | ✅ 已实施 · T-V01–T-V09 完成 |
| [visual-refresh-2.md](./visual-refresh-2.md) | 视觉迭代二：二次元蓝白 Logo 重构（FR-V04，D-V11/V13）与默认主题改 sky（FR-V05，D-V12/V14）：构图规格、主题设计、实施拆分 T-V10–T-V14 | ✅ 已实施 · T-V10–T-V14 完成（2026-12-13） |
| [click-copy.md](./click-copy.md) | 点击即复制与导入入口收敛：瓦片单击复制契约、`super_clipboard` 平台矩阵、轻提示、实施拆分 T-CC01–T-CC06 | ✅ 已实施 · T-CC01–05 完成；T-CC06 真机粘贴暂未测，保留遗留（2026-12-17 确认） |
| [library-polish.md](./library-polish.md) | 主页视觉微调：结果计数右下角、移除页面标题、顶部工具条控件描边、网格瓦片描边；规格、决策与 T-L01–T-L05 / AC-L01–AC-L05 | 已实施（2026-12-14） |
| [library-organize.md](./library-organize.md) | M3 浏览与整理：筛选与搜索接线、分页、多选与批量标签、删除、收藏、动图播放、标签管理、随机抽一张、瓦片附属交互与快捷键；规格、查询契约、T-M3-01–12 / AC-M3-01–18 | ✅ 已实施（2026-12-15，偏差映射见其 §11） |
| [take-out.md](./take-out.md) | M4 取用：全局快捷键与录制自定义、置顶快捷面板（单窗口形态切换）、关窗托盘驻留、Android 单张系统分享；FR-M4 / Q-M4-01..07 / D-M4 / T-M4 / AC-M4 | 已实施（T-M4-01–08，2026-12-15 · 遗留手工目检） |
| [tags-polish.md](./tags-polish.md) | 标签管理页视觉优化：移除独立标题消除重叠（D-TP01）、标签列表改颜色胶囊 chip 流式排布（D-TP02/D-TP03）；FR-TP / Q-TP / T-TP / AC-TP | 已实施（2026-12-16） |
| [interaction-refine.md](./interaction-refine.md) | 导入入口与标签交互细节调整：导入入口去来源选择弹层、标签颜色改程序随机生成、批量标签面板胶囊化；FR-IR / Q-IR / D-IR / T-IR / AC-IR | 已实施（2026-12-17，记录见其 §11；双端浅 / 深目检通过） |
| [cleanup.md](./cleanup.md) | 设计清理与收尾决策：四项延后设计移除、设置页「打开目录」按钮移除、库统计与清理移除、关于区「检查新版本」、临时测试删除、GitHub Actions CI、M5 时机；T-CL / AC-CL | 已定稿（2026-12-17，文档回写完成；T-CL02–T-CL07 待实施） |
| [github-collab.md](./github-collab.md) | GitHub 开源协作文档：Issue 表单 / PR 模板 / CONTRIBUTING / SECURITY / SUPPORT、仓库设置动作与未采纳清单；Q-GH01–06 / D-GH01–06 / T-GH / AC-GH（D-GH02 覆盖 Q90 的 CONTRIBUTING 部分） | ✅ 已定稿（2026-12-17，配套文件已产出；T-GH06 仓库设置待操作） |
| [ux-fixes.md](./ux-fixes.md) | 桌面体验与界面修正：设置页去页头、单实例、快捷面板移除改快捷键唤起主窗、窗口位置跨重启记忆、关窗固定托盘、透明图浅色棋盘格；FR-UX / Q-UX01–03 / D-UX / T-UX / AC-UX | ✅ 已实施（2026-12-17，T-UX01–08） |
| [import-confirm.md](./import-confirm.md) | 导入确认弹窗修正与版本号调整：弹窗去 title/来源与按钮双排、重新选择重开系统选择器、移动端高度自适应、版本号 v0.1.1-beta.0；Q-UX04–05 / D-UX08–12 / T-UX09–13 / AC-UX09–13 | ✅ 已实施（2026-12-17，T-UX09–13） |
| [ux-refine.md](./ux-refine.md) | 交互微调：导入结果 Toast 化（废结果弹框）、轻提示居中、移动端点按分享、移除悬停条与 ★ 角标、右下角五角星收藏按钮、图片框斜线背景；Q-UX06–07 / D-UX13–17 / FR-UX13–18 / T-UX14–19 / AC-UX14–19 | 待实施（2026-12-18 定稿） |
| [settings-options.md](./settings-options.md) | 设置项与入口新增：预览图片框尺寸五档（承接界面密度）、桌面开机自启动、Android 前台服务常驻通知栏（划掉后重建）；Q-UX10–11 / D-UX18–22 / FR-UX19–25 / T-UX20–25 / AC-UX20–25 | 待实施（2026-12-18 定稿） |

## 阅读顺序

1. `requirements.md`：先看要做什么、为什么这么定。
2. `custom-fonts.md`：语言/字体专项需求与决策（可与 requirements 对照阅读）。
3. `visual-refresh.md`：主题色、视觉风格、导航重构与品牌图标的决策与规格；`visual-refresh-2.md` 为迭代二（蓝白 Logo + 默认 sky，部分替代迭代一）。
4. `import.md`：M2 导入流水线的实现级设计（先看范围与流程，再看模块与契约）。
5. `data-model.md`：数据怎么存，决定了后面能否扩展。
6. `architecture.md`：怎么实现，包含风险与里程碑。
7. `ui-design.md`：用户看到与操作的细节。
8. `library-organize.md`：M3 浏览与整理专题（筛选、多选、标签、收藏、动图与查询契约）。
9. `take-out.md`：M4 取用专题（全局快捷键、快捷面板、托盘驻留、Android 分享）。
10. `tags-polish.md`：标签管理页视觉优化专题（去标题修复重叠、chip 流式样式）。
11. `interaction-refine.md`：导入入口与标签交互细节调整专题（直连系统选择器、随机标签色、批量标签面板胶囊化）。
12. `cleanup.md`：设计清理与收尾决策专题（延后项移除、设置页「打开目录」移除、检查新版本、临时测试清理、CI 与发布时机）。
13. `github-collab.md`：GitHub 开源协作文档专题（Issue 表单、PR 模板、贡献 / 安全 / 支持文档与仓库设置动作）。
14. `ux-fixes.md`：桌面体验与界面修正专题（设置页去页头、单实例、快捷面板移除、窗口记忆、关窗托盘、棋盘格）。
15. `import-confirm.md`：导入确认弹窗修正与版本号调整专题（弹窗新规格、重新选择语义、移动端高度、v0.1.1-beta.0）。
16. `ux-refine.md`：交互微调专题（导入 Toast、轻提示居中、移动端点按分享、收藏按钮与斜线图片框）。
17. `settings-options.md`：设置项与入口新增专题（预览框尺寸五档、开机自启动、Android 常驻通知）。

## 实现状态

- Flutter 工程已初始化（M1 骨架），应用 ID 为 `icu.namophice.littlememe`，目标平台 Windows + Android
- 已落地：应用外壳、暖橙主题、drift v1 表结构与 DAO、本地化（ARB）、启动引导、页面占位、语言与字体选择（T-F01–T-F08）
- 字体目录已建立：`assets/fonts/README.md`；Noto Sans SC 为默认字体，Iosevka Curly Medium 为可选字体
- 视觉重构已实施：`prism_ui` 迁移、8 套预设主题色、桌面分组侧栏 / 移动 dock、二次元 Logo（见 `visual-refresh.md`，86 测试全绿）
- **视觉迭代二已实施（2026-12-13）**：Logo 改蓝白猫脸全新构图、默认主题改 sky（`#4C9EEB`）、8 套预设保留、存量偏好不迁移；T-V10–T-V14 已完成，启动图标人工目检已于 2026-12-17 通过（`visual-refresh-2.md`）
- **导入流水线已实施**（2026-12-13）：扫描 → 单文件流水线 → 任务编排 → 四步向导 → 缩略图 → 启动自检 → 只读最小网格；全量 184 测试全绿；Windows 导入冒烟已于 2026-12-17 通过（`import.md`）
- **点击即复制 + 导入入口收敛已实施（2026-12-14）**：库页顶栏导入按钮移除（空状态引导保留）；网格单击复制原图（原文件字节 + PNG 兜底）；Windows/Android/Linux 统一 `super_clipboard`；197 测试全绿；T-CC06 真机粘贴暂未测，保留遗留（`click-copy.md`）
- **主页视觉微调已实施（2026-12-14）**：结果计数固定内容区右下角并升级字号/对比、移除主页可见「表情库」标题、顶部工具条整组控件加描边与圆角、网格瓦片 1 px 圆角描边（`library-polish.md`，T-L01–T-L05；实现偏差见其 §10）；双端浅 / 深目检已于 2026-12-17 通过
- **M3 浏览与整理已实施（2026-12-15）**：筛选与搜索接线（交集）、分页 120 自动加载、多选与批量操作、删除、收藏（不置顶/拆分收藏与取消收藏）、动图播放策略、标签管理、随机抽一张、瓦片附属交互与快捷键；实施拆分 T-M3-01–T-M3-12 全部完成（偏差映射与验证结果见 `library-organize.md` §11）
- **M4 取用已实施（2026-12-15）**：T-M4-01–08 落地——全局快捷键三件套（注册 / 录制改键 / 冲突提示）、置顶快捷面板（收藏优先 + 共享筛选 + 键盘导航 + 复制关闭）、关窗托盘驻留、Android 单张系统分享；实施记录 `take-out.md` §11；双端浅 / 深目检通过（2026-12-17），Windows M4 冒烟与 Android 分享走查暂未测（快捷面板与关窗开关口径已于 2026-12-17 被 `ux-fixes.md` 修订，见下）
- **导入入口与标签交互细节调整已实施（2026-12-17）**：导入入口移除来源选择弹层直连系统选择器（目录导入仅保留空库 / 引导）；标签颜色改程序按色相随机生成、取消自定义颜色与无颜色态、存量一次全量重随机（`schemaVersion` 1→2 迁移）；批量标签面板标签改胶囊流式排布（`interaction-refine.md`，实施记录见其 §11；双端浅 / 深目检通过）
- **设计清理与收尾决策已定稿（2026-12-17）**：四项延后设计移除（详情预览 / 840–1080 标签滑出面板 / Android SAF 目录导入 / Windows 拖出文件）、设置页「打开目录」按钮移除、库统计与清理移除、关于区「检查新版本」实现、删 5 个临时测试、新增 GitHub Actions CI、M5 待清理完成后启动（`cleanup.md`，T-CL02–T-CL07 待实施）
- **桌面体验与界面修正已实施（2026-12-17）**：设置页去页头、单实例（二次启动唤起已有实例）、快捷面板移除（快捷键改唤起主窗切表情库）、窗口位置 / 尺寸跨重启记忆、关窗固定托盘（移除设置开关）、所有透明图预览位浅色棋盘格；T-UX01–08 全部完成（`ux-fixes.md`）
- **导入确认弹窗修正与版本号已实施（2026-12-17）**：确认弹窗去 title / 来源（仅文件数 + 总大小、目录保留「包含子目录」开关）、按钮双排铺满、「重新选择」重开系统选择器、移动端高度自适应、版本号全处改 `v0.1.1-beta.0`；T-UX09–13 全部完成（`import-confirm.md`）
- **设置项与入口新增已定稿（2026-12-18，待实施）**：预览图片框尺寸五档（默认标准 = 现状，全局作用于所有图片预览位）、桌面开机自启动开关（默认关）、Android 前台服务 + 常驻通知栏（划掉后重建，局部推翻「不做前台服务」）；T-UX20–25 待实施（`settings-options.md`）
- **交互微调已定稿（2026-12-18，待实施）**：导入结果 Toast 化（废弃步骤 4 结果弹框，失败明细只进日志）、轻提示顶部水平居中、移动端点按瓦片改为系统分享、移除桌面悬停快捷条与右上角 ★ 收藏角标、改为瓦片右下角五角星收藏按钮回显状态、图片框背景改斜线纹（与 PNG 透明棋盘格并存，cover 铺满不变形）；T-UX14–19 待实施（`ux-refine.md`）
- 品牌显示名已统一为 `Little Meme`（D-033）：窗口标题 / 应用内名称 / Android / Web 均落地；应用 ID 与 `LittleMeme.exe` 不变（T-B01 已完成）
- 品牌资产已更新：新 SVG 与 Android/Windows/Web 图标已生成；旧资产归档于 `docs/design/archive/2026-12-12-brand-refresh/`
- 仓库根目录已就绪：`LICENSE`（GPL-3.0 全文）、`README.md`（中英双语）
- 单色托盘 Logo 已产出（`assets/branding/little_meme_logo_mono_*.png` 与 `little_meme_tray.ico`）；暂不产出：社交预览图（Q90）；CI 仍按 Q90 列入 T-CL06
- **GitHub 协作文档已产出（2026-12-17）**：`.github/ISSUE_TEMPLATE/`（bug / feature 表单 + `config.yml`）、`.github/PULL_REQUEST_TEMPLATE.md`、根 `CONTRIBUTING.md` / `SECURITY.md` / `SUPPORT.md`（中英双语）；`CONTRIBUTING.md` 暂不产出的旧口径由 `github-collab.md` D-GH02 覆盖 Q90；待办：仓库启用 Discussions、私密漏洞报告与 `bug` / `enhancement` 标签（T-GH06）
- 线框图为 ASCII 示意，后续可替换为 Figma / Excalidraw 稿
