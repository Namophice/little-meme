# LittleMeme 设计文档

本目录存放 LittleMeme 的需求与设计文档。需求访谈进行中，文档会持续演进。

| 文档 | 说明 | 状态 |
| ---- | ---- | ---- |
| [requirements.md](./requirements.md) | 需求文档（含决策记录 D-001 ~ D-031） | 草稿 · 第二轮访谈完成（Q1–Q39） |
| [data-model.md](./data-model.md) | 数据模型：存储布局、SQLite 表结构、核心查询、迁移与同步预留 | 初稿 · 含字体/语言偏好 |
| [architecture.md](./architecture.md) | 技术架构：选型、分层、导入流水线、平台集成、性能预算、里程碑 | 初稿 · 含字体/语言迭代 |
| [ui-design.md](./ui-design.md) | 界面与交互：双端布局、批量操作、导入流程、快捷面板、品牌与图标 | 初稿 · 含语言/字体选择 |
| [custom-fonts.md](./custom-fonts.md) | 自定义字体与首启语言/字体选择：字体来源、开发者字体、默认字体配置、回退与验收 | 访谈完成 · 待评审 |

## 阅读顺序

1. `requirements.md`：先看要做什么、为什么这么定。
2. `custom-fonts.md`：语言/字体专项需求与决策（可与 requirements 对照阅读）。
3. `data-model.md`：数据怎么存，决定了后面能否扩展。
4. `architecture.md`：怎么实现，包含风险与里程碑。
5. `ui-design.md`：用户看到与操作的细节。

## 实现状态

- Flutter 工程已初始化（M1 骨架），应用 ID 为 `icu.namophice.littlememe`，目标平台 Windows + Android
- 已落地：应用外壳、暖橙主题、drift v1 表结构与 DAO、本地化（ARB）、启动引导、页面占位
- 字体目录已建立：`assets/fonts/README.md`；Iosevka Curly Medium 已放入，作为可选字体
- 默认字体 Noto Sans SC 与字体加载实现待落地（见 `custom-fonts.md` 的任务拆分）
- 仓库根目录已就绪：`LICENSE`（GPL-3.0 全文）、`README.md`（中英双语）
- 图标 SVG 源文件已放入 `assets/branding/little_meme_logo.svg`（导出产物待发布阶段生成）
- 暂未产出：`CONTRIBUTING.md`、GitHub Actions 构建配置
- 线框图为 ASCII 示意，后续可替换为 Figma / Excalidraw 稿
