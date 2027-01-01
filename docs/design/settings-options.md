# 设置项与入口新增（预览图片框尺寸档位 · 桌面开机自启动 · Android 常驻通知栏）

> 日期：2026-12-18 · 状态：**已实施（2026-12-23，T-UX20–25 落地；Windows 自启动与 Android 常驻通知手工走查 2026-12-25 通过）** · 来源：用户 3 条新增需求（1 轮澄清 2 问）
> 编号：**延续 UX 系列**——Q-UX10–11（澄清）、D-UX18–22（决策）、FR-UX19–25（需求）、T-UX20–25（实施拆分）、AC-UX20–25（验收）、A-UX18–23（假设）、R-UX12–15（风险）
> 追加（2026-12-25）：设计问题单 **DQ-001** 裁定 → Q-UX18 / D-UX28 / T-UX30 / AC-UX30 / R-UX19（前台服务类型按 API 版本分支）；T-UX30 **已实施**（用户确认 2026-12-25）
> 追加（2026-12-25）：设计问题单 **DQ-002** 裁定 → Q-UX19 / D-UX29 / T-UX31 / AC-UX30（改写）/ R-UX19（更新）：`longRunning` 并非任何 Android 版本真实存在的类型，**API 34+ 统一 `specialUse`、删除版本分支**；**D-UX28 / T-UX30 作废**，修正实施项 **T-UX31 已实施并通过验证**（2026-12-25，用户确认）
> **2026-12-26 注记（见 [v0.1.2-beta.0.md](./v0.1.2-beta.0.md) D-UX41 / D-UX42）**：§4.4 Android 常驻通知栏新增**定时检测与重建**（开关开启时每 30 秒检测自身通知与服务，缺失即重建；回前台补检；D-UX41）；Android 设置页「常规」分组新增**「隐藏程序后台界面」**开关（默认关，开启前二次确认弹框提醒锁定后台，确认后从系统最近任务列表移除本应用；关闭直接恢复；D-UX42）。
> **2026-12-26 注记（见 [no-crop.md](./no-crop.md) D-UX30）**：瓦片图片填充由 `BoxFit.cover` 改为 `BoxFit.contain` 居中完整显示（不裁切）；本文件 D-UX19 / FR-UX21 / §4.1 / AC-UX21 中的「`BoxFit.cover` 不随档位变化」相应改写为「`BoxFit.contain` 不随档位变化」，档位只改边长的口径不变。
> **2027-01-01 修订（见 [issue-49.md](./issue-49.md) D-I49-06 / FR-I49-02，已实施）**：预览图片框尺寸五档不再只改瓦片边长——**收藏按钮尺寸随档位按比例收敛**。`PreviewTileSize` 新增 `favoriteButtonSize` / `favoriteIconSize` / `favoriteInset` 三个字段作为五档唯一映射点：特小 20/12/3、小 22/13/4、标准 28/16/4（现状）、大 28/16/4、特大 28/16/4。最小档按钮明显收敛以免遮挡图片主体，标准及以上保持现有可点尺寸；偏移同步收敛。落地文件：`app_settings.dart`、`meme_grid.dart`。

## 1. 需求解析

### 1.1 用户提出的三条新增需求

| # | 用户原话（要点） | 归类 |
| - | ---- | ---- |
| 1 | 设置界面提供操作按钮调节预览图片框尺寸，预设五套尺寸；**所有程序内显示了预览图片框的界面都按该尺寸展示** | 设置项 + 网格尺寸 |
| 2 | 桌面端设置界面新增「是否开启自启动」选项 | 设置项（桌面） |
| 3 | 移动端可以通过点击常驻通知栏进入程序 | 移动端入口（Android） |

### 1.2 现状核实（只读设计文档，未读源码）

| 事项 | 设计基线 | 出处 |
| ---- | ---- | ---- |
| 设置页分组 | 外观 / 常规 / 语言与字体 / 快捷键 / 数据 / 帮助 / 关于（页面无级标题，分区标题保留） | `ui-design.md` §9；`ux-fixes.md` §4.1 |
| 「界面密度」占位项 | 「外观」分组里列有**界面密度**，但**全目录没有任何规格、决策编号或排期** | `ui-design.md` §9 |
| 瓦片尺寸 | 正方形瓦片、`BoxFit.cover`、圆角 12、1 px 内描边；**文档未规定列数与边长数值**（实施侧有 `maxCrossAxisExtent` 常量）；双端未分别定义列数 | `ui-design.md` §4；`library-polish.md` §2.4 / §10；`进展.md`（2026-12-26：填充改 `contain`，见 `no-crop.md` D-UX30） |
| 大图 / 小图档位 | **无既有设计、无延后项**；详情预览已于 2026-12-17 从设计中移除（D-043） | `cleanup.md` §2 |
| 桌面开机自启动 | **全部文档无任何提及**（相邻只有单实例、关窗常驻托盘、窗口记忆、启动即注册快捷键） | 全局检索结论 |
| Android 前台服务 | 明确「**不做前台服务**」（导入平台矩阵、Q-I04） | `import.md` §2.1 / §13 |
| Android 通知 | 无任何功能条目（「通知栏」只作为单色 Logo 的用途提及） | `ui-design.md` §2.1 |

> 结论：三条全部是新能力，其中需求 3 **推翻 `import.md` 的「不做前台服务」口径**（见 D-UX22），需在 import.md 加取代注记（§10 已回写头部注记）。

### 1.3 本期范围（S-UX）

- S-UX16：设置页「外观」分组新增「预览图片框尺寸」选择（五档，单选），全应用图片预览位按所选尺寸展示。
- S-UX17：桌面端设置页新增「开机自启动」开关（默认关闭，手动开启）。
- S-UX18：Android 前台服务 + 常驻通知，点按通知栏进入程序；应用被划掉后自动重建。

### 1.4 非范围

- 图片预览框的其它视觉属性（圆角 12、1 px 内描边、透明棋盘格 16 px、斜线框背景、`BoxFit.cover`）不随档位变化（2026-12-26：`cover` 改 `contain`，仍不随档位变化，见 `no-crop.md` D-UX30）。
- 跨端同步设置（偏好仍是本机 `shared_preferences`，不跨设备同步）。
- 其它桌面平台（Linux）的开机自启动验收（Linux 尽力实现，不作验收，沿用 D-002）。
- macOS / iOS。
- 通知栏承载导入进度、下载、提醒等业务消息（本期通知只作「进入程序的常驻入口」）。
- 自启动时的附加行为（如启动后直接最小化到托盘）——本期不绑定。

## 2. 澄清记录（Q-UX）与决策（D-UX）

### 2.1 澄清记录

| 编号 | 问题 | 候选答案 | 结论 |
| ---- | ---- | ---- | ---- |
| Q-UX10（Q-015） | 移动端「点击常驻通知栏进入程序」在 Android 上怎么实现？ | A 前台服务 + 常驻通知；B 普通通知（不保证常驻）；C 前台服务 + 被划掉后自动重建 | ✅ 选 **C**（D-UX22）：前台服务 + 常驻通知 + 被划掉后自动重建（引导电池优化白名单） |
| Q-UX11（Q-016） | 桌面端「开机自启动」开关默认开还是关？ | A 默认关闭、手动开启；B 默认开启；C 首次启动引导里询问 | ✅ 选 **A**（D-UX21）：默认关闭，用户在设置页手动开启 |
| Q-UX18（DQ-001） | Android 常驻通知栏的前台服务在 Android 14/15（API 34/35）上如何支持？ | A 兼容：14/15 用 `specialUse`（+ `PROPERTY_SPECIAL_USE_FGS_SUBTYPE`），16+ 保持 `longRunning`；B 仅 Android 16+ 开放入口；C 兼容：14/15 用 `dataSync` / `shortService`；D（暂停） | ✅ 选 **A**（D-UX28）：14/15 用 `specialUse`，16+ 保持 `longRunning`，受支持设备全量保留常驻通知入口。**2026-12-25 被 Q-UX19 / D-UX29 取代（DQ-002：`longRunning` 不存在）** |
| Q-UX19（DQ-002） | `longRunning` 被证实不存在（AOSP android16 / android17 `ServiceInfo` 类型集合无此项）后，Android 16+（API 36+）常驻通知前台服务用什么类型，以及是否保留「14/15 与 16+ 分版本」的分支？ | A API 34+ 统一 `specialUse`（删分支）；B 保留版本分支，36+ 换一个真实类型（`dataSync` 6h / `shortService` 3 分钟 / `mediaProcessing` 6h，均有时限且需额外权限）；C（暂停） | ✅ 选 **A**（D-UX29）：API 34+ 统一 `specialUse`，删除版本分支；manifest / 代码 / 注释 / AC-UX30 同步改写 |

### 2.2 决策记录（D-UX）

| 编号 | 决策 | 背景 | 被否选项与原因 |
| ---- | ---- | ---- | ---- |
| D-UX18 | 设置页「外观」分组新增**「预览图片框尺寸」**，**五档单选**：特小 96 / 小 128 / **标准 160（默认，与现状一致）** / 大 208 / 特大 264（逻辑 px，目标瓦片边长）；网格按可用宽度自动算列数，间距沿用现状；**承接**原「界面密度」占位项（原项无规格，本轮由本项落地，不并列两个尺寸入口） | 需求 1「五套不同尺寸 + 设置页操作按钮」 | 沿用「界面密度」名另起规格：名字不含图片框语义；只给滑块无档位：用户要「预设五套」 |
| D-UX19 | 档位**全局作用于所有图片预览位**：表情库网格瓦片（桌面 / 移动，主战场）、导入向导中的图片预览位（确认 / 进度 / 结果中的缩略图等）、其它实施时核对到的图片预览框；**圆角 12、1 px 内描边、16 px 棋盘格、斜线框背景、`BoxFit.cover` 均不随档位缩放**（2026-12-26：`cover` 改 `contain`，见 `no-crop.md` D-UX30） | 需求 1「所有程序内显示了预览图片框的界面都按该尺寸展示」 | 只改库页网格：违背「所有界面」原话；连棋盘格 / 描边一起缩放：视觉对比度与描边可辨性会跟着档位崩坏 |
| D-UX20 | 「预览图片框尺寸」**一处偏好、双端各自读取**（本机 `shared_preferences`，键 `settings.preview_tile_size`，值域 `xs / s / m / l / xl`）；缺键 / 非法值回退 `m`（标准） | 需求 1 + 既有偏好口径（缺键回退默认、不覆盖已有选择，Q39） | 双端各存一份：无意义，偏好本就本机 |
| D-UX21 | 桌面设置页新增 **「开机自启动」**开关（「常规」分组），**默认关闭**，用户手动开启；开启 / 关闭即时写入系统启动项；**写入失败 → 开关回退为关闭并轻提示**；程序路径变化后于下次启动时按新路径重写；**Android 不显示该项** | 需求 2 + Q-UX11 选 A | 默认开启（Q-UX11 B）：擅自改用户机器状态；首次启动引导询问（Q-UX11 C）：引导步数已固定，多一步干扰 |
| D-UX22 | Android 侧新增**前台服务 + 常驻通知**（推翻 `import.md`「不做前台服务」口径）：通知 ongoing（不可划掉）、点按 = 打开 / 前置主窗；**用户划掉任务后自动重建**（引导电池优化白名单）；Android 13+ 需**通知权限**，拒绝 → 该开关回退为关闭并提示 | 需求 3 + Q-UX10 选 C | 普通通知（Q-UX10 B）：不保证常驻，达不到「常驻通知栏」要求；只做前台服务不重建（Q-UX10 A）：被划掉后入口就没了 |
| D-UX28 | **前台服务类型按系统版本分支**（取代 §4.4 原「按 Android 14+ 要求定类型」的模糊口径，DQ-001）：Android 14/15（API 34/35）用 **`specialUse`**（manifest 加 `FOREGROUND_SERVICE_SPECIAL_USE` 权限 + `PROPERTY_SPECIAL_USE_FGS_SUBTYPE` 用途属性），Android 16+（API 36+）保持 **`longRunning`**；**14/15 上不隐藏、不降级「常驻通知栏」开关**；启动失败按既有失败语义回退（开关回退为关 + 轻提示 + 日志），不崩溃。**⛔ 2026-12-25 被 D-UX29 取代（DQ-002：`longRunning` 在任何 Android 版本都不存在）** | DQ-001：`longRunning` 为 API 36 新增类型，API 34/35 无此类型（无类型回退会抛 `IllegalArgumentException`），原设计未限定版本 | 仅 16+ 开放入口（DQ-001 选项 A）：14/15 用户失去 FR-UX24 既有需求；14/15 用 `dataSync` / `shortService`（DQ-001 选项 C）：Android 15 对 `dataSync` 有 6 小时 / 24 小时时限、`shortService` 约 3 分钟，均不满足「常驻」语义 |
| D-UX29 | **API 34+ 统一 `specialUse`，删除版本分支**（取代 D-UX28，DQ-002）：Android 14+（API 34+）一律使用 **`specialUse`**；manifest 只保留 `FOREGROUND_SERVICE_SPECIAL_USE` 权限 + `android:foregroundServiceType="specialUse"` + `PROPERTY_SPECIAL_USE_FGS_SUBTYPE` 用途属性，**删除** `FOREGROUND_SERVICE_LONG_RUNNING` 权限与 `longRunning` 值；服务启动直接传 `specialUse`，不再按 `SDK_INT` 分支；`compileSdk=36` 的注释前提同步改为「API 34+ `specialUse`」；**AC-UX30 同步改写**（14/15 与 16+ 同一验收口径）；不改开关可见性、不改失败回退语义 | DQ-002：`longRunning` 并非任何 Android 版本真实存在的前台服务类型——常量 `FOREGROUND_SERVICE_TYPE_LONG_RUNNING`、权限 `FOREGROUND_SERVICE_LONG_RUNNING`、manifest 值 `longRunning` 均不存在（已核对 AOSP android16-release / android17-release 的 `ServiceInfo.java`），导致 `:app:compileReleaseKotlin` 因未解析引用失败、release APK 无法产出 | 保留版本分支、36+ 换真实类型（DQ-002 选项 B）：现有类型无一是「入口常驻」语义——`dataSync`（6h / 24h 限额）、`shortService`（约 3 分钟）、`mediaProcessing`（6h 限额）均有时限且需额外权限，不满足常驻；且 34/35 与 36+ 行为不一致、维护成本高 |

## 3. 需求条目（FR-UX）

| 编号 | 需求 | 优先级 | 来源 | 状态 |
| ---- | ---- | ---- | ---- | ---- |
| FR-UX19 | 设置页「外观」分组提供「预览图片框尺寸」五档单选（特小 / 小 / 标准 / 大 / 特大），默认「标准」，选择即时生效并持久化 | P0 | 需求 1、D-UX18 / D-UX20 | ✅ 已实施（2026-12-23） |
| FR-UX20 | 所有图片预览界面（表情库网格瓦片含双端、导入向导图片预览位等）统一按所选档位展示 | P0 | 需求 1、D-UX19 | ✅ 已实施（2026-12-23） |
| FR-UX21 | 档位只改预览框尺寸，圆角 / 描边 / 棋盘格 / 斜线框 / cover 裁切不变（2026-12-26：cover 改为 contain，仍不随档位变化，见 `no-crop.md` D-UX30） | P1 | 需求 1、D-UX19 | ✅ 已实施（2026-12-23） |
| FR-UX22 | 桌面设置页「常规」分组新增「开机自启动」开关，默认关闭；开关即时生效并持久化 | P0 | 需求 2、D-UX21 | ✅ 已实施（2026-12-23） |
| FR-UX23 | 开机自启动写入失败时开关回退为关闭并轻提示；程序路径变化后启动时重写启动项；Android 不显示该项 | P1 | 需求 2、D-UX21 | ✅ 已实施（2026-12-23） |
| FR-UX24 | Android 前台服务 + 常驻通知（ongoing）；点按通知栏打开 / 前置主窗；设置页提供该功能开关；**服务类型统一 `specialUse`（API 34+，D-UX29 取代 D-UX28 的版本分支）** | P0 | 需求 3、D-UX22、D-UX29 | ✅ 已实施（2026-12-23；D-UX28 分支 2026-12-25 落地后经 DQ-002 作废；**T-UX31 修正已于 2026-12-25 实施并通过验证**） |
| FR-UX25 | Android 13+ 通知权限申请与拒绝处理（开关回退关闭并提示）；应用被划掉后服务与通知自动重建（含电池优化白名单引导） | P1 | 需求 3、D-UX22 | ✅ 已实施（2026-12-23） |

## 4. 规格

### 4.1 预览图片框尺寸档位（FR-UX19 / FR-UX20 / FR-UX21）

| 档位 | 目标瓦片边长（逻辑 px） | 说明 |
| ---- | ---- | ---- |
| 特小 | 96 | 最密，浏览大库用 |
| 小 | 128 | |
| **标准（默认）** | **160** | 与当前实施尺寸一致，升级后视觉无变化 |
| 大 | 208 | |
| 特大 | 264 | |

- 设置页表现为**五个可点选按钮**（单选、选中态高亮），而非滑块；标签用中文档位名，按钮下方可给一处示例预览（可选，不强制）。
- 网格按容器可用宽度自动排列列数（目标边长 = 上表值，间距沿用现状），窗口 / 屏幕宽度变化时列数自适应，同档在桌面与移动表现一致（内容边距仍分别 24 / 16）。
- 档位只影响预览框边长；**圆角 12、1 px 内描边、16 px 棋盘格、斜线框背景、`BoxFit.cover` 全部不变**（2026-12-26：`cover` 改 `contain`，仍不变，见 `no-crop.md` D-UX30）。
- 改档后网格立即重排（不重启、不回到第一页、不清筛选）；「滚动位置」尽量保持（不必强制置顶），选中集与筛选状态不变。
- 持久化：`settings.preview_tile_size`，值 `xs / s / m / l / xl`；缺键 / 非法值 → `m`。

### 4.2 设置页新增项落位（FR-UX19 / FR-UX22 / FR-UX24）

| 分组 | 新增 / 变化 | 平台 |
| ---- | ---- | ---- |
| 外观 | **预览图片框尺寸**（五档单选）；原「界面密度」占位项由此项承接（不并列） | 双端 |
| 常规 | **开机自启动**（开关，默认关）；开关下方可带一行说明「开机后自动启动，关闭窗口后驻留托盘」 | 仅桌面 |
| 常规（Android） | **常驻通知栏**（开关） | 仅 Android |

- 分组顺序、分区标题、滚动与吸顶行为不变；页面仍无页面级标题与顶部介绍文本（FR-UX01）。
- 平台专属项按平台显示（桌面项在 Android 设置页不出现，反之亦然）。

### 4.3 开机自启动语义（FR-UX22 / FR-UX23）

```mermaid
flowchart TD
    A[设置页 常规 → 开机自启动] -->|用户打开| B[写入系统启动项<br/>路径 = 当前可执行文件]
    B -->|成功| C[开关置开 + 持久化偏好 = true]
    B -->|失败| D[开关回退为关 + 轻提示 + 日志]
    C -->|用户关闭| E[移除启动项 + 偏好 = false]
    F[应用启动] --> G{偏好 = true?}
    G -->|是| H[核对启动项指向的路径]
    H -->|与当前路径不一致| I[按当前路径重写启动项]
    H -->|一致| J[无动作]
    G -->|否| J
```

| 项目 | 规范 |
| ---- | ---- |
| 默认值 | 关闭（偏好缺键 = false） |
| 持久化 | `settings.launch_at_login`（bool） |
| 生效时机 | 切换到「开」即写系统启动项；切换到「关」即移除 |
| 失败语义 | 写入 / 移除失败 → 开关回退到实际状态 + 轻提示 + `AppLogger`，不崩溃 |
| 路径漂移 | 启动时若偏好为开而启动项路径 ≠ 当前可执行路径 → 按当前路径重写（覆盖 Green/便携版移动目录后的场景） |
| 与关窗常驻托盘的关系 | 相互独立：自启动只管「随系统启动」，关窗常驻托盘是固定行为（FR-UX06），两者不联动、不强制 |
| 启动后的窗口形态 | 仍按既有恢复逻辑（上次位置 / 尺寸），不新增「启动后最小化到托盘」行为（A-UX20） |
| 平台 | Windows 为验收平台；Linux 尽力实现、不作验收（A-UX19）；Android / 其它不显示该项 |

### 4.4 Android 常驻通知栏（FR-UX24 / FR-UX25）

```mermaid
flowchart LR
    A[App 启动] --> B{开关 = 开?}
    B -->|否| Z[不启动服务]
    B -->|是| C{通知权限已授予?}
    C -->|否| D[申请通知权限]
    D -->|拒绝| E[开关回退为关 + 轻提示]
    D -->|授予| F[启动前台服务 + 常驻通知]
    C -->|是| F
    F --> G[用户点按通知 → 打开 / 前置主窗]
    F --> H[用户划掉应用 → 服务被清 → 自动重建服务与通知]
```

| 项目 | 规范 |
| ---- | ---- |
| 形态 | Android **前台服务** + **ongoing 常驻通知**（不可划掉） |
| 通知内容 | 应用名 `Little Meme` + 单色品牌图标（`little_meme_logo_mono_*` 已有，`ui-design.md` §2.1 早已注明该图用于通知栏）+ 一句说明文案（如一键回到表情库），不含业务计数 |
| 点按行为 | 打开 / 前置主窗（与单实例「唤起已有实例」同口径），**不强制切页**（A-UX21） |
| 开关 | 设置页「常规」分组「常驻通知栏」；默认开（A-UX22） |
| 权限 | Android 13+ 需 `POST_NOTIFICATIONS`；未授予 → 请求；拒绝 → 开关回退关闭 + 轻提示，并可在设置页重新开启（再次引导到系统设置） |
| 前台服务类型 | **API 34+ 统一 `specialUse`（D-UX29，取代 D-UX28 的版本分支与不存在的 `longRunning`）**：Android 14/15/16+（API 34+）一律用 **`specialUse`**，不再按 `SDK_INT` 分支。服务只作「入口常驻」，不承载任何网络 / 定位 / 媒体 / 数据同步任务 |
| Manifest 声明 | 权限：`FOREGROUND_SERVICE`（既有）、`POST_NOTIFICATIONS`（既有）、**`FOREGROUND_SERVICE_SPECIAL_USE`（新增）**；**删除** `FOREGROUND_SERVICE_LONG_RUNNING`（该权限不存在）。`<service>` 的 `android:foregroundServiceType="specialUse"`（不再合并 `longRunning`），并补 `<property android:name="android.app.PROPERTY_SPECIAL_USE_FGS_SUBTYPE" android:value="…"/>`，value 填一句用途说明（例：常驻通知栏入口，点按返回表情库；不执行网络 / 定位 / 数据处理）。`build.gradle.kts` 中 `compileSdk=36` 的注释前提同步改为「API 34+ `specialUse`」，不再以 `longRunning` 存在为依据 |
| 失败语义 | 启动服务时直接传 `specialUse`（不再按 `SDK_INT` 判断）；启动失败（`SecurityException` / `IllegalArgumentException` 等）按既有 `NotificationService.sync` 失败语义：开关回退为关 + 轻提示 + 日志，不崩溃；所有受支持设备（API 34+）**不隐藏、不降级**「常驻通知栏」开关；API 34 以下不在本规格范围（既有行为不变） |
| 自动重建 | 用户划掉任务后服务被系统清理 → 服务与通知自动重建（START_STICKY 语义）；首次开启时引导加入电池优化白名单 |
| 与导入的关系 | 导入仍不做前台服务（`import.md` Q-I04 的其余口径不变）：本服务只作「入口常驻」，**不承载导入任务** |
| 退出 / 关闭 | 应用内无「退出」入口；用户若要关闭入口，关闭设置页开关（移除通知 + 停服务）；应用被系统强行停止后不重建 |

## 5. 改动面与接口契约

```text
lib/features/settings/presentation/     # 外观：预览图片框尺寸五档单选；常规：开机自启动（桌面）/ 常驻通知栏（Android）
lib/features/library/presentation/meme_grid.dart
                                        # 瓦片尺寸按档位取值（不再固定 maxCrossAxisExtent）
lib/features/import/presentation/       # 导入向导图片预览位跟随档位
lib/platform/
  autostart_service.dart                # 新增：开机自启动 读 / 写 / 移除 / 当前状态（三端工厂）
  notification_service.dart             # 新增：Android 常驻通知（前台服务控制、权限状态）
lib/app/settings/                       # 新增偏好键 preview_tile_size / launch_at_login / ongoing_notification
android/app/src/main/AndroidManifest.xml # 前台服务声明 + POST_NOTIFICATIONS 权限
lib/app/l10n/app_zh.arb / app_en.arb + 生成物  # 新增设置项与提示文案（中英成对）
```

| 契约 | 输入 / 输出 | 错误语义 | 幂等 / 时序 |
| ---- | ---- | ---- | ---- |
| `AutostartService.setEnabled(bool) → Future<bool>` | true = 系统侧已生效 | 写入 / 移除失败 → false，UI 回退开关并提示 | 重复设置同一状态幂等 |
| `AutostartService.isEnabled() → Future<bool>` | 读取系统侧当前状态（与偏好比对，不一致以系统侧为准） | 读失败 → 按偏好值，记日志 | 启动时调用一次 |
| `NotificationService.sync(bool enabled) → Future<bool>` | true = 通知已常驻 | 权限被拒 / 启动服务失败 → false，UI 回退并提示 | 幂等，重复调用不重复创建通知 |
| 偏好 `settings.preview_tile_size` | `xs/s/m/l/xl` 字符串 | 缺键 / 非法 → `m` | 变更即时生效 |
| 偏好 `settings.launch_at_login` | bool | 缺键 → false | 变更即时写系统侧 |
| 偏好 `settings.ongoing_notification` | bool（Android） | 缺键 → true | 变更即时调服务 |

> 不涉及数据建模：三条都是偏好与平台行为，不新增表 / 列 / 索引（`data-model.md` 不改）。

## 6. 实施拆分（T-UX）

| 拆分 | 内容 | 依赖 |
| ---- | ---- | ---- |
| T-UX20 | 预览图片框尺寸：档位常量 + 偏好键 + 网格按档位取值 + 设置页五档单选控件 + 其它预览位接入 | — |
| T-UX21 | 桌面开机自启动：`AutostartService`（读 / 写 / 移除 / 路径漂移重写）+ 设置页开关 + 失败回退提示 | — |
| T-UX22 | Android 常驻通知：前台服务 + ongoing 通知 + 权限申请与拒绝回退 + 划掉后重建 + 电池优化白名单引导 + 设置页开关 | — |
| T-UX23 | 文案与资源：新增 ARB 键（中英成对）、AndroidManifest 权限 / 服务声明、通知图标复用单色品牌图 | T-UX22 |
| T-UX24 | 测试：档位切换后网格尺寸断言、偏好持久化与缺键回退、自启动服务 fake 断言、通知权限拒 / 授两路断言 | T-UX20–22 |
| T-UX25 | 验收：`flutter analyze` 干净、全量 `flutter test` 全绿、双端浅 / 深目检（五档 × 库页 / 导入向导）、Windows 自启动手工走查、Android 真机常驻通知与重建走查 | T-UX20–24 |
| T-UX30（DQ-001 / D-UX28） | ~~Android 前台服务类型版本分支：manifest 新增 `FOREGROUND_SERVICE_SPECIAL_USE` 权限、`foregroundServiceType` 合并声明与 `PROPERTY_SPECIAL_USE_FGS_SUBTYPE` 属性；`OngoingNotificationService` 启动时按 `SDK_INT >= 36 ? longRunning : specialUse` 传类型；API 34/35 上启动失败走既有回退语义~~ **⛔ 已作废（2026-12-25，DQ-002 / D-UX29：`longRunning` 不存在）** | T-UX22 |
| T-UX31（DQ-002 / D-UX29） | **修正实施**：`OngoingNotificationService.kt` 删除 `FOREGROUND_SERVICE_TYPE_LONG_RUNNING` 引用与 `SDK_INT` 分支，统一传 `specialUse`；`AndroidManifest.xml` 删除 `FOREGROUND_SERVICE_LONG_RUNNING` 权限与 `foregroundServiceType` 中的 `longRunning`，保留 `FOREGROUND_SERVICE_SPECIAL_USE`、`foregroundServiceType="specialUse"` 与 `PROPERTY_SPECIAL_USE_FGS_SUBTYPE`；修正 `build.gradle.kts` 中 `compileSdk=36` 的注释前提；验证 `:app:compileReleaseKotlin` 与 release APK 构建通过；**✅ 已实施并通过验证（2026-12-25）** | T-UX22（取代 T-UX30） |

优先级：T-UX20 / 21 / 22 可并行；T-UX23 依赖 22；最后 T-UX24 / 25。

> 追加：T-UX30 依赖 T-UX22，曾于 2026-12-25 实施，**已由 DQ-002 / D-UX29 作废**；**T-UX31 已于 2026-12-25 实施并通过验证**（release 构建恢复）。

## 7. 验收标准（AC-UX）

| 编号 | 场景 | 期望 |
| ---- | ---- | ---- |
| AC-UX20 | Given 设置页外观，Then 有五档「预览图片框尺寸」可点选，默认「标准」；切换后网格立即重排、无需重启、筛选与选中集不变 |
| AC-UX21 | Given 五档逐一切换，Then 表情库瓦片（桌面 / 移动）与导入向导图片预览位同步按档位变化；圆角 / 割边 / 棋盘格 / 斜线背景 / cover 不变（2026-12-26：cover 改 contain 不变，见 `no-crop.md`） |
| AC-UX22 | Given 重启应用后，Then 预览图片框尺寸仍为上次所选；Given 偏好缺失或非法值，Then 回退「标准」 |
| AC-UX23 | Given 桌面设置页常规，Then 有「开机自启动」开关且默认关闭；开启后重启系统应用随系统启动；关闭后不再自启；Given 写入失败，Then 开关回退为关并轻提示；Given Android，Then 不显示该项 |
| AC-UX24 | Given Android 应用运行，Then 通知栏有一条 ongoing 常驻通知，点按可打开 / 前置主窗；Given 应用被划掉，Then 服务与通知自动重建 |
| AC-UX25 | Given Android 13+ 未授通知权限，Then 申请权限；拒绝后开关回退为关并提示；Given 关闭设置页「常驻通知栏」开关，Then 通知移除且服务停止 |
| AC-UX30 | Given Android 14/15/16+（API 34+）任一设备，When 开启「常驻通知栏」，Then 以 `specialUse` 类型启动前台服务、ongoing 通知常驻、不抛 `IllegalArgumentException`（不再有版本分支，也不再有 `longRunning`）；Given 服务启动失败，Then 开关回退为关 + 轻提示 + 日志，不崩溃；受支持设备上开关可见、不降级；Given 构建 release，Then `:app:compileReleaseKotlin` 不再引用不存在的 `FOREGROUND_SERVICE_TYPE_LONG_RUNNING`，release APK 可产出（**2026-12-25 已验证通过**） |

> AC-UX30：2026-12-25 经用户确认验证通过（T-UX31 实施后，release 构建恢复）。

## 8. 假设与风险（A-UX / R-UX）

| 编号 | 假设 | 影响面 |
| ---- | ---- | ---- |
| A-UX18 | 五档取 96 / 128 / 160 / 208 / 264 逻辑 px，默认 160（= 当前实施尺寸，升级无视觉变化）；具体数值实施时可按实测微调 | 瓦片尺寸 |
| A-UX19 | Linux 的开机自启动尽力实现、不作验收——**2026-12-28 被 D-PKG-01 / D-PKG-08 取代**：Linux / macOS 以实验性支持交付、按 CI 验收 | 平台矩阵 |
| A-UX20 | 开机自启动后启动窗口形态沿用既有恢复逻辑，不新增「启动后最小化到托盘」 | 启动体验 |
| A-UX21 | 点按常驻通知只打开 / 前置主窗，**不强制切到表情库页**（与快捷键语义不同，快捷键仍切表情库） | 通知行为 |
| A-UX22 | Android「常驻通知栏」开关默认开（功能目的就是入口常驻），并复用既有单色品牌图标作通知图标 | 通知默认值 |
| A-UX23 | 「界面密度」占位项由「预览图片框尺寸」承接，不并列两个尺寸入口 | 设置页结构 |

| 编号 | 风险 | 缓解 |
| ---- | ---- | ---- |
| R-UX12 | 档位取值偏大使 96 px 档下缩略图（320 px 源）放大发整，或 264 px 档下一屏只有几张 | 缩略图源 320 px 已足（≤ 264 逻辑 px × 2x 仍在 320 附近需核对）；按 AC-UX21 双端目检后调档位数值（A-UX18） |
| R-UX13 | 自启动项与程序移动后的旧路径不一致，导致开机后弹系统错误 | 启动时按当前路径重写启动项（FR-UX23） |
| R-UX14 | Android 12+ 后台启动与前台服务限制导致「划掉后重建」不稳定 | 引导电池优化白名单 + 告知用户；不承诺 100% 保活（文档已写「强行停止后不重建」） |
| R-UX15 | 新增前台服务让「不做前台服务」的既有口径分裂，后续维护误读 | `import.md` 头部与 §2.1 已加注记：导入仍不做前台服务，本服务仅作入口常驻（D-UX22） |
| R-UX19（DQ-001 / DQ-002） | `specialUse` 在所有受支持版本（API 34+）上启动仍可能因厂商 ROM 额外限制（后台启动 / 电池优化）失败；另若未来上架 Google Play，需提交 `specialUse` 前台服务用途声明 | 失败统一走开关回退 + 轻提示 + 日志（不崩溃）；电池优化白名单引导沿用 FR-UX25；当前分发通道为 GitHub Releases，Play 申报暂不阻塞 |
| R-UX20（DQ-002） | 实施若遗漏清理 `longRunning` 残留（Kotlin 常量引用、manifest 权限 / 类型值、`build.gradle.kts` 注释前提），会再次阻塞 release 构建或留下无效声明 | 由 T-UX31 一次清理并经 AC-UX30 的构建断言（`:app:compileReleaseKotlin` + release APK 产出）收口 —— **✅ 2026-12-25 验证通过，风险关闭** |

## 9. 非范围

- 通知栏承载导入进度 / 完成提醒（另案）。
- 启动后最小化到托盘、自启动与托盘开关联动。
- Linux / macOS 的验收、iOS 通知。
- 详情预览、大图查看器（已于 2026-12-17 移除）。
- 设置跨设备同步。

## 10. 受影响既有文档（回写清单）

| 文档 | 回写内容 | 状态 |
| ---- | ---- | ---- |
| `README.md`（本目录） | 索引新增本文件 + 阅读顺序 + 实现状态 | ✅ 已回写 |
| `进展.md` | 当前阶段 + 本轮产出段 | ✅ 已回写 |
| `import.md` | 头部注记：**「不做前台服务」口径被 D-UX22 局部推翻**（导入仍不做前台服务，新增服务仅作入口常驻） | ✅ 已回写（头部注记） |
| `ui-design.md` | §9 设置页：外观新增「预览图片框尺寸」五档（承接界面密度）、常规新增开机自启动（桌面）/ 常驻通知栏（Android）；§4 瓦片尺寸改为按档位取值 | ⏳ 待回写（下一轮） |
| `requirements.md` | 登记 Q-UX10–11 / D-UX18–22 / FR-UX19–25；§3.6 设置项清单更新 | ⏳ 待回写（下一轮） |
| `architecture.md` | 新增 `AutostartService` / `NotificationService`、AndroidManifest 权限与服务声明、新增偏好键 | ⏳ 待回写（下一轮） |

## 11. 变更记录

- 2026-12-18：初稿。用户 3 条新增需求 → 一轮澄清（Q-UX10 / Q-UX11 → D-UX18–22），本文定稿，待交接实施（T-UX20–25）。
- 2026-12-23：**T-UX20–25 落地**（实施记录见 §11.1）。
- 2026-12-25：**DQ-001 裁定**（Q-UX18 → D-UX28）：§4.4 前台服务类型改为按系统版本分支（API 34/35 `specialUse`，API 36+ `longRunning`），补 Manifest 声明、失败语义、T-UX30、AC-UX30、R-UX19；FR-UX24 追注 D-UX28（分支待实施）。
- 2026-12-25：**T-UX30 已实施**（用户确认）：前台服务类型按系统版本分支落地；FR-UX24 状态同步为已实施，AC-UX30 待实施侧补充验证记录（见 §11.3）。
- 2026-12-25：**DQ-002 裁定**（Q-UX19 → D-UX29）：`longRunning` 在任何 Android 版本都不存在（AOSP android16 / android17 `ServiceInfo` 无此项），**D-UX28 / T-UX30 作废**；API 34+ 统一 `specialUse`、删除版本分支；§4.4 / FR-UX24 / §6（新增 T-UX31）/ AC-UX30（改写）/ R-UX19（更新）/ R-UX20（新增）同步回写；**未修改任何源码**。
- 2026-12-25：**T-UX31 已实施并通过验证**（用户确认）：`longRunning` 残留清理完成，release 构建恢复；FR-UX24 / T-UX31 / AC-UX30 / R-UX20 状态同步为已验证通过（见 §11.3）。
- 2026-12-26：**需求变更（不做裁切）**：瓦片填充 `BoxFit.cover` → `BoxFit.contain`（`no-crop.md` D-UX30）；本文件 cover 相关口径加注记，档位只改边长不变。

### 11.1 实施记录（2026-12-23）

- **T-UX20 预览图片框尺寸**：新增 `PreviewTileSize` 枚举（`app_settings.dart`，96 / 128 / 160 / 208 / 264 + `xs/s/m/l/xl` 存储键，缺键 / 非法回退 `m`）；偏好键 `settings.preview_tile_size`（`settings_repository.dart` + `settings_controller.setPreviewTileSize`）；`MemeGrid` 由 `StatelessWidget` 改 `ConsumerWidget`，`maxCrossAxisExtent` 改为按档位取值（原常量删除），瓦片解码上限 `_decodeCap` 同步按档位计算；设置页「外观」新增 `_PreviewTileSizeSelector`（五个 `Chip` 单选、`Wrap` 自动换行），ARB 新增 `settingsPreviewTileSize` 与五档名（中英成对）。导入向导的确认 / 进度 / 结果位经核对**无图片预览框**，故无接入点（详见 §11.2）。
- **T-UX21 开机自启动**：新增 `lib/platform/autostart_service.dart`（契约 `AutostartService` + `autostartServiceFor` 工厂；Windows 写 `HKCU\Software\Microsoft\Windows\CurrentVersion\Run\LittleMeme`，Linux 写 `~/.config/autostart/little-meme.desktop`，其他平台不支持）；`AppSettings.launchAtLogin` + 偏好键 `settings.launch_at_login`（默认关）；`SettingsController.setLaunchAtLogin` 先写系统项、成功才持久化，失败返回 false；设置页「常规」新增开关（仅 Windows / Linux 显示）；`AppRoot._syncAutostart` 启动时偏好为开则按当前可执行路径重写（路径漂移，R-UX13）。新增直接依赖 `win32_registry: ^3.0.3`（原为传递依赖）。
- **T-UX22 / T-UX23 Android 常驻通知**：新增 `lib/platform/notification_service.dart`（契约 + `MethodChannel('icu.namophice.littlememe/ongoing_notification')`）；原生新增 `OngoingNotificationService.kt`（`START_STICKY`、ongoing 通知、longRunning 前台服务类型、点按 `MainActivity`）、`MainActivity.kt` 接入 `sync` / `isActive` 与 Android 13+ `POST_NOTIFICATIONS` 申请；`AndroidManifest.xml` 增 `POST_NOTIFICATIONS` / `FOREGROUND_SERVICE` / `FOREGROUND_SERVICE_LONG_RUNNING` 权限与 `<service>` 声明；新增单色矢量通知图标 `res/drawable/ic_notification_mono.xml`；`AppSettings.ongoingNotification` + 偏好键 `settings.ongoing_notification`（默认开，A-UX22）；设置页「常规」新增开关（仅 Android 显示）；`AppRoot._syncOngoingNotification` 启动时同步，失败则 `markOngoingNotificationOff()` 回退偏好为关。
- **T-UX24 测试**：新增 `test/settings_preview_tile_size_test.dart`（7 条：解析 / 缺键回退 / 边长 / 持久化 / 设置页五档与切换）、`test/settings_autostart_test.dart`（4 条：工厂选择 / 开启 / 失败回退 / 关闭）、`test/settings_ongoing_notification_test.dart`（9 条：工厂选择 / 默认开 / 开启 / 拒绝回退 / 关闭 / 启动回退 / Android 与 Windows 平台专属项显示 / 自启动开关 UI）。
- **T-UX25 验收**：`flutter analyze` 干净；全量 `flutter test` **347 通过**；`flutter build linux --debug` 通过。AC-UX20 / AC-UX22 / AC-UX23 / AC-UX25 的自动化断言已覆盖。手工走查（Windows 开机自启动、Android 真机常驻通知与划掉后重建、双端浅 / 深目检）于 2026-12-25 通过。

### 11.2 偏差与遗留

- **D-UX19「所有图片预览位」的实际范围**：核对源码后，应用内唯一的图片预览框是库页瓦片（`MemeGrid`）；导入向导的确认 / 进度 / 结果视图均为纯文本，**不存在图片预览位**，因此 FR-UX20 的“导入向导跟随档位”无落地对象（属现状无此界面，非未实施）。
- **AC-UX21 的“导入向导同步按档位变化”** 同上无对象可断言；库页瓦片已覆盖。
- **Android 构建与真机走查**：已完结（2026-12-25）——Android 构建验证与常驻通知、划掉后重建、权限拒绝路径的真机走查（AC-UX24 / AC-UX25 手工部分）通过。
- **Windows 开机自启动手工走查**：已完结（2026-12-25）——AC-UX23 的「重启系统后随系统启动」通过。
- **电池优化白名单引导**（FR-UX25 后半句）：已实现并经用户确认验收（2026-12-25）。
- **DQ-001（前台服务类型版本分支）**：2026-12-25 裁定选 A（D-UX28），已登记 T-UX30 / AC-UX30；**T-UX30 已于 2026-12-25 实施（用户确认）**，不影响既有 16+ 行为。**2026-12-25 DQ-002 修正**：`longRunning` 并非真实存在的类型，D-UX28 / T-UX30 作废；统一 `specialUse`（D-UX29），**修正实施 T-UX31 已实施并通过验证（2026-12-25，用户确认）**，release 构建恢复。

### 11.3 实施记录（2026-12-25 · DQ-001 / T-UX30）

- 用户确认 **T-UX30 已实施**：Android 前台服务类型按系统版本分支（API 34/35 `specialUse`，API 36+ `longRunning`），manifest 补 `FOREGROUND_SERVICE_SPECIAL_USE` 权限与 `PROPERTY_SPECIAL_USE_FGS_SUBTYPE` 用途属性。
- 验收：**AC-UX30** 的 API 34/35 与 36+ 验证结果由实施侧记录（如需在本文补充具体验证细节，成交实施侧提供后回写）。
- **DQ-002 修正（2026-12-25）**：上述 T-UX30 实施被证实引用了不存在的 `FOREGROUND_SERVICE_TYPE_LONG_RUNNING` / `FOREGROUND_SERVICE_LONG_RUNNING` / manifest 值 `longRunning`，导致 GitHub release 工作流 `:app:compileReleaseKotlin` 失败、APK 无法产出；按 D-UX29，**T-UX30 作废，T-UX31 已实施并通过验证（2026-12-25，用户确认）**（统一 `specialUse` 并清理全部 `longRunning` 残留与 `build.gradle.kts` 注释前提）；**AC-UX30 验证通过**，R-UX20 关闭。

## 12. 恢复方式

- 提出调整时直接引用编号（`Q-UX-*` / `D-UX-*` / `FR-UX-*` / `T-UX-*`）；
- 实施按 §6 顺序执行，完成后在本文件 §10 相关文档与 `进展.md` 追加实施记录。
