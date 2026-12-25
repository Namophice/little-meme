# LittleMeme 设计清理与收尾决策

> 日期：2026-12-17 · 状态：**已实施（T-CL02–CL07 完成；验收 AC-CL03 / AC-CL05 于 2026-12-25 通过）** · 来源：用户对「设计缺口盘点」逐项决定（两轮问答）
> 关联：`requirements.md`（Q82–Q90 / D-043–D-047）、`ui-design.md`（§4.1 / §5 / §6 / §9 / §14.4）、`architecture.md`（§12 / §14 / §15.3）
> 编号：Q-CL（澄清问题）、D-043–D-047（主决策）、T-CL（实施拆分）、AC-CL（验收）

## 1. 背景

用户要求盘点「目前还有哪些设计没有实现」，并对每一项给出处理决定。盘点发现三类：

1. **明确延后或未实现的设计**：详情预览、840–1080 px 标签滑出面板、Android SAF 目录导入、Windows 拖出文件、设置页「打开目录」占位、库统计与清理、检查新版本、M5 发布收尾；
2. **功能已实现但手工验收未走完**：Windows M4 冒烟、Android 分享与移动端走查、点击即复制真机粘贴；
3. **文档状态滞后**：`interaction-refine.md` / `requirements.md` §3.15 仍写「待实施」，`import.md` §2 REQ 状态未回写，`ui-design.md` §14 迭代二标注「待实施」，根 `README.md` M3/M4 未勾选，`docs/design/README.md` 仍称单色托盘 Logo 未产出。

## 2. 决定摘要（Q82–Q90 → D-043–D-047）

| 编号 | 主题 | 决定 |
| ---- | ---- | ---- |
| 详情预览 | 双击瓦片打开大图 + 操作 | **从设计中移除**（Q82 → D-043）；双击不再绑定行为 |
| 840–1080 标签滑出面板 | 图标轨旁可滑出标签面板 | **从设计中移除**（Q82 → D-043）；该档位仅 88 px 图标轨 |
| Android SAF 目录导入 | 目录导入（D-035） | **从设计中移除**（Q82 → D-043）；Android 仅多选文件 |
| Windows 拖出文件 | 瓦片拖出到其他应用（P1） | **从设计中移除**（Q82 → D-043） |
| 设置页「打开目录」 | 现仅横幅「将在 M5 实现」 | **移除按钮，仅保留数据目录路径展示**（Q83 → D-044） |
| 库统计与清理 | requirements §3.6 条目 | **从需求中移除**（Q84 → D-045）；孤儿文件清理继续由启动自检兜底 |
| 检查新版本 | requirements §4 可选链接 | **实现**：关于区新增一行，点击打开 GitHub Releases；新增 `url_launcher` 依赖（Q85 → D-046） |
| 文档状态回写 | 多处「待实施」滞后 | **全部按现状回写**（Q86 → D-047，本轮已完成） |
| 临时测试文件 | `test/tmp_*.dart` 5 个（`tmp_golden_test` 3 挂） | **全部删除**（Q87 → D-047） |
| 手工验收结果 | 见 §7 | Windows 导入冒烟通过、双端浅 / 深目检 + 启动图标目检通过；其余三项保留遗留（Q88 → D-047） |
| 英文 ARB 与体积 | custom-fonts §12 待办 | 英文 ARB 已审校可按现状定稿；安装包体积不实测、发布说明不注（Q89 → D-047） |
| M5 与仓库配套 | 发布时机、配套文档 / CI | M5 待本轮清理项完成后启动；仓库配套只产出 GitHub Actions CI（analyze + test）（Q90 → D-047） |

## 3. 「检查新版本」规格（T-CL04）

- **入口**：设置页「关于」分组新增一行「检查新版本」（ARB 键 `settingsCheckForUpdates`），位于版本号与开源许可证之间。
- **行为**：点击用系统浏览器打开 GitHub Releases 页面（`https://github.com/namophice/little-meme/releases`，实现时可与 `AppInfo.sourceUrl` 同源常量收敛）；打开失败时弹出轻提示（BannerHost，中英文案成对新增 ARB）。
- **依赖**：新增 `url_launcher`（Q85 已批准）；不联网查询版本号，不做应用内自动更新（requirements §4 口径不变）。
- **不涉及**：数据层、偏好键、数据库 schema；如测试需要可注入打开链接的替身。

## 4. 本轮文档回写清单（已完成）

- `requirements.md`：头部 Q1–Q90 / 2026-12-17；§3.1 目录导入措辞；§3.3 新增移除项条目；§3.6 设备注项；§3.13 非范围；§3.15 状态改「已实施」；§4 更新方式；Q82–Q90；D-043–D-047；§8 索引。
- `README.md`（本目录）：索引状态（interaction-refine → 已实施、新增 cleanup.md）；阅读顺序；实现状态与遗留修正；单色托盘 Logo / CI 说明。
- `interaction-refine.md`：头部状态、FR-IR01–03 状态、§11 人工目检记录。
- `import.md`：§2 REQ-IM-01..12 状态 → 已实施（2026-12-13）；§2.1 / §2.2 目录导入措辞。
- `ui-design.md`：§4.1 移除双击 / 拖动行；§5 840–1080 与返回键措辞；§6 改为已移除说明；§9 设置分组表；§10 原图丢失；§14 迭代二状态；§14.4 变更记录。
- `architecture.md`：选型表 / §7.4 / §11 风险 / §14.4 布局表 / §14.7 偏差 / §15.3；§12 M5 时机。
- `click-copy.md`、`library-organize.md`、`take-out.md`：详情预览 / 滑出面板 / SAF 目录导入的移除注记与被取代标注。
- `custom-fonts.md`：§12 验收清单（英文 ARB 定稿、体积项不做、真机验收备注）。
- 根 `README.md`：开发进度（M2 冒烟、M3/M4 打勾、M5 待启动）。
- `进展.md`：当前阶段、本轮产出、下一步。

## 5. 实施拆分（T-CL）

| 编号 | 内容 | 涉及 | 状态 |
| ---- | ---- | ---- | ---- |
| T-CL01 | 文档状态回写与移除项回写 | 设计文档 | 已完成（2026-12-17） |
| T-CL02 | 代码注释措辞同步（D-035 相关「Android 目录导入延期」→ 不提供目录导入；确认无详情预览 / 滑出面板 / 拖出残留引用） | `lib/features/import/domain/import_source.dart`、`lib/platform/file_picker_service.dart`、`lib/features/library/presentation/library_page.dart` 等注释 | 已实施（2026-12-24 静态复核无残留） |
| T-CL03 | 设置页移除「打开目录」行，删除 ARB 键 `settingsOpenDirectory` / `settingsOpenDirectoryComingSoon` 并重生成 l10n | `settings_page.dart`、`app_zh.arb` / `app_en.arb`、相关测试（如有） | 已实施（设置页仅展示路径，中英 ARB 无残留键） |
| T-CL04 | 「检查新版本」：新增 `url_launcher` 依赖；设置页关于分组新增一行；点击打开 GitHub Releases；失败轻提示；中英 ARB 成对 | `pubspec.yaml`、`settings_page.dart`、`AppInfo`、ARB、测试（fake 注入或平台服务） | 已实施（`settings_check_for_updates_test.dart` 覆盖成功与失败） |
| T-CL05 | 删除 `test/tmp_*.dart`（`tmp_brand_preview_test`、`tmp_golden_test`、`tmp_panel_seed_test`、`tmp_probe_test`、`tmp_semantics_probe_test` 共 5 个） | `test/` | 已实施（2026-12-24 扫描无 `tmp_*.dart`） |
| T-CL06 | 新增 GitHub Actions CI：`.github/workflows/test.yml`（可复用测试工作流），`check.yml` 仅 master push 触发调用；`release.yml` 打 tag 时先测后打包 | `.github/workflows/` | 已实施（三个工作流均存在；远端运行结果未核验） |
| T-CL07 | 验收：`flutter analyze` 干净、`flutter test` 全绿、设置页目检（浅 / 深）；文档无「待实施」残留 | — | ✅ 已完成（2026-12-24：analyze 无问题、351 测试全绿；设置页浅 / 深目检 2026-12-25 通过） |

优先级：T-CL02 / T-CL03 / T-CL05 / T-CL06 可并行 → T-CL04 → T-CL07。

## 6. 验收（AC-CL）

| 编号 | 场景 | 期望 |
| ---- | ---- | ---- |
| AC-CL01 | 检查设计文档 | 四项移除项不再以待办出现；文档状态均为已实施 / 已移除，无滞后「待实施」（除明确保留的手工遗留） |
| AC-CL02 | 打开设置页数据分组 | 仅展示数据目录路径，无「打开目录」按钮；ARB 中英两侧均已删除对应键且无未引用键 |
| AC-CL03 | 点击关于分组「检查新版本」 | 系统浏览器打开 GitHub Releases；失败时有轻提示；浅 / 深与中 / 英文案正常 |
| AC-CL04 | 运行 `flutter test` | 全绿（删除 5 个 tmp 测试后无 3 挂） |
| AC-CL05 | GitHub Actions | master push 触发 analyze + test 并通过；tag 发布时测试通过后才执行构建与 Release |
| AC-CL06 | 运行 `flutter analyze` | 干净 |

## 7. 手工验收结果与遗留（Q88）

| 项 | 状态 |
| ---- | ---- |
| Windows 导入冒烟 | ✅ 通过（2026-12-17） |
| 双端浅 / 深目检 + 启动图标目检 | ✅ 通过（2026-12-17） |
| Windows M4 冒烟（AC-M4-01/02/06/10） | ✅ 通过（2026-12-25） |
| Android 分享与移动端走查（AC-M4-07/10） | ✅ 通过（2026-12-25） |
| 点击即复制真机粘贴（T-CC06） | ✅ 通过（2026-12-25） |
| 设置页浅 / 深目检（AC-CL03） | ✅ 通过（2026-12-25）；「检查新版本」成功 / 失败路径已有 widget 测试 |
| GitHub Actions 远端运行（AC-CL05） | ✅ 通过（2026-12-25）；三个 workflow 文件已存在，远端运行已验证 |

### 7.1 实施复核记录（2026-12-24）

- T-CL02：目标注释已使用「Android 不提供目录导入（D-043）」，`lib/` 与 `test/` 扫描未发现「目录导入延期」或已移除功能的残留引用。
- T-CL03 / T-CL04：设置页数据分组仅有路径展示；关于区「检查新版本」调用注入式 `UrlLauncherService`，使用 `AppInfo.releasesUrl`，失败显示中英文案。
- T-CL05 / T-CL06：5 个临时测试均已不存在；`test.yml`、`check.yml`、`release.yml` 均在，`release.yml` 先调用测试门禁再构建产物。
- T-CL07：`flutter analyze` 无问题，全量 `flutter test` 351 条全绿；设置页浅 / 深人工目检与 GitHub 远端 CI 运行已于 2026-12-25 通过。
