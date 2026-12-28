# LittleMeme 点击即复制与导入入口收敛专题设计

> 日期：2026-12-14 · 状态：**已实施（T-CC01–CC06 全部完成；T-CC06 真机粘贴 2026-12-25 通过）** · 来源：用户新需求（2 条）
> 关联：`requirements.md`（Q52–Q55 / D-037）、`ui-design.md`（§4.1、§11）、`architecture.md`（§7.2）
> 2026-12-17 修订：详情预览（双击入口）已从设计中移除（Q82 → D-043），本专题 D-C01 中关于详情预览的部分被取代。
> 2026-12-18 修订（见 [ux-refine.md](./ux-refine.md) D-UX14 / D-UX15）：**移动端点按瓦片**由「复制」改为「唤起系统分享」（D-C01 移动端部分被取代，桌面单击复制不变）；轻提示统一**顶部水平居中**；顶部轻提示的层级与文案口径不变。

## 1. 背景与范围

用户新增两条需求：

1. **移除主页面上的导入按钮**，导入入口只保留侧栏（移动为底部 dock）。
2. **点击图片即自动复制到剪贴板**，列为优先实现（先于其他 M3 交互）。

### 1.1 本期范围

| 编号 | 内容 |
| ---- | ---- |
| S1 | 删除库页顶栏（AppBar actions）的「导入表情」按钮；侧栏 / 图标轨 / 移动 dock 的导入入口不动 |
| S2 | 网格瓦片单击（移动点按）→ 立即复制原图到系统剪贴板 → 轻提示「已复制」 |
| S3 | `PlatformServices.copyImage` 从占位（`UnimplementedError`）落地为真实实现，覆盖 **Windows / Android / Linux** |
| S4 | 复制失败 / 平台不支持的错误反馈（轻提示，不打断浏览） |

### 1.2 非范围

- 详情预览（已于 2026-12-17 从设计中移除，Q82 → D-043）
- 瓦片右键菜单、悬停快捷条、多选、批量操作条（M3）
- Windows 快捷面板、全局快捷键、Android 系统分享（M4，不因本设计改变）
- 拖拽导出文件、随机抽一张弹窗的复制接线

## 2. 交互规格

### 2.1 网格瓦片

| 平台 | 操作 | 行为 |
| ---- | ---- | ---- |
| 桌面（Windows / Linux） | 单击瓦片 | 复制该表情原图 → 顶部轻提示「已复制」 |
| 移动（Android） | 点按瓦片 | 同上 |
| 移动 | 长按瓦片 | 进入多选（M3 实现，届时单击的复制语义由 M3 统一复核，见 A-03） |

- 复制期间不模态、不阻塞；连续快速点击以最后一次为准，不排队。
- 复制**不改变**图片选中态、不触发动图播放状态变化。
- 可访问性：瓦片 `Semantics` 保留文件名 label，追加 hint「点击复制到剪贴板」。

### 2.2 提示与错误

- 成功：`BannerHost` 轻提示「已复制」（与字体回退提示同一机制，`lib/app/app.dart` 现成用法），自动消失，`level` 取成功/信息级。
- 失败，按原因分三类文案：
  - 文件缺失 / 读取失败 → 「复制失败：文件不可读」
  - 平台不支持（`UnsupportedPlatformServices`）→ 「此平台暂不支持复制」
  - 其他异常 → 「复制失败」
- 所有失败均被捕获，不抛出、不打断当前浏览；日志走 `AppLogger`。

## 3. 复制内容契约

- **输入**：库内原图绝对路径（`paths.memeFile(meme.fileName)`）。**不复制缩略图**（缩略图是 WebP/JPEG 派生件，质量与格式都不对）。
- **主格式：原文件字节**（Q53 → D-C02）。GIF / APNG / 动态 WebP 原样写入，粘贴到支持的应用可保留动画。
- **兼容兜底：同时附带 PNG**（假设 A-02）：
  - 静态 PNG → 不转换（原文件即 PNG）。
  - 其他格式（JPEG / WebP / GIF / APNG / 动态 WebP）→ 附一帧 PNG：动图取首帧，静态图整体转码。
  - 理由：多数 IM 与 Windows 传统应用只认 PNG/DIB；主格式满足「保留动画」的用户选择，兜底保证「至少能粘贴出图」，两者不互斥。
- **Windows 格式兼容**：PNG 由 `super_clipboard` 合成 `DIB`/`DIBV5`（`standard_formats.dart` 已声明该合成行为）；沿用 `architecture.md` §7.2 的既有预案——如遇兼容问题再用 `win32` 补写，本期不主动做。
- **失败语义**：路径不存在 / 读取失败 / 平台不支持 → `copyImage` 抛出或返回失败 → UI 层按 §2.2 分类提示。
- 接口签名不变：`Future<void> copyImage(String absolutePath)`（`lib/platform/platform_services.dart`）。

## 4. 平台实现矩阵

| 平台 | 实现方式 | 说明 |
| ---- | ---- | ---- |
| Windows | `super_clipboard`（已在依赖 0.9.1） | `SystemClipboard` 写入原文件字节 + PNG；DIB 合成由库处理 |
| Android | `super_clipboard`（同库，android MIME 格式） | **不需要 MethodChannel / 原生代码**；真机验证微信/QQ 粘贴（R-01） |
| Linux | `super_clipboard`（同库，X11/Wayland） | Linux 非目标平台（`requirements.md` §3.3），但它是开发与 `flutter test` 宿主，一并落地（Q55 → D-C04） |
| Web / 其他 | `UnsupportedPlatformServices` | 保持抛 `UnsupportedError`，UI 层兜底为「暂不支持」提示 |

- 三个平台实现类（`Windows/Android/AndroidPlatformServices` 等）共用一个内部写入 helper，避免三份重复逻辑。
- 不新增依赖：`super_clipboard` 已在 `pubspec.yaml`。

## 5. 改动面（模块划分）

| 文件 | 改动 |
| ---- | ---- |
| `lib/features/library/presentation/library_page.dart` | 删除 AppBar `actions:` 中的导入按钮；`_handleImport` 保留（空状态「导入表情」引导按钮仍用它，A-01） |
| `lib/features/library/presentation/meme_grid.dart` | 瓦片包 `GestureDetector`（单击）→ 调复制 → 轻提示；`Semantics` 追加 hint |
| `lib/platform/windows/windows_platform_services.dart`、`android/…`、`platform_services.dart` | `copyImage` 落地为 `super_clipboard` 写入（共享 helper） |
| `lib/app/l10n/app_zh.arb` / `app_en.arb` + 生成物 | 新增 `copySuccess` / `copyFailed` / `copyFileUnreadable` / `copyUnsupported` |
| 提示机制 | 复用 `BannerHost.maybeOf(context)?.show(...)`（无 host 时静默降级，仅记日志） |

## 6. 实施拆分（T-CC）

| 编号 | 内容 | 涉及 |
| ---- | ---- | ---- |
| T-CC01 | 移除库页顶栏导入按钮（含无用 import 清理），空状态引导保留 | `library_page.dart` |
| T-CC02 | `copyImage` 落地：`super_clipboard` 写原文件字节 + PNG 兜底，三平台共享 helper | `lib/platform/**` |
| T-CC03 | 网格瓦片点击接线：复制 → 分类轻提示；Semantics hint | `meme_grid.dart`、l10n |
| T-CC04 | 单测 / widget 测试：override `platformServicesProvider` 注入 fake，断言点击触发复制、成功/失败提示、顶栏按钮已移除 | `test/library/**` |
| T-CC05 | 验收：`flutter analyze` 干净 + 全量 `flutter test` 全绿 | — |
| T-CC06 | 手工冒烟：Windows / Linux 桌面粘贴到聊天软件；Android 真机粘贴到微信/QQ（R-01 验证） | 真机 / 桌面 |

优先级：T-CC01 与 T-CC02 并行 → T-CC03 → T-CC04/05 → T-CC06。

> 实施状态（2026-12-25）：T-CC01–CC05 已于 2026-12-14 落地；T-CC06 手工冒烟（Windows / Android 真机粘贴）于 2026-12-25 通过。

## 7. 验收标准（AC-CC）

| 编号 | 场景 | 期望 |
| ---- | ---- | ---- |
| AC-CC01 | Given 库页有内容，查看顶栏 | 无「导入表情」按钮；侧栏 / dock 导入入口仍可用 |
| AC-CC02 | Given 桌面端单击任意瓦片 | 图片原图进入系统剪贴板，出现「已复制」提示，可在聊天软件粘贴 |
| AC-CC03 | Given 点击动图 | 剪贴板含原动图字节与 PNG 首帧；粘贴到只认 PNG 的应用显示首帧 |
| AC-CC04 | Given 文件被外部删除后点击 | 出现「复制失败」类提示，应用不崩溃、可继续操作 |
| AC-CC05 | Given 测试环境注入 fake 服务 | 点击瓦片调用一次 `copyImage(原图路径)`（非缩略图） |
| AC-CC06 | 双击瓦片 | 无绑定行为（详情预览已于 2026-12-17 从设计中移除，D-043） |

## 8. 假设与风险

| 编号 | 内容 | 处理 |
| ---- | ---- | ---- |
| A-01 | 「主页面上的导入按钮」指库页**顶栏**按钮；空状态「导入表情」引导按钮保留（空库时是唯一就近入口） | 评审可推翻 |
| A-02 | 主格式原文件字节 + PNG 兜底并存，不互斥（D-C02 的增强，不改变用户选择的主格式） | 评审可推翻 |
| A-03 | M3 多选落地时，单击语义可能改为「选择」，复制让位给操作条 / `Ctrl+C`；届时复核 D-C01 | M3 实施时复核 |
| R-01 | `super_clipboard` 在 Android 上对个别 IM 的粘贴兼容性未知 | T-CC06 真机验证；失败则回退为「PNG 优先」写入顺序或补原生通道 |
| R-02 | 超大图（接近 100 MB / 32 MP 上限）复制时 PNG 兜底转码可能卡顿 | 兜底转码放 isolate 或超阈值跳过兜底（仅写原字节），日志记录 |
| R-03 | drvfs / 外部盘文件 stat 异常（既有坑：size=-1） | 读取失败按 AC-CC04 走失败提示，不特判 |

## 9. 决策记录

| 编号 | 日期 | 决策 | 理由 |
| ---- | ---- | ---- | ---- |
| D-C01 | 2026-12-14 | 单击 = 复制到剪贴板；详情预览**保留**但入口改为**双击**，实现延后（Q52）。**2026-12-17 更新：详情预览已从设计中移除（Q82 → D-043）** | 用户点选「保留详情预览，另找入口」；首版聚焦「点一下就能用」 |
| D-C02 | 2026-12-14 | 动图复制**原文件字节**为主格式（Q53） | 用户点选；保留动画能力，PNG 兜底由 A-02 补齐兼容性 |
| D-C03 | 2026-12-14 | 成功/失败均用轻提示（BannerHost toast），不做角标动效、不做静默（Q54） | 用户点选；零学习成本，失败必须可见 |
| D-C04 | 2026-12-14 | 剪贴板实现覆盖 Windows + Android + Linux，统一走 `super_clipboard`（Q55）；**2026-12-28 macOS 已纳入实验性支持，复用同一 `writeImageToClipboard`（D-PKG-01 / D-PKG-08）** | 用户点选；一库三端，免原生通道；Linux 是开发/测试宿主 |
| D-C05 | 2026-12-14 | 导入入口收敛：移除库页顶栏按钮，仅保留侧栏 / dock（新需求 1） | 用户指定；顶栏与侧栏双入口冗余，减少视觉噪音 |
