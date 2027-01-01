# M4 取用（快捷面板 · 全局快捷键 · Android 分享）

> 日期：2026-12-15 · 状态：**已实施（2026-12-15，T-M4-01–08 落地，见 §11；双端浅 / 深目检已于 2026-12-17 通过；Windows M4 冒烟与 Android 分享走查 2026-12-25 通过）** · 来源：M4 里程碑需求澄清（3 轮）
> 编号：FR-M4（需求）、Q-M4（待确认）、D-M4（决策）、T-M4（实施拆分）、AC-M4（验收）、A-M4（假设）、R-M4（风险）
>
> **2026-12-18 注记（见 [ux-refine.md](./ux-refine.md) D-UX15）**：Android 分享**新增「移动端点按瓦片直接分享」入口**（分享原图文件，与多选操作条「分享」并存）；桌面端不提供分享入口的口径不变。
>
> **2026-12-26 注记（见 [v0.1.2-beta.0.md](./v0.1.2-beta.0.md) D-UX37）**：**移动端移除快捷键设置入口与相关唤起逻辑**（Android 设置页不显示快捷键分组、启动不注册全局快捷键 / 不执行快捷键唤起逻辑）；桌面端快捷键三件套（FR-M4-01 / FR-M4-02）与唤起主窗切表情库口径（`ux-fixes.md` FR-UX04）不变。
>
> **2027-01-01 修订（Issue #40 根因修复，见 [issue-49.md](./issue-49.md) §12.5，已实施）**：§12 分享前规格化的动图分支存在缺陷——`image` 包 4.13.1 的 `GifDecoder._decodeImage` 在**帧子矩形超出逻辑屏幕**（`x + w > 逻辑宽 || y + h > 逻辑高`）时返回 `null`，`_decode` 随即 `break` 只保留已解出的帧，导致 `img.decodeGif(source)` 对真正的多帧 GIF 只返回 1 帧；旧代码据此走「标为动图但实际单帧」的静态分支，把动图**转成单帧 PNG 发出去**，即 Issue #40「移动端分享 gif 到聊天软件后实际发送的是静图」。修复：`_normalizeGif` 改用 `GifDecoder().startDecode` 取真实帧数 / 逻辑屏幕尺寸 / 帧时长（`GifInfo` 与 `GifImageDesc` 均公开）判定是否达标；若描述符声明多帧却无法解出全部帧，返回 `failed` 让调用方**回退分享原图**（仍是动图），绝不再产出静态图；GIF 是否动图的判定改为**以文件内容魔数 `GIF8` 为准**，不依赖库内 `isAnimated`。真正的单帧 GIF 行为不变。链路末端核对结论：`ShareOutcome.original` / `originalFallback` 均直接分享原图路径，临时副本扩展名与 `shareMimeTypeForPath` 均保持 `gif` / `image/gif`。落地文件：`lib/core/image/share_normalizer.dart`；回归测试 `test/core/share_gif_regression_test.dart` 与 `test/takeout/share_service_test.dart`。
>
> **2026-12-30 修订（Issue #40 / #41）**：§4.4 的「分享原图文件、不做转码」改为**分享前规格化**（原图永不改动，只发 `<root>/tmp/share/` 下的临时副本）；R-M4-04 的缓解措施改写，新增 D-M4-09 / D-M4-10 / D-M4-11；AC-M4-07 / AC-M4-10 补充验收口径。详见 §4.4、§2.1、§7。
>
> **2026-12-17 取代注记（见 [ux-fixes.md](./ux-fixes.md)）**：FR-M4-03 / FR-M4-04（快捷面板）已被 D-UX03 **移除**；FR-M4-05 的「可改回退出」开关部分被 D-UX06 取代（关窗固定进托盘，移除 `close_to_tray` 设置开关）；§4.2 状态机、§4.3 托盘开关、§5 面板模块与 AC-M4-01/03/04/05/06 口径按 ux-fixes.md 修订；FR-M4-01/02（快捷键三件套）、FR-M4-06/07（Android 分享）仍有效。

## 1. 需求解析

### 1.1 背景与目标

M3 已交付浏览与整理，库内「点击即复制」（`click-copy.md`）也已落地；但取用仍要求用户
先打开主窗口、找到图、再点击。M4 的目标是缩短取用路径：

- **桌面**：任意场景按全局快捷键 → 置顶小面板 → 选中即复制并关闭，回到聊天窗口直接粘贴（Q7b / D-011）。
- **移动**：库内把表情通过系统分享直接发到微信 / QQ 等（Q7 / D-010）。
- **成功指标**：从按快捷键到复制完成 ≤ 2 次操作；Android 单张分享一键直达系统分享面板。

### 1.2 候选功能点清单（先粗后细）

| # | 候选 | 来源 | 初判 |
| - | ---- | ---- | ---- |
| 1 | Windows 全局快捷键注册（默认 `Ctrl+Shift+M`） | Q18 / D-023 | P0 |
| 2 | 快捷面板：独立置顶悬浮小窗，选中即复制并关闭 | Q7b / D-011、Q-M4-01 | P0 |
| 3 | 快捷键录制式自定义 + 冲突提示 | Q18 / D-023、Q-M4-02 | P0 |
| 4 | 面板内收藏优先展示 | requirements §3.4、D-039 | P0 |
| 5 | Android 系统分享（库内 → 微信 / QQ，**仅单张**） | Q7 / D-010、Q-M4-05 | P0 |
| 6 | 悬停快捷条 / 右键菜单「分享」项接入（M3 预留，A-M3-11） | library-organize §2.10 | P1 · 桌面不显示（A-M4-02） |
| 7 | 面板内搜索 / 标签筛选 | Q-M4-04 | P0 · 确认纳入 |
| 8 | 接收其他 App「分享到 Little Meme」导入 | 推导 | ⛔ 非范围（D-M4-03） |

### 1.3 已有约束与复用

- 复制契约不变：`PlatformServices.copyImage`（原文件字节 + PNG 兜底，`click-copy.md` D-C02）。
- 快捷面板选中后**复制并关闭**，不做模拟自动粘贴（D-011，不可回退）。
- 剪贴板平台矩阵已含 Windows / Android / Linux（D-C04）。
- Android 不提供目录导入（2026-12-17 从设计移除，D-043）与本专题无冲突；「分享进来导入」已确认不做（D-M4-03）。

### 1.4 隐含假设（已确认或登记，见 §8 A-M4）

- A-M4-01：Linux 热键尽力注册、不作验收（D-002）。
- A-M4-02：分享入口仅 Android（Q-M4-05 选 C 未指明平台，按里程碑口径收口）。
- A-M4-03：面板不提供管理操作（多选 / 删除 / 标签编辑）。
- A-M4-04：面板与库页共享筛选状态，仅叠加收藏优先展示排序。
- A-M4-05：托盘图标复用既有单色品牌图。

## 2. 澄清记录（Q-M4）

| 编号 | 问题 | 候选答案 | 结论 |
| ---- | ---- | ---- | ---- |
| Q-M4-01（Q69） | 全局快捷键唤起的「表情面板」形态？ | A 独立置顶悬浮小窗（与主窗口解耦）；B 唤起主窗口选择态；C 托盘常驻 + 主窗口 | ✅ 选 A（D-M4-01）：最贴合 Q7b「唤起即选图即用」，主窗口未开也能用 |
| Q-M4-02（Q70） | 快捷键「可自定义 + 冲突提示」是否纳入 M4？ | A 纳入：注册 + 录制 + 冲突提示一起交付；B 仅默认键 + 冲突提示，录制延后 | ✅ 选 A（D-M4-02）：三者配套才兑现 Q18 承诺，避免半成品 |
| Q-M4-03（Q71） | Android 系统分享的范围？ | A 只做出站分享（库内→微信/QQ）；B 出站 + 接收分享导入；C 只做接收导入 | ✅ 选 A（D-M4-03）：贴合 Q7 与「取用」定位，反向接收导入留后续 |
| Q-M4-04（Q72） | 快捷面板内容与交互范围？ | A 收藏优先 + 标签筛选 + 搜索 + 键盘导航；B 仅收藏优先最近 N 张；C 完整库页能力 | ✅ 选 A（D-M4-04）：一次唤起即可定位，与库页共享筛选状态 |
| Q-M4-05（Q73） | 系统分享的入口与对象范围？ | A 仅 Android、单张 + 多选；B 双端都提供；C 仅单张分享 | ✅ 选 C（D-M4-05）：只支持单张分享，多选不提供 |
| Q-M4-06（Q74） | 主窗口关闭时应用怎么处理（快捷键需随时可用）？ | A 关窗即最小化到托盘（可设置改回退出）；B 关窗即退出；C 按快捷键开关条件驻留 | ✅ 选 A（D-M4-06）：全局快捷键类工具的常规形态 |
| Q-M4-07（Q75） | 快捷面板用什么窗口机制实现？ | A 单窗口形态切换（常规 ↔ 无边框置顶小面板）；B 真独立第二窗口 | ✅ 选 A（D-M4-07）：行为等价、状态天然共享，避开 Flutter Windows 多窗口不稳定 |

### 2.1 决策记录（D-M4）

| 编号 | 决策 | 背景 | 被否选项与原因 |
| ---- | ---- | ---- | ---- |
| D-M4-01 | 快捷面板为无边框、置顶、居中偏上的小面板，选中即复制并关闭 | Q7b / D-011 要求「唤起即选图即用」 | B 唤起主窗口选择态：唤起重、不像面板；C 托盘+主窗口：与面板直觉差距最大 |
| D-M4-02 | M4 交付默认键注册 + 设置页录制式自定义 + 冲突提示三件套 | Q18 / D-023 已承诺「可自定义」 | B 仅默认键+提示：「改键」落空，半成品 |
| D-M4-03 | Android 分享只做出站（库内→微信/QQ），不做「分享到 Little Meme」接收导入 | Q7 / D-010 与 M4「取用」定位 | B 双向：需改导入入口筛选，范围失控；C 只做接收：与 Q7 相悖 |
| D-M4-04 | 面板内容 = 收藏优先排序 + 与库页共享的标签筛选/搜索 + 键盘导航 | Q-M4-04 选定的完整取用形态 | B 仅最近 N 张：库大时取用效率低；C 完整库页：小窗拥挤、耦合高 |
| D-M4-05 | 分享仅支持单张，多选不提供分享 | Q-M4-05 用户选定 | A 单张+多选、B 双端：范围更大（用户主动收窄） |
| D-M4-06 | 关闭主窗口默认最小化到托盘，设置可改回直接退出 | 全局快捷键必须进程存活 | B 关窗即退出：快捷键随窗口失效；C 条件驻留：分支与设置项更复杂 |
| D-M4-07 | 面板用单窗口形态切换实现（`window_manager` 调整帧/置顶/尺寸/位置） | Flutter Windows 多窗口 API 不稳定 | B 真第二窗口：原生窗口代码 + 双窗口状态同步成本高；行为与 A 等价 |
| D-M4-09 | 分享前规格化：原图永不改动，只发 `<root>/tmp/share/` 下的临时副本；动图压进可动规格（≤1000px / ≤1 MiB / ≤200 帧 / ≤10 秒），静态图超 1920px 或 3 MiB 才压缩；不超规格零拷贝直发原图（Issue #40 / #41） | 微信以图片形式发 GIF 有宽高与体积上限，原生表情制备限制更严，超限即回退静图；应用侧原图直发无法规避接收端降级 | 分享原图不做任何处理（现状，用户仍发不出动图）；改库内原图（不可接受）；额外提供「以文件形式分享」入口（多一个入口与文案，列为后续备选） |
| D-M4-10 | 规格化阈值集中在 `lib/core/image/share_policy.dart` 一处，来自公开实测与聊天软件表情制备限制的公开资料（非官方文档），便于真机校准 | 阈值会随对方版本变化，分散硬编码无法调整 | 在各处硬编码阈值（难以校准） |
| D-M4-11 | 规格化失败或文件超处理上限（动图 >20 MiB）时**回退分享原图**并提示「聊天软件可能显示为静图」 | 分享不能因为压缩失败而整体不可用；用户仍拿到原图，只是可能降级 | 失败即中止分享（体验更差）；静默回退不提示（用户不知道为何变静图） |

## 3. 需求条目（FR-M4）

| 编号 | 需求 | 优先级 | 来源 | 状态 |
| ---- | ---- | ---- | ---- | ---- |
| FR-M4-01 | 全局快捷键注册：默认 `Ctrl+Shift+M`，启动即注册，注册失败不崩溃 | P0 | Q18、D-023、Q-M4-02 | ✅ 已实施（2026-12-15） |
| FR-M4-02 | 快捷键自定义：设置页录制式改键、冲突提示、恢复默认、偏好持久化 | P0 | Q18、D-023、Q-M4-02 | ✅ 已实施（2026-12-15） |
| FR-M4-03 | 快捷面板形态：无边框置顶小面板、单窗口形态切换、失焦 / Esc 隐藏、复制后关闭 | P0 | Q7b、D-011、Q-M4-01、Q-M4-07 | ✅ 已实施（2026-12-15） |
| FR-M4-04 | 面板内容：收藏优先排序 + 与库页共享的标签筛选 / 搜索 + 键盘导航 + 选中即复制原图 | P0 | requirements §3.4、Q-M4-04 | ✅ 已实施（2026-12-15） |
| FR-M4-05 | 托盘驻留：关窗默认最小化到托盘（可改回退出）、托盘菜单打开 / 退出 | P0 | Q-M4-06 | ✅ 已实施（2026-12-15） |
| FR-M4-06 | Android 单张系统分享：多选操作条「分享」（仅 1 张可用）、原图文件分享、失败提示 | P0 | Q7、D-010、Q-M4-05 | ✅ 已实施（2026-12-15） |
| FR-M4-07 | 悬停快捷条 / 右键菜单「分享」项收口：桌面不显示（M3 预留 A-M3-11 按此闭合） | P1 | library-organize §2.10、A-M4-02 | ✅ 已实施（2026-12-15） |

## 4. 交互与功能规格

### 4.1 全局快捷键

- 默认 `Ctrl+Shift+M`（D-023）；应用启动时注册，设置变更后即时重注册。
- 录制式自定义：设置页点「录制」→ 捕获「修饰键 + 主键」组合并回显；纯修饰键（如只按 Ctrl）不接受。
- 冲突处理：注册失败（被占用 / 系统保留）→ 设置页红字提示「快捷键被占用，请更换」，**旧键继续生效**，不崩溃不阻塞启动。
- 持久化：偏好键 `settings.hotkey_combo`（`shared_preferences`；2026-12-15 统一 `settings.` 前缀），默认值 `AppConfig.defaultHotkeyCombo`（同 Q39 口径：不覆盖已有用户选择）。
- 平台：Windows 为验收平台；Linux 尽力注册、不作验收（A-M4-01）；Android 不涉及。

### 4.2 快捷面板

- **形态**：无边框、置顶、居中偏上，默认约 480 × 640（按屏高自适应）；D-M4-07 单窗口形态切换。
- **唤起**：全局快捷键 toggle；主窗口可见时按快捷键同样切到面板形态（不叠加双窗）。
- **内容**：顶部搜索框 + 标签快速筛选 chips（与库页共享 `libraryFilterControllerProvider`）+ 结果计数 + 网格；网格强制**收藏优先**（`favorited_at` 非空在前，其后按导入时间倒序），不写回库页排序（A-M4-04）。
- **操作**：方向键移动焦点、`Enter` / 单击复制选中项、`Esc` 隐藏；复制走既有 `PlatformServices.copyImage` 契约（原文件字节 + PNG 兜底）+ 轻提示，完成后关闭面板（D-011）。
- **关闭**：复制完成、`Esc`、窗口失焦 → 隐藏面板；唤起前主窗口可见则恢复常规形态，否则保持托盘隐藏。
- **不做**：多选、删除、标签编辑等管理操作（A-M4-03，管理仍在库页）。

```mermaid
stateDiagram-v2
    [*] --> normal: 启动
    normal --> panel: 按快捷键
    panel --> normal: Esc / 失焦 / 复制完成（唤起前主窗可见）
    normal --> hidden: 关窗（close_to_tray = 开）
    panel --> hidden: 关窗 / 复制完成（唤起前主窗不可见）
    hidden --> panel: 按快捷键
    hidden --> normal: 托盘「打开主窗口」
    normal --> [*]: 托盘「退出」/ close_to_tray = 关时关窗
    hidden --> [*]: 托盘「退出」
```

### 4.3 托盘驻留

- 关闭主窗口默认最小化到托盘（偏好键 `settings.close_to_tray`，默认开）；设置页提供「关闭窗口时最小化到托盘」开关，关闭后关窗即退出。
- 托盘左键 / 双击 → 打开主窗口；右键菜单：打开主窗口 / 退出。
- 退出路径：托盘「退出」，或关闭托盘开关后关窗；无其他隐藏退出口。

### 4.4 Android 系统分享

- **入口**：多选操作条「分享」，**仅选中 1 张时可用**（多于 1 张灰显，口径同「复制」）；桌面右键菜单与悬停快捷条不显示分享项（A-M4-02，闭合 M3 预留 A-M3-11）。2026-12-18 起另增「移动端点按瓦片直接分享」入口（见 [ux-refine.md](./ux-refine.md) D-UX15），两个入口共用同一分享服务。
- **内容（2026-12-30 修订，Issue #40 / #41）**：分享**前先规格化**，经系统分享面板发到微信 / QQ 等：**原图永不改动**，需要规格化时只发送 `<root>/tmp/share/` 下的临时副本，分享面板拉起后即删除（失败仅记日志，另有启动 / 下次分享清理兜底）；不超规格时**零拷贝直接分享原图**。
  - **动图（真 GIF 动图）**：压进聊天软件的可动规格——最长边 ≤ 1000 px、体积 ≤ 1 MiB、帧数 ≤ 200、总时长 ≤ 10 秒；做法为等比缩放阶梯（1000 → 768 → 512 → 384 → 256）+ 必要时抽帧（被跳过帧的延时累加到保留帧，总时长不变）+ GIF 重编码，逐档校验体积直到达标。
  - **静态图**：最长边 > 1920 px 或体积 > 3 MiB 才压缩（等比缩到 1920 内、质量 85）；带透明保持 PNG，不透明走 JPEG。
  - **不处理**：APNG / 动态 WebP 的动图规格化；动图原文件 > 20 MiB（避免解码全部帧的内存峰值）。
  - **失败回退**：规格化失败（解码失败 / 压不进规格 / 超处理上限）时**回退分享原图**并轻提示「压缩失败，已分享原图，聊天软件可能显示为静图」（ARB 中英成对）；系统分享本身失败仍按既有三类文案提示。
  - **临时副本位置**：`<root>/tmp/share/<code>.<ext>`，保留原文件名与扩展名；**绝不放入 share_plus 的 `cache/share_plus`**（其复制逻辑会对已在目录内的源文件抛 IOException）。
  - **MIME 显式声明**：Android 端按扩展名显式给出 `image/gif` / `image/png` / `image/jpeg` / `image/webp`（未知为 `application/octet-stream`），不再依赖插件按路径推导。
- **失败**：无可用分享目标 / 文件不可读 → 轻提示，文案入 ARB（中英成对）。

## 5. 模块划分与接口契约

### 5.1 新增依赖（实施时锁精确版本）

| 依赖 | 用途 | 备注 |
| ---- | ---- | ---- |
| `hotkey_manager`（候选） | Windows 全局热键注册 | 候选名，实施时按维护活跃度定稿 |
| `tray_manager`（候选） | 托盘图标与菜单 | 同上 |
| `share_plus` | Android 系统分享 | 稳定主流方案 |
| `window_manager` | 帧 / 置顶 / 尺寸 / 位置控制 | 若既有工程已引入则复用（实施时确认） |

### 5.2 模块与职责

```text
lib/features/takeout/
  panel_page.dart                # 快捷面板 UI（搜索 + chips + 网格 + 键盘导航）
  panel_controller.dart          # 面板筛选展示态、焦点、复制关闭编排
lib/platform/
  hotkey_service.dart            # 全局热键注册 / 注销 / 冲突语义
  tray_service.dart              # 托盘图标 / 菜单 / 打开与退出回调
  window_mode_service.dart       # normal ↔ panel ↔ hidden 形态切换与 bounds 还原
  （PlatformServices 扩展）shareImage(filePath)   # 系统分享
lib/app/settings/                # 设置页：快捷键录制控件 + 托盘开关
```

> 实施落位（2026-12-15）：按仓库 feature 子目录惯例拆为
> `lib/features/takeout/{application,presentation}/`（panel_controller / hotkey_controller /
> window_mode_controller / panel_page），录制控件在
> `lib/features/settings/presentation/hotkey_recorder_dialog.dart`，服务接线在
> `lib/app/app_root.dart`；详见 §11 偏差 1。

依赖方向：`features/takeout` → `platform` 抽象 → 平台实现；与 `features/library` 共享筛选 provider 与 `copyImage` 契约，不反向依赖库页 UI。

### 5.3 接口语义

| 契约 | 输入 / 输出 | 错误语义 | 幂等 / 时序 |
| ---- | ---- | ---- | ---- |
| `HotkeyService.register(combo) → Future<bool>` | 组合键字符串；true = 成功 | false = 冲突，UI 提示并保留旧键 | 重复注册同一组合幂等 |
| `HotkeyService.onPressed` | 无参回调 → 面板 toggle | — | 面板已打开时再按 = toggle 关闭回唤起前形态（2026-12-15 确认口径） |
| `WindowModeService.enterPanel() / exitPanel() / hideToTray()` | 无参；进入前保存 bounds 与最大化态 | 保存 / 还原失败记日志，不阻塞 | 连续 enter 幂等 |
| `PlatformServices.shareImage(path) → Future<void>` | 原图绝对路径 | `UnsupportedError`（非 Android）/ `FileSystemException` / 其他，分类文案同 `copyImage` | 单次调用；进行中重复点击忽略 |
| 偏好 `settings.hotkey_combo` / `settings.close_to_tray` | string / bool | 缺键回退默认（同 Q39） | 启动读取，变更即写 |

## 6. 实施拆分（T-M4）

| 拆分 | 内容 | 依赖 |
| ---- | ---- | ---- |
| T-M4-01 | 依赖引入与平台服务骨架：hotkey / tray / windowMode / share 四个服务抽象 + 三端工厂 + fake 单元测试 | — |
| T-M4-02 | 托盘与关窗行为：`close_to_tray` 偏好、关窗拦截、托盘菜单、退出路径 | T-M4-01 |
| T-M4-03 | 全局热键注册与冲突提示：默认键启动注册、失败提示、重注册 | T-M4-01 |
| T-M4-04 | 设置页录制式自定义：捕获控件、校验、恢复默认、`hotkey_combo` 持久化 | T-M4-03 |
| T-M4-05 | 面板形态状态机：enterPanel / exitPanel / hideToTray、bounds 还原、失焦与 Esc | T-M4-01、T-M4-02 |
| T-M4-06 | 面板内容：收藏优先网格、共享筛选 / 搜索、键盘导航、选中复制关闭 + 单元 / widget 测试 | T-M4-05、T-M4-03 |
| T-M4-07 | Android 分享：操作条入口（单张口径）、`shareImage` 接线、失败提示、ARB 中英成对 | T-M4-01 |
| T-M4-08 | 验收：`flutter analyze` 干净、全量 `flutter test` 全绿、1 万种子面板查询冒烟、双端手工走查 | T-M4-02–07 |

优先级：T-M4-01 为地基；T-M4-02 / 03 / 05 可并行；再 T-M4-04 / 06 / 07；最后 T-M4-08。

> 实施状态：T-M4-01–08 已于 2026-12-15 执行完成（T-M4-08 自动化部分完成，手工尾巴见 §11.2）。

## 7. 验收标准（AC-M4）

| 编号 | 场景 | 期望 |
| ---- | ---- | ---- |
| AC-M4-01 | Given 应用运行（主窗可见或已隐藏到托盘），When 按 `Ctrl+Shift+M`，Then 无边框置顶小面板居中偏上出现；再按一次隐藏 |
| AC-M4-02 | Given 设置页把快捷键改为 `Ctrl+Alt+P`，Then 立即生效；Given 新键被占用，Then 提示「被占用」且旧键继续生效 |
| AC-M4-03 | Given 面板内选中一张（`Enter` 或单击），Then 复制**原图** + 轻提示 + 面板关闭；复制失败按三类文案提示 |
| AC-M4-04 | Given 库内含收藏表情，Then 面板网格收藏优先；Given 面板输入搜索 / 点选标签，Then 结果与库页同一筛选状态、取交集 |
| AC-M4-05 | Given 面板打开，When 方向键移动 / `Esc` / 窗口失焦，Then 分别移动焦点 / 隐藏；唤起前主窗口可见时关闭面板恢复主窗口 |
| AC-M4-06 | Given `close_to_tray` = 开，When 关闭主窗口，Then 应用驻留托盘且快捷键仍可用；托盘「退出」后快捷键失效；开关关闭后关窗即退出 |
| AC-M4-07 | Given Android 多选仅 1 张，Then 操作条「分享」可用 → 系统分享面板带出该图（**不超规格时为原图**）；Given 选中多于 1 张，Then 分享灰显 |
| AC-M4-07b | Given 分享超大 GIF（最长边 >1000px 或体积 >1 MiB），Then 发出的是规格化副本（仍可解码、帧数 >1、最长边 ≤1000、体积 ≤1 MiB、扩展名仍为 `.gif`）且原图未被改动；Given 分享超大静态图（最长边 >1920px 或体积 >3 MiB），Then 压缩后发出、体积下降；Given 规格化失败，Then 回退原图并提示「聊天软件可能显示为静图」（Issue #40 / #41） |
| AC-M4-08 | Given 桌面端，Then 右键菜单与悬停快捷条均不显示「分享」项 |
| AC-M4-09 | Given 1 万条种子数据，Then 面板筛选 / 搜索 / 收藏优先查询无全量加载；`flutter analyze` 干净、全量 `flutter test` 全绿 |
| AC-M4-10 | 手工：Windows 真实占用键冲突提示、托盘开关与退出、置顶与失焦；Android 真机分享到微信 / QQ 成功，且动图以动图形式送达（微信 / QQ / TIM 各发一次「规格化副本」与「原图」作对比，据此校准 `share_policy.dart` 阈值） |

## 8. 假设与风险（A-M4 / R-M4）

| 编号 | 假设 | 影响面 |
| ---- | ---- | ---- |
| A-M4-01 | Linux 全局热键尽力注册，不作验收（本期验收平台 Windows + Android，D-002）——**2026-12-28 被 D-PKG-01 / D-PKG-08 取代**：Linux / macOS 以实验性支持交付、按 CI 验收 | 热键平台矩阵 |
| A-M4-02 | Q-M4-05 选 C「仅单张」未指明平台，按 M4 里程碑口径**仅 Android 提供分享入口**，桌面不显示分享项 | 分享入口范围；若需 Windows 分享可后续追加 |
| A-M4-03 | 面板不提供多选 / 删除 / 标签编辑，管理操作仍在库页 | 面板功能边界 |
| A-M4-04 | 面板与库页共享筛选状态，仅在面板侧叠加「收藏优先」展示排序，不写回库页 | 状态归属 |
| A-M4-05 | 托盘图标复用既有单色品牌图（T-V11 mono 版） | 品牌资产 |

| 编号 | 风险 | 缓解 |
| ---- | ---- | ---- |
| R-M4-01 | 全局热键被占用 / 与 IME、其他软件冲突 | 注册失败明确提示 + 引导换键；启动重试；旧键兜底 |
| R-M4-02 | 托盘在部分桌面环境行为不一致 | Windows 为验收平台；Linux 不作验收（A-M4-01） |
| R-M4-03 | 单窗口形态切换丢失窗口位置 / 最大化状态 | 进入面板前保存 bounds，退出时还原；失败记日志不阻塞 |
| R-M4-04 | 目标 App 对动图分享降级（微信以图片形式发 GIF 有尺寸 / 体积上限，原生表情制备限制更严） | **2026-12-30 改写**：分享前把动图压进可动规格（D-M4-09），静态图超门槛即压缩，规格化失败回退原图并提示（D-M4-11）；阈值集中一处便于真机校准（D-M4-10） |
| R-M4-05 | 置顶面板与全屏应用抢焦点 | 失焦即隐藏 + `Esc`；面板不抢主窗口焦点恢复 |

## 9. 非范围

- 模拟自动粘贴（D-011 明确排除）。
- 接收其他 App「分享到 Little Meme」导入（D-M4-03，留后续里程碑）。
- 多选批量分享、Windows / 桌面端分享入口（D-M4-05 / A-M4-02）。
- 复制（剪贴板）链路与导入 / 缩略图流程不做规格化（本次范围仅系统分享，2026-12-30）。
- APNG / 动态 WebP 的动图规格化、库内原图重编码、`maxConcurrent` 调整、任何数据库 schema 变更（2026-12-30）。
- 真独立第二窗口（D-M4-07）。
- Android 全局快捷键 / iOS / macOS（本期平台仅 Windows + Android，D-002）。
- 详情预览、840–1080 滑出面板、SAF 目录导入（已于 2026-12-17 从设计中移除，D-043）。

## 10. 恢复方式

- 提出调整时直接引用编号（`Q-M4-*` / `D-M4-*` / `FR-M4-*` / `T-M4-*`）；
- 实施按 §6 顺序执行，完成后在本文件与 `进展.md` 追加实施记录。

## 11. 实施记录（2026-12-15，T-M4-01–08）

> FR-M4-01–07 全部落地；自动化验证与手工验收均已完成（2026-12-25，见 §11.2）。

| 拆分 | 状态 | 落点 |
| ---- | ---- | ---- |
| T-M4-01 | ✅ | `lib/platform/{hotkey_service,tray_service,window_mode_service}.dart` + 三端工厂/provider；Android `shareImage`（share_plus 原图文件）；`test/support/takeout_test_fakes.dart` |
| T-M4-02 | ✅ | `settings.close_to_tray` 偏好、`WindowModeController.handleCloseRequest` 关窗分流、托盘菜单（`AppRoot` 接线，退出顺序：注销热键 → 销毁托盘 → 退出窗口） |
| T-M4-03 | ✅ | `HotkeyController.registerInitial` 启动注册（失败不崩不阻塞）；`DesktopHotkeyService.register` 冲突返回 false 保留旧键 |
| T-M4-04 | ✅ | `hotkey_recorder_dialog.dart`（修饰键 + 主键捕获、纯修饰键等待、Esc 取消）；设置页动态显示 / 录制 / 恢复默认 / 冲突红字；`settings.hotkey_combo` 持久化 |
| T-M4-05 | ✅ | `window_mode_controller.dart` 状态机 + `DesktopWindowModeService`（bounds / 最大化保存还原、无边框置顶、失焦隐藏） |
| T-M4-06 | ✅ | `panel_controller.dart`（独立分页 120/页 + `watchFavoritesFirstPage`）；`panel_page.dart`（搜索 / chips / 计数 / 键盘导航 / 复制成功关面板） |
| T-M4-07 | ✅ | `MultiSelectBar`「分享」（仅 Android、仅 1 张、进行中守卫）；`showShareFeedback` 三类失败文案；ARB 中英成对 |
| T-M4-08 | ✅ | analyze 干净、全量 319 测试通过（M4 新增 57）、1 万条种子冒烟通过；构建冒烟与手工走查见 §11.2（手工验收 2026-12-25 通过） |

### 11.1 与设计的偏差

1. **目录落位**：`features/takeout` 按仓库惯例拆 `{application,presentation}/`（§5.2 原为扁平示意）；新增 `hotkey_controller.dart`（§5.2 未列）与 `app_root.dart`（服务接线 + 面板形态根壳）。
2. **window_manager 选型**：0.7.2 的 legacy 桥已 `@Deprecated`，改用 nativeapi 新 API（`Window.bounds/titleBarStyle/setFrameless/isAlwaysOnTop` + `WindowCloseRequestedEvent.request.cancel()`）；`main.dart` 无需 ensureInitialized 类初始化。
3. **托盘图标**：tray_manager 以 `LoadImage(IMAGE_ICON)` 从 `flutter_assets` 加载，Windows 图标为新增生成资产 `assets/branding/little_meme_tray.ico`（`tool/generate_icons.dart` 新增输出）；Linux 用 mono 白色 PNG（A-M4-05）。
4. **默认快捷键单一来源**：`AppConfig.defaultHotkeyCombo = 'ctrl+shift+m'`（§4.1「默认值走 app_config.dart」的落地）。
5. **面板计数**复用 `libraryResultCountProvider`（同筛选口径），不另建 panelResultCountProvider。
6. `showCopyFeedback` 返回 `Future<bool>`（复制成功才关面板，FR-M4-03）；既有调用方不受影响。
7. 面板键盘导航用固定列数 + 确定性行高（`SliverGridDelegateWithFixedCrossAxisCount`）实现方向键移动与滚动定位。
8. **Linux 构建豁免**：tray_manager Linux 实现调用 ayatana 兼容层已弃用的 `app_indicator_*`（`-Werror` 下编译失败），`linux/CMakeLists.txt` 仅对 `tray_manager_plugin` 目标加 `-Wno-deprecated-declarations`（自家代码保持 `-Wall -Werror`）；Linux 构建需系统包 `libayatana-appindicator3-dev`（或 `libappindicator3-dev`），Windows 不受影响。

### 11.2 验证与遗留

- `flutter analyze` 干净；`flutter test` 319 通过（3 失败为既有 `tmp_golden_test` 基线缺失，与 M4 无关）；M4 新增测试 57 项。
- 1 万条种子冒烟：面板首屏 120 条 16 ms、计数 3 ms、全量 45 ms（SQL LIMIT 限定，无全量加载，AC-M4-09）。
- `flutter build linux --debug` 通过（用户安装 `libayatana-appindicator3-dev` 后重跑；tray_manager 弃用告警豁免见 §11.1 偏差 8）。
- 手工验收：Windows（AC-M4-01/02/06/10：占用冲突提示、录制生效、托盘驻留 / 退出、置顶 / 失焦 / 最大化还原）与 Android（AC-M4-07/10：单张分享微信 / QQ、多张灰显）已于 2026-12-25 通过。
- 2026-12-17 确认（Q88）：双端浅 / 深目检已通过；当时保留的 Windows M4 冒烟与 Android 分享走查遗留已于 2026-12-25 补验通过。

## 12. 分享前规格化实施记录（2026-12-30，Issue #40 / #41）

> 本记录对应 2026-12-30 修订：#40「分享 GIF 到聊天软件后变成静图」、#41「分享图片尺寸偏大」，
> 均由「分享前规格化 + 显式 MIME」解决（D-M4-09 / D-M4-10 / D-M4-11）。

### 12.1 落地

| 内容 | 落点 |
| ---- | ---- |
| 策略与阈值集中 | `lib/core/image/share_policy.dart`（动图 ≤1000px / ≤1 MiB / ≤200 帧 / ≤10 秒；静态图 >1920px 或 >3 MiB 才压缩；动图原文件 >20 MiB 不处理；APNG / 动态 WebP 不处理） |
| 规格化实现（后台 isolate） | `lib/core/image/share_normalizer.dart`：解码全帧 → 等比缩放阶梯（1000/768/512/384/256）→ 抽帧（被跳过帧延时累加到保留帧，总时长不变）→ GIF 重编码 → 校验硬指标；静态图等比缩放 + 质量 85（带透明走 PNG，不透明走 JPEG） |
| 分享准备编排 | `lib/features/takeout/application/share_service.dart`：判定 → 生成 `<root>/tmp/share/<code>.<ext>` 副本 → 调起系统分享 → 清理副本（失败仅记日志；下次分享另清理 >1 小时残留）；返回 `ShareOutcome`（原图 / 已规格化 / 规格化失败已回退） |
| 分享入口接入 | `meme_grid.dart` 点按分享与 `multi_select_bar.dart` 操作条分享改走 `shareServiceProvider`；新增 `showShareOutcomeFeedback`（规格化失败时 warning「压缩失败，已分享原图，聊天软件可能显示为静图」） |
| 显式 MIME | `lib/platform/android/android_platform_services.dart`：`XFile(path, mimeType: shareMimeTypeForPath(path))`（gif/png/jpg/jpeg/webp，未知 → `application/octet-stream`） |
| 文案 | ARB 中英成对新增 `shareNormalizedFailed`，已 `flutter gen-l10n` 重新生成 |

### 12.2 与设计 / 计划的偏差

1. **动图一律先解码再判定**：库内 `memes` 表没有记录帧数与总时长，因此 GIF 动图即使宽高与体积都达标，也会解码后确认帧数 / 时长再决定是否零拷贝直发（达标仍不写副本、不改变分享路径）。这与计划的「不超规格时零拷贝」口径一致，只是判定位置前移到解码后。
2. **抽帧算法补正**：被跳过帧的延时累加到**下一个**保留帧（而非前一个），保证总播放时长精确保持不变（计划的「延时累加到保留帧，保持总时长不变」）。
3. **测试基建**：新增 `test/support/share_test_support.dart`（真实临时库目录 + 假规格化器）。分享准备会读取库内原图文件，既有入口测试原先用不存在的静态路径，现改为真实临时目录。
4. **规格化入口注入**：`ShareService` 接受可注入的 `normalizer`（默认 `normalizeForShare`），入口测试据此断言「发出规格化副本路径 / 失败回退原图」，不依赖真实编解码。

### 12.3 验证

- `flutter analyze` 干净；`flutter test` 全绿（新增 `test/core/share_normalizer_test.dart`、`test/takeout/share_service_test.dart`，扩展 `test/takeout/share_action_test.dart`、`test/platform/platform_services_test.dart`）。
- 新增测试覆盖：动图规格化四项硬指标（体积 ≤1 MiB / 最长边 ≤1000 / 帧数 ≤200 / 仍可解码且帧数 >1）、抽帧后总时长不缩短、超时长缩短、静态图压缩与透明保持 PNG、不超规格零拷贝、超 20 MiB 回退、损坏文件回退；两条分享入口都发出 `<root>/tmp/share/` 下的副本路径；规格化失败回退原图并提示；MIME 推导纯函数。
- **未验证（需真机）**：微信 / QQ / TIM 上「规格化副本 vs 原图」是否可动，以及据此对 `share_policy.dart` 阈值的校准（AC-M4-10）。
