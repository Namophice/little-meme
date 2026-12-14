# LittleMeme 设计文档

本目录存放 LittleMeme 的需求与设计文档。需求访谈已完成，文档进入设计与实施阶段。

| 文档 | 说明 | 状态 |
| ---- | ---- | ---- |
| [requirements.md](./requirements.md) | 需求文档（含决策记录 D-001 ~ D-037） | 草稿 · 访谈完成（Q1–Q55） |
| [data-model.md](./data-model.md) | 数据模型：存储布局、SQLite 表结构、核心查询、迁移与同步预留 | 初稿 · 含字体/语言偏好与缩略图时序 |
| [architecture.md](./architecture.md) | 技术架构：选型、分层、导入流水线、平台集成、性能预算、里程碑 | 初稿 · 含字体/语言、视觉重构与导入专题 |
| [ui-design.md](./ui-design.md) | 界面与交互：双端布局、批量操作、导入流程、快捷面板、品牌与图标 | 初稿 · 含字体/语言、视觉迭代与 Android 导入限制 |
| [import.md](./import.md) | M2 导入流水线：四步向导、扫描规则、单文件流水线、缩略图、错误码、验收与实施拆分 | ✅ 已实施 · T-IM-01..11 完成（2026-12-13） |
| [custom-fonts.md](./custom-fonts.md) | 自定义字体与首启语言/字体选择：字体来源、开发者字体、默认字体配置、回退与验收 | 访谈完成 · 已实现 |
| [visual-refresh.md](./visual-refresh.md) | 主题色预设、FlClash 预览版视觉风格、导航重构与二次元品牌图标：决策、规格、实施拆分与验收 | ✅ 已实施 · T-V01–T-V09 完成 |
| [visual-refresh-2.md](./visual-refresh-2.md) | 视觉迭代二：二次元蓝白 Logo 重构（FR-V04，D-V11/V13）与默认主题改 sky（FR-V05，D-V12/V14）：构图规格、主题设计、实施拆分 T-V10–T-V14 | ✅ 已实施 · T-V10–T-V14 完成（2026-12-13） |
| [click-copy.md](./click-copy.md) | 点击即复制与导入入口收敛：瓦片单击复制契约、`super_clipboard` 平台矩阵、轻提示、实施拆分 T-CC01–T-CC06 | ✅ 已实施 · T-CC01–05 完成，待手工冒烟（2026-12-14） |

## 阅读顺序

1. `requirements.md`：先看要做什么、为什么这么定。
2. `custom-fonts.md`：语言/字体专项需求与决策（可与 requirements 对照阅读）。
3. `visual-refresh.md`：主题色、视觉风格、导航重构与品牌图标的决策与规格；`visual-refresh-2.md` 为迭代二（蓝白 Logo + 默认 sky，部分替代迭代一）。
4. `import.md`：M2 导入流水线的实现级设计（先看范围与流程，再看模块与契约）。
5. `data-model.md`：数据怎么存，决定了后面能否扩展。
6. `architecture.md`：怎么实现，包含风险与里程碑。
7. `ui-design.md`：用户看到与操作的细节。

## 实现状态

- Flutter 工程已初始化（M1 骨架），应用 ID 为 `icu.namophice.littlememe`，目标平台 Windows + Android
- 已落地：应用外壳、暖橙主题、drift v1 表结构与 DAO、本地化（ARB）、启动引导、页面占位、语言与字体选择（T-F01–T-F08）
- 字体目录已建立：`assets/fonts/README.md`；Noto Sans SC 为默认字体，Iosevka Curly Medium 为可选字体
- 视觉重构已实施：`prism_ui` 迁移、8 套预设主题色、桌面分组侧栏 / 移动 dock、二次元 Logo（见 `visual-refresh.md`，86 测试全绿）
- **视觉迭代二已定稿待实施（2026-12-13）**：Logo 改蓝白猫脸全新构图、默认主题改 sky（`#4C9EEB`）、8 套预设保留、存量偏好不迁移；实施拆分 T-V10–T-V14 见 `visual-refresh-2.md`
- **导入流水线已实施**（2026-12-13）：扫描 → 单文件流水线 → 任务编排 → 四步向导 → 缩略图 → 启动自检 → 只读最小网格；全量 184 测试全绿；Windows 手工冒烟待执行（`import.md`）
- **点击即复制 + 导入入口收敛已实施（2026-12-14）**：库页顶栏导入按钮移除（空状态引导保留）；网格单击复制原图（原文件字节 + PNG 兜底）；Windows/Android/Linux 统一 `super_clipboard`；197 测试全绿，待手工冒烟（`click-copy.md`）
- 品牌显示名已统一为 `Little Meme`（D-033）：窗口标题 / 应用内名称 / Android / Web 均落地；应用 ID 与 `LittleMeme.exe` 不变（T-B01 已完成）
- 品牌资产已更新：新 SVG 与 Android/Windows/Web 图标已生成；旧资产归档于 `docs/design/archive/2026-12-12-brand-refresh/`
- 仓库根目录已就绪：`LICENSE`（GPL-3.0 全文）、`README.md`（中英双语）
- 暂未产出：`CONTRIBUTING.md`、GitHub Actions 构建配置、社交预览图与单色托盘 Logo
- 线框图为 ASCII 示意，后续可替换为 Figma / Excalidraw 稿
