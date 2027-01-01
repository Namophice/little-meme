# LittleMeme 技术架构设计

> 状态：初稿 · 含字体/语言迭代 · 含视觉/主题重构（§14）· 含在线搜索与表情包市场接入（§19）
> 最后更新：2026-12-31

## 1. 架构目标

- **本地优先**：断网可用，所有功能不依赖服务端。
- **双端一致**：Windows 与 Android 共用绝大部分代码，平台差异收敛在 `platform/` 层。
- **万级规模可用**：缩略图 + 分页 + 索引查询，避免一次性加载全部原图。
- **为同步留口**：数据分层清晰，文件与元数据可整体搬迁到 WebDAV。
- **存储可配置（仅桌面）**：数据目录固定；表情包文件目录可选（默认 `<数据目录>/memes/`，2026-12-26，`v0.1.2-beta.0.md` D-UX36）。

## 2. 技术选型

| 领域 | 选型 | 说明 |
| ---- | ---- | ---- |
| 框架 | Flutter (stable) | 单代码库覆盖 Windows / Android |
| UI 库 | `prism_ui` 0.1.3（UI 基础）+ `material_ui`（迁移期过渡） | `prism_ui` 与 FlClash 预览版同源，提供连续圆角、玻璃、分组列表与弹性弹层；GPL-3.0 与项目协议兼容；精确锁版本（D-V03） |
| 语言 | Dart 3.x | 使用 records / pattern matching / sealed class 表达状态 |
| 数据库 | `drift` + `sqlite3` 3.x | 类型安全查询、内置迁移、跨平台统一；sqlite3 3.x 自带原生库，`sqlite3_flutter_libs` 已 EOL |
| 状态管理 | `flutter_riverpod` | 编译期依赖清晰，便于把"过滤器 / 选择集 / 导入任务"拆成独立 provider |
| 文件选择 | `file_picker` | Windows 可选目录 / 多文件；Android 仅多选文件（不提供目录导入，2026-12-17 从设计移除，D-043） |
| 哈希 | `crypto`（流式 SHA-256） | 大文件分块读取，避免一次性载入内存 |
| 图片处理 | `image`（纯 Dart，跑在 isolate） | 生成缩略图、读取尺寸、取动图首帧；不引入原生编译依赖 |
| 动图可见性 | 无额外依赖（2026-12-30 移除 `visibility_detector`） | 网格几何重算判断瓦片是否在视口内，控制播放/暂停（Issue #43） |
| 全局快捷键 | `hotkey_manager` | Windows 使用 `RegisterHotKey`，无需管理员权限 |
| 窗口控制 | `window_manager` | 窗口位置 / 尺寸持久化与恢复、前置、关窗分流到托盘（快捷面板的置顶 / 无边框 / 失焦隐藏已随面板移除，2026-12-17 `ux-fixes.md` D-UX03） |
| 剪贴板图片 | `super_clipboard` | 跨平台写入图片；Windows 上如遇兼容问题用 `win32` 写 DIB 兜底 |
| 分享 | `share_plus` | Android 系统分享面板；分享前规格化（动图压进可动规格、大图压缩）与显式 MIME 由应用侧完成（Issue #40 / #41，2026-12-30） |
| 国际化 | `flutter_localizations` + ARB | 首版简体中文 + 英文，文案全部走资源文件 |
| 字体加载 | Flutter `FontLoader` + `assets/fonts/` | 启动只加载默认字体 Noto Sans SC；其余字体懒加载；仅支持 TTF/OTF |
| 字体元数据 | `tief_fonts`（候选）或自研 `name`/`cmap` 解析 | 读取族名、显示名与语言覆盖；解析失败以文件名降级 |
| 偏好存储 | `shared_preferences` | 快捷键组合、默认排序、动图策略、明暗模式与主题色、语言与字体等轻量配置；与业务数据分离 |
| 日志 | `logging` + 自建文件 sink | 写入 `<root>/logs/`，按天滚动 |
| 在线搜索 HTML 解析 | `html: 0.15.8`（精确锁版本，2026-12-31，D-OS-13） | 仅用于斗图啦纯 SSR HTML 结果页 DOM 解析；传输层复用 `dart:io` `HttpClient` |

> 选择原则：优先纯 Dart 或成熟插件，减少自维护的原生代码；平台相关代码只允许出现在 `lib/platform/`。

## 3. 分层与目录结构

```text
lib/
├── main.dart                     # 启动、依赖装配、单实例检查
├── app/
│   ├── app.dart                  # PrismApp、主题、路由
│   ├── app_config.dart           # 开发者配置：默认语言、默认字体
│   ├── theme/                    # 预设色、派生色板、设计令牌与字体注入
│   ├── shell/                    # 响应式导航外壳：分组侧栏 / 底部 dock / 玻璃表面
│   ├── ui/                       # Glyph 图标集与通用 surface/list 封装
│   └── l10n/                     # ARB 与生成的本地化代码
├── core/
│   ├── db/                       # drift 表定义、DAO、迁移
│   ├── storage/                  # 数据根目录、文件移动、缩略图路径、自检
│   ├── hashing/                  # 流式 SHA-256、格式嗅探
│   ├── image/                    # 尺寸读取、首帧提取、缩略图生成
│   ├── fonts/                    # 字体模型、配置、字体目录扫描、name/cmap 解析、懒加载
│   ├── events/                   # 跨 feature 的数据变更信号（库页刷新）
│   ├── logging/
│   └── result.dart               # 统一错误模型
├── features/
│   ├── library/                  # 网格墙、筛选、排序、多选、收藏
│   ├── import_/                  # 导入向导、扫描、任务队列、缩略图队列、进度与结果
│   ├── tags/                     # 标签 CRUD、颜色、重命名合并
│   ├── backup/                   # 表情库 WebDAV 备份与恢复（cloud-sync，手动备份快照 + 选任意快照全量覆盖）
│   ├── takeout/                  # 全局快捷键 / 托盘 / 窗口控制（快捷面板已于 2026-12-17 移除，`ux-fixes.md` D-UX03）
│   ├── onboarding/               # 语言/字体第 1 步 + 功能介绍
│   ├── settings/                 # 设置、语言与字体、关于、许可证
│   └── common/                   # 通用组件、空状态、确认弹窗
└── platform/
    ├── platform.dart             # 抽象接口（快捷键、剪贴板、分享、窗口）
    ├── file_picker_service.dart  # 目录 / 多文件选择抽象
    ├── font_service.dart         # 系统字体枚举抽象（后续阶段实现）
    ├── windows/
    └── android/
```

字体资源位于 `assets/fonts/`：默认字体 Noto Sans SC、可选字体 Iosevka Curly Medium；`fonts.json` 只登记默认字体，其他 TTF/OTF 自动扫描。

依赖方向：`features → core`、`features → platform` 抽象接口；`core` 不依赖 `features`。

## 4. 启动流程

```mermaid
flowchart TD
    A[启动] --> B{已有实例运行?}
    B -- 是 --> B1[唤起已有窗口并退出]
    B -- 否 --> C[初始化日志与数据目录]
    C --> C1[读取 AppConfig]
    C1 --> C2[加载默认字体 Noto Sans SC]
    C2 --> D[打开 SQLite 并执行迁移]
    D --> E[清理 tmp 目录 + 孤儿文件自检]
    E --> F[加载设置、主题与语言/字体偏好]
    F --> F1{首次启动且语言/字体步骤未完成?}
    F1 -- 是 --> F2[引导第 1 步：语言与字体]
    F1 -- 否 --> G
    F2 --> G[展示主窗口（恢复上次窗口位置与尺寸）]
```

- 单实例（2026-12-17 强化，`ux-fixes.md` D-UX02）：Windows 命名互斥量（可配本地 socket / 命名事件通知），第二实例唤起第一实例后退出，避免数据库双写；Android 主 Activity `launchMode: singleTask` 复用已有任务；Linux 尽力不验收。
- 自检在后台 isolate 执行，不阻塞首屏；首屏只查第一页数据。
- 首启判断：`shared_preferences` 中的 `onboarding.completed` 标记；新增 `onboarding.typography_completed` 单独标记语言/字体步骤。未完成时在首页之上展示引导。
- 启动时只加载默认字体；其他开发者字体在打开字体选择器或首次选中时懒加载，避免 10 MB 级字体拖慢冷启动。
- 默认字体加载失败时继续启动，记录日志并回退到平台通用字体。

## 5. 导入流水线

> M2 详细设计（扫描规则、模块、接口、错误码、验收与实施拆分）见 [import.md](./import.md)（2026-12-13）。

```mermaid
stateDiagram-v2
    [*] --> 扫描
    扫描 --> 处理中: 得到待导入文件列表
    处理中 --> 处理中: 单文件: 复制→哈希→去重→入库→缩略图入队
    处理中 --> 完成: 全部处理完毕
    处理中 --> 已取消: 用户取消
    扫描 --> 失败: 目录不可读
    完成 --> [*]
    已取消 --> [*]
```

关键设计：

- **任务模型**：`ImportJob` 持有 `Stream<ImportEvent>` 与 `CancelToken`，UI 只订阅状态；取消后已完成的部分保留（符合"导入是增量操作"的直觉）。
- **并发度**：文件复制与哈希串行或 2–3 并发即可；缩略图生成放到独立队列，导入结束不等待缩略图完成。
- **进度语义**：进度 = 已处理文件数 / 扫描后确认的可导入候选数；扫描阶段显示不确定进度。
- **结果报告**：成功 N 张 / 跳过重复 M 张 / 失败 K 张（附失败原因：格式不支持 / 损坏 / 无权限）。
- **重复项**：直接跳过（D-012），不更新原记录（首版不提供"重新导入以更新"语义，因为文件内容相同则无需更新）。

### 5.1 格式嗅探与校验

- 读取文件头魔数判定真实格式，**不信任扩展名**：PNG（含 `acTL` 块则为 APNG）、JPEG、WebP（含 `ANIM` 块则为动图）、GIF。
- 判定失败即计入"失败：不支持的格式"。
- 尺寸读取失败视为文件损坏，不入库。

### 5.2 缩略图队列

- 队列持久化：`memes.thumb_name IS NULL` 即为待处理集合，启动时补跑，无需额外任务表。
- 生成失败重试 1 次；仍失败则保留 NULL，UI 回退原图。

## 6. 主界面数据流

```mermaid
flowchart LR
    F[FilterProvider<br/>标签集合/关键字/排序] --> Q[查询构造]
    Q --> DB[(SQLite)]
    DB --> P[分页结果 Provider]
    P --> G[网格墙]
    S[SelectionProvider] --> G
    G --> B[批量操作条]
    B --> DB
```

- **分页**：每页 60 条，滚动到底部追加；筛选条件变化时重置分页并清空选择集。
- **选择集**：以 `Set<int> memeId` 保存，跨页保留；切换筛选时提示或直接清空（首版直接清空并 toast 提示）。
- **收藏筛选**：与标签筛选同层，作为独立布尔过滤器参与查询。
- **随机抽一张**：在**当前筛选结果集**上执行随机查询，结果用弹窗展示，可直接复制/分享。

## 7. 平台集成设计

### 7.1 Windows 全局快捷键（快捷面板已移除）

> **2026-12-17 修订（`ux-fixes.md` D-UX03 / D-UX04）**：快捷面板（原单窗口形态切换：约 520×420、无边框、置顶、失焦隐藏）已从设计中移除；窗口状态机简化为 `normal ↔ hidden`（关窗进托盘 / 快捷键或托盘唤回）。

1. 用户按全局快捷键（默认 `Ctrl+Shift+M`，可在设置页录制修改并持久化到 `shared_preferences`）。
2. 主窗口隐藏则恢复显示（还原上次 bounds / 最大化态），当前页不是表情库则切到表情库页，并前置窗口；重复按下幂等（不隐藏、不翻页）。
3. 设置页保留录制式改键、冲突提示与「是否启用」开关，分组文案改「唤起主窗口快捷键」。

失败处理：快捷键被占用时 `RegisterHotKey` 返回失败，设置页给出"快捷键不可用，请更换"的明确提示（不变）。

另：关窗固定进托盘（D-UX06，移除 `close_to_tray` 开关）；窗口位置 / 尺寸跨重启持久化 + 越界回退（D-UX05，见 §16）。

### 7.2 剪贴板

- **触发入口（2026-12-14，D-037）**：网格瓦片单击 / 点按即复制（`click-copy.md`）；M4 面板选中复制已随面板移除（2026-12-17，`ux-fixes.md` D-UX03），其余入口沿用同一 `PlatformServices.copyImage` 契约。
- **实现**：`super_clipboard`（已在依赖）统一覆盖 Windows / Android / Linux；不走 MethodChannel。Windows 兼容预案不变：如遇问题用 `win32` 补写 DIB。
- **格式**：主格式为**原文件字节**（动图保留动画，D-C02）；非 PNG 另附一帧 PNG 兜底（动图取首帧），保证只认 PNG/DIB 的应用至少能粘贴出图。Windows 的 `DIB`/`BITMAP` 由 `super_clipboard` 从 PNG 合成。
- 动图复制到剪贴板时的 UI 提示：轻提示「已复制」（D-C03；原「角标提示已复制静态帧」由轻提示取代）。

### 7.3 Android 分享

- 通过 `FileProvider` 暴露缓存副本，`share_plus` 调起系统分享。
- 动图分享使用**原文件**，保留动画效果。

### 7.4 存储权限

- Android 11+ 使用 SAF 读取用户选择的文件（`file_picker` 多选），不申请全盘存储权限；不提供 SAF 目录树遍历（2026-12-17 从设计移除，D-043）。
- 导入采用"边读边写"，避免一次性申请大块内存。

### 7.5 字体与语言

- **默认字体**：随包 Noto Sans SC Regular（OFL-1.1）；启动阶段通过 `FontLoader` 注册，注入 `ThemeData.fontFamily`。
- **开发者字体**：扫描 `assets/fonts/`，只支持 `.ttf` / `.otf`；`fonts.json` 只登记默认字体，其余字体解析内部 `name` 表与 `cmap`，默认按当前语言覆盖过滤。
- **懒加载**：默认字体之外的文件在打开字体选择器或首次选中时加载；解析与加载在异步任务/isolate 中执行。
- **回退**：已选字体缺字、损坏或文件缺失时，自动切回 Noto Sans SC 并提示用户；持久化值同步更新。
- **语言**：`MaterialApp.locale` 由偏好驱动，系统语言优先（zh/en，其他回退 zh）；语言与字体全局唯一，不按语言分别设置。
- **系统字体**：本期不实现全量枚举，仅提供通用族映射（系统默认/衬线/等宽）；`platform/font_service.dart` 保留接口。
- 详细需求与决策见 [custom-fonts.md](./custom-fonts.md)。

## 8. 可靠性与错误处理

| 场景 | 策略 |
| ---- | ---- |
| 数据库打开失败/损坏 | 提示并提供"备份损坏库并重建"入口，不静默丢数据 |
| 导入中断（崩溃/断电） | 启动自检清理 `tmp/` 与孤儿文件；数据库记录与文件不一致时以文件为准补齐缩略图 |
| 图片解码失败 | 瓦片显示占位图 + 错误角标，不阻塞整屏渲染 |
| 磁盘空间不足 | 可探测时导入前检查剩余空间（估算：待导文件总大小 × 1.2），不足则拒绝；不可探测时运行中按 `diskFull` 处理 |
| 快捷键冲突 | 明确报错，引导更换 |
| 日志 | 默认 info 级；设置页可打开日志目录，便于用户反馈问题 |

## 9. 性能预算

| 指标 | 目标 |
| ---- | ---- |
| 冷启动到首屏可交互 | < 1.5 s |
| 首页首屏（60 条缩略图） | < 500 ms 完成占位与首批加载 |
| 网格滚动 | 稳定 60 fps |
| 标签筛选响应（1 万张） | < 100 ms |
| 单张导入（复制 + 哈希 + 探测 + 入库） | < 300 ms（1 MB 以内文件，不含缩略图） |
| 缩略图生成（后台） | 单张 ≤ 300 ms；1,000 张 ≤ 5 min（单并发） |
| 常驻内存 | < 400 MB（1 万张库，浏览中） |

## 10. 构建与发布

- **应用标识**：`icu.namophice.littlememe`（Android 包名、Windows 应用 ID 统一）；显示名 `Little Meme`（D-033）
- **版本号**：`MAJOR.MINOR.PATCH+BUILD`，与 Git tag 对齐（当前发布 `v0.2.1` 正式版已于 2027-01-01 发布；上一发布 `v0.2.0` 正式版于 2026-12-31 发布；上一发布 `v0.1.4` 正式版于 2026-12-30 发布；上一发布 `v0.1.3` 正式版于 2026-12-29 发布（由 `v0.1.2` 调整）；`v0.1.2` 正式版于 2026-12-28 发布；上一发布 `v0.1.2-beta.1` 已于 2026-12-27 发布，2026-12-27 由 `v0.1.2-beta.0` 调整（`v0.1.2-beta.1.md` D-UX47）；`v0.1.2-beta.0` 于 2026-12-26 由 `v0.1.1-beta.2` 调整（`v0.1.2-beta.0.md` D-UX43）；`v0.1.1-beta.2` 于 2026-12-25 由 `v0.1.1-beta.1` 调整（D-055）；`v0.1.1-beta.1` 于 2026-12-24 由 `v0.1.1-beta.0` 调整；原口径见 `import-confirm.md` D-UX12）。
- **Windows**：`flutter build windows --release`，产物为目录形态；打包为 zip 绿色版，后续再考虑安装器（Inno Setup / MSIX）。
- **Android**：`flutter build apk --release --split-per-abi`，首版提供 `arm64-v8a`，必要时补 `armeabi-v7a`；使用自有签名密钥，密钥不入库。**本次发布（v0.2.0）仅构建 release 版 APK，不构建、不发布 debug 版 APK（2026-12-24，D-052；版本号 2026-12-25 由 D-055 调整为 beta.2；2026-12-26 D-UX43 调整为 v0.1.2-beta.0；2026-12-27 D-UX47 调整为 v0.1.2-beta.1；2026-12-29 调整为 v0.1.3；2026-12-30 调整为 v0.1.4；2026-12-31 调整为 v0.2.0；2027-01-01 调整为 v0.2.1）**。
- **签名正式化（2026-12-25，D-053）**：release 优先用自有密钥签名（`android/key.properties` 驱动 `signingConfigs.release`），密钥不入库、经 GitHub 机密变量注入 CI；本地无 `key.properties`（或字段不全）时回退 debug 签名、不阻断本地开发，CI 侧机密变量缺失则「配置签名」步骤显式失败（不回退 debug 签名）。
- **CI（可选）**：GitHub Actions 在打 tag 时构建双端产物并附加到 Release。
- **macOS / Linux（实验性，Issue #19 / `macos-linux-packaging.md`）**：`macos/` 平台工程（bundle id `icu.namophice.littlememe`，显示名 `Little Meme`，沙盒关闭、不签名不公证）；产物 Linux x64 `tar.gz` 绿色包、macOS universal `.dmg`（`tool/ci/package_*.sh` + `.github/workflows/build-*.yml`）；验收以 CI 构建 + 自动化测试为准，未经真机验证（D-PKG-07 / D-PKG-08）。
- **GPL 合规**：Release 页面附源码链接；应用内"关于"页展示许可证与源码地址。

## 11. 风险与对策

| 风险 | 影响 | 对策 |
| ---- | ---- | ---- |
| APNG 在部分平台解码不支持 | 动图变静态 | 导入时用 `image` 校验可解码性；不支持则转存为 GIF 或标记为静态并提示 |
| Android 不提供目录导入 | 移动端无法整目录导入 | 已接受：仅多选文件并明确提示（2026-12-17 移除 SAF 方案，D-043） |
| Windows 剪贴板格式兼容性 | 部分 IM 粘贴失败 | 同时写 PNG + DIB；在 README 标注已知兼容问题 |
| 单窗口切面板的体验割裂 | 面板切换有延迟/状态丢失 | **已随快捷面板移除（2026-12-17，`ux-fixes.md` D-UX03）**；保留的教训：形态切换前保存窗口状态（现用于跨重启 bounds 持久化，D-UX05） |
| 大图解码内存峰值 | 卡顿或 OOM | 网格只加载缩略图；详情页按屏幕尺寸解码，禁止原图直出 |
| 纯 Dart 图片处理较慢 | 批量导入耗时长 | 导入在 isolate 中执行，进度可见、可取消；缩略图异步补全 |
| 内置 CJK 字体体积较大 | 安装包增大、下载成本上升 | 首版接受 Noto Sans SC 体积；后续评估子集化或按需下载；发布说明标注体积变化 |
| 字体内部名称/`cmap` 解析失败 | 字体无法显示或误判语言覆盖 | 解析失败以文件名降级并记录日志；默认字体元数据由 `fonts.json` 提供，不依赖解析 |
| 已选字体缺字/被移除 | 中文显示为方框或回退字体 | 默认按语言过滤；异常时自动切回 Noto Sans SC 并提示 |
| 字体许可证不合规 | GPL 分发风险 | 默认字体附完整 OFL；开发者字体需登记来源与许可证；发布前审查 |
| GPL 导致的生态限制 | 无法被闭源项目复用 | 已在需求阶段确认接受（D-017） |
| `prism_ui` 处于 0.x，API 可能变动 | 升级或编译失败、观感回退 | 精确锁 0.1.3；主题与外壳封装在 `app/theme`、`app/shell`；升级前跑视觉与交互清单；必要时按 GPL 内联维护 |
| UI 全量迁移导致功能回归 | 现有页面与测试大面积失败 | 分阶段迁移（主题→外壳→页面→组件/图标），`material_ui` 过渡共存，每阶段保持可运行 |
| Android 实时模糊拖累低端机 | 网格滚动掉帧、发热 | Android 不做实时背景模糊；玻璃仅限外壳与浮层，限制层数与重绘边界（D-V06） |
| 新旧品牌图标缓存 | 用户仍看到旧图标 | 同步更新 adaptive icon / `.ico` / README / 社交预览；发布说明提示 |

## 12. 里程碑建议

| 阶段 | 内容 | 产出 |
| ---- | ---- | ---- |
| M1 骨架 | 项目初始化、数据层、目录与自检、基础主题 | 可启动空壳 |
| M1.5 视觉重构 | `prism_ui` 迁移、主题色、导航外壳（侧栏/dock）、品牌资产 | FlClash 预览版风格与可切换主题 |
| M2 导入 | 目录（Windows）/ 文件导入、哈希去重、缩略图、进度与报告 | 已实施（2026-12-13，见 `import.md`） |
| M3 浏览与整理 | 网格墙、标签 CRUD、批量打标签、筛选排序、收藏、删除 | 已实施（2026-12-15，见 `library-organize.md` §11） |
| M4 取用 | 剪贴板复制、Android 分享、Win 快捷键（快捷面板已于 2026-12-17 移除，改唤起主窗切表情库，见 `ux-fixes.md`） | 已实施（2026-12-15，见 `take-out.md` §11；剪贴板复制已随 click-copy 提前交付） |
| M5 收尾 | 设置页、简中/英文 i18n、语言与字体选择、日志、打包发布、README/LICENSE | ✅ 已完成（2026-12-25 发布 **v0.1.1-beta.2**；2026-12-25 由 v0.1.1-beta.1 调整，D-055；2026-12-24 由 v0.1.1-beta.0 调整；原口径 2026-12-17 由 v0.1.0 调整，`import-confirm.md` D-UX12）· 已发布 **v0.1.2-beta.1**（2026-12-27，D-UX47；上一口径 v0.1.2-beta.0，2026-12-26，D-UX43）· v0.1.2 正式版（2026-12-28）· 已发布 **v0.1.3** 正式版（2026-12-29）· 已发布 **v0.1.4** 正式版（2026-12-30）· 已发布 **v0.2.0** 正式版（2026-12-31）· 已发布 **v0.2.1** 正式版（2027-01-01） |

## 13. 字体与语言迭代（2026-12-12）

需求与决策见 [custom-fonts.md](./custom-fonts.md)（D-F01–D-F19）。**已实现（T-F01–T-F08）。**

### 13.1 分层与关键文件

```text
lib/core/fonts/
  font_preference.dart       # FontSource / FontPreference（来源 + 族名唯一标识）
  font_family_info.dart      # 字体清单项、通用字体族 kind
  sfnt_parser.dart           # TTF/OTF name/cmap/OS2/head 最小解析（纯 Dart）
  language_coverage.dart     # zh/en 探针字符字形覆盖检测（D-F13）
  bundled_font.dart          # 解析完成的开发者字体资产
  font_config.dart           # fonts.json（默认字体元数据）读取与校验
  bundled_font_loader.dart   # 目录扫描 + isolate 解析 + FontLoader 懒加载注册
  font_catalog.dart          # 清单合并 / 排序 / 默认标记 / 语言过滤 / 搜索
  font_resolver.dart         # 用户选择 > 配置默认 > 平台默认；回退判定
  font_providers.dart        # 数据源 Provider（AssetBundle 可注入，便于测试）
lib/platform/
  font_service.dart          # SystemFontService 接口 + 枚举结果（T-F04 预留）
  windows/windows_font_service.dart   # Segoe UI / Georgia / Consolas
  android/android_font_service.dart   # sans-serif / serif / monospace
lib/app/
  app_config.dart            # AppConfig：默认语言 / 默认字体（D-F04 / D-F11）
  fonts/font_app_providers.dart       # 字体清单与活动字体控制器（回退 + 提示）
  theme/app_theme.dart       # ThemeData(fontFamily / fontFamilyFallback)
lib/features/
  common/widgets/font_picker_panel.dart + font_picker_dialog.dart
  onboarding/presentation/onboarding_page.dart   # 引导第 1 步（语言与字体）
  settings/…                 # “语言与字体”分组、恢复默认字体
```

依赖方向保持 `features → core`、`features → platform`，core 不依赖 features。

### 13.2 启动流程

1. `main()` 在 `runApp` 前读取 `assets/fonts/fonts.json`，用 `FontLoader`
   注册默认字体 Noto Sans SC（5s/10s 超时，失败只记录日志，不阻塞启动）。
2. `runApp` 后，字体清单 Provider 异步扫描 `assets/fonts/` 并在 isolate
   （`compute`）中解析 `name` / `cmap`；打开选择器或选中字体时懒加载注册。
3. `ActiveFontController` 解析全局生效字体：用户已保存选择 > 配置默认字体 >
   平台默认字体；已选字体缺失/损坏或切换语言后缺字时自动切回默认字体，
   通过全局 ScaffoldMessenger 提示（D-F16），提示消费后同步更新持久化。

### 13.3 回退规则（D-F16 / D-F13）

- 已保存字体不在清单中（卸载/损坏）→ 切回默认字体 + SnackBar 提示。
- 选择字体时的语言 ≠ 当前语言且字体缺字 → 切回默认字体 + 提示
  （记录 `settings.font_language` 用于判断）。
- 用户在当前语言下通过“显示全部字体”主动选择缺字字体 → 尊重选择，不回退。
- 默认字体也不可用 → 静默回退平台默认字体（Segoe UI / sans-serif）并记日志。

### 13.4 平台能力矩阵（本期）

| 能力 | Windows | Android | 说明 |
| ---- | ---- | ---- | ---- |
| 通用字体族映射 | Segoe UI / Georgia / Consolas | sans-serif / serif / monospace | T-F03 已实现 |
| 系统字体全量枚举 | 接口预留，返回空列表 + 原因 | 同左 | T-F04 后续阶段 |
| 开发者字体动态注册 | FontLoader | 同左 | T-F02 已实现 |
| 缺字回退 | 支持 | 支持 | 已实现 |

## 14. 视觉、主题与品牌重构（2026-12-12）

> 需求、决策与验收见 [visual-refresh.md](./visual-refresh.md)（D-V01–D-V10）。**状态：✅ 已实施（T-V01–T-V09，86 测试全绿）。**

### 14.1 依赖与许可

- 新增 `prism_ui: 0.1.3`，**精确锁定**（不用 `^`）；GPL-3.0，与项目协议兼容。
- 应用根组件由 `MaterialApp` 改为 `PrismApp`；主题、导航、弹层与反馈统一使用 `prism_ui`。
- `material_ui` 仅作迁移期过渡，不再新增 Material 组件；迁移完成后评估移除。
- “关于 / 许可证”列出 `prism_ui` 版本与 GPL-3.0 信息。

### 14.2 分层与关键文件

```text
lib/app/
  theme/
    theme_preset.dart        # 8 套预设（ID、名称、种子色、默认标记）
    theme_preference.dart    # ThemePreference：模式 + 预设 ID
    app_theme.dart           # fromSeed + vivid + 字体注入 + 设计令牌
    theme_providers.dart     # 主题控制器（读取/写入偏好）
  shell/
    app_shell.dart           # PrismScaffold + 响应式导航切换
    navigation_sidebar.dart  # 桌面分组侧栏（导航 + 标签分组）
    navigation_dock.dart     # 移动端底部 dock
    glass_surface.dart       # 玻璃表面封装（按平台降级）
  ui/
    icons.dart               # Glyph 图标集（首批 24 个）
    surfaces.dart            # 卡片/分组列表/浮层通用封装
```

依赖方向不变：`features → core`、`features → platform`；`core` 不依赖 UI 组件。

### 14.3 主题状态与启动

- 启动时在 `runApp` 前读取明暗模式与主题色预设 ID（设备本地偏好），避免首帧闪色；键名与类型由实施/数据建模角色确认。
- 主题色预设 ID 仅存设备本地偏好，不进入数据库与未来同步（与 D-F18 一致）。
- 未知预设 ID、色值解析失败 → 回退 `sky` 并记日志（迭代二 D-V12 起默认改天青）；不做运行时调色。
- 主题构建只读取活动字体，不写入字体偏好；字体与主题互不覆盖。
- 对比度由固定预设 + 单元测试拦截，不在运行时自动修正颜色。

### 14.4 导航外壳与响应式

| 宽度 | 布局 |
| ---- | ---- |
| ≥ 1080 px | 完整分组侧栏（264 px） |
| 840–1080 px | 图标轨（88 px） |
| < 840 px | 移动布局：底部 dock + 顶部 chips |

- 桌面侧栏 = 主导航（库/导入/标签管理/设置）+ 可折叠标签分组；折叠状态持久化。
- 移动 dock 4 项：库 / 标签 / 导入（居中强调）/ 设置。
- 导航切换保持筛选、搜索、排序与滚动位置；冷启动重置为「全部」。
- 返回键顺序：退出多选 → 关闭 sheet/详情 → 回到「库」→ 退出应用。

### 14.5 玻璃与性能

- 玻璃仅用于侧栏、工具栏、dock、sheet、弹层与多选条；图片网格不使用。
- Windows 使用真实背景模糊；Android 使用半透明表面，不做实时模糊；Windows 在系统关闭透明效果或远程会话时退化为不透明表面。
- 同屏玻璃层上限 3 层，每层 `RepaintBoundary`；玻璃不得进入网格瓦片重绘路径。
- 滚动稳定性以 §9 的 60 fps 预算为准。

### 14.6 迁移顺序与测试

1. T-V01 主题预设 + 偏好 + 对比度测试；
2. T-V02 根组件切换 `PrismApp`；
3. T-V03 响应式外壳（侧栏/dock/玻璃）；
4. T-V04–T-V06 页面、组件/图标、主题色设置；
5. T-V07–T-V09 品牌资产、测试迁移与文档归档。

现有 64 个测试的 `MaterialApp` 包装、`Scaffold`/`SnackBar`/Material 控件断言需同步迁移；新增主题切换、导航状态与对比度测试。详细映射见 [visual-refresh.md](./visual-refresh.md) §12。

### 14.7 实施偏差（2026-12-12 落地记录）

实施按计划 v2 完成，与本节设计存在以下偏差：

| 项 | 设计 | 实施 | 说明 |
| ---- | ---- | ---- | ---- |
| D2 | 桌面分组侧栏考虑复用 `NavigationSidebar` | 自建 `shell/grouped_sidebar.dart`；`NavigationSidebar` 仅用于 840–1080 图标轨 | 侧栏需承载可折叠标签分组，`NavigationSidebar` 只有扁平日导航 |
| D3 | 导入作为导航项 | 导入是动作项：调 `showImportOptionsSheet`，不切换页面段（2026-12-17 起改为直接打开系统选择器，来源弹层下线，见 `interaction-refine.md`） | 避免为空页面造路由 |
| D-V09 | 侧栏折叠状态本期内存态 | 布尔键 `settings.sidebar_tags_collapsed` 持久化 | 用户确认持久化 |
| D-V10 | 前景色用 `estimateBrightnessForColor` 判断 | 直接比较黑/白与主色对比度取高者 | 实测 estimate 固定阈值对暖橙误判白字（3.17:1）；直接比较保证较优者恒 ≥4.58:1 |
| 文件结构 | §14.2 规划 `theme_preference.dart`、`theme_providers.dart`、`ui/icons.dart`、`surfaces.dart` | 主题色并入 `AppSettings`/`SettingsController`（D1）；图标集直接复用 `prism_ui` `Glyphs.*` + 自绘 4 个导航 Glyph | 无独立 ThemeController；避免重复造轮 |
| 840–1080 档 | 图标轨 + 标签滑出面板 | 仅图标轨（`NavigationSidebar(expanded: false)`） | 滑出面板已于 2026-12-17 从设计中移除（D-043） |

## 15. M3 浏览与整理（2026-12-14）

> 需求、交互规格与查询契约见 [library-organize.md](./library-organize.md)（FR-M3-01–15 / D-M3-01–13）。**状态：已实施（2026-12-15）。**

### 15.1 分层与职责

- **数据层**（`lib/core/db/daos/`）：`MemeDao` 新增筛选计数 / 筛选分页 / 随机抽取 / 收藏 / 按 id 查询；`TagDao` 新增重命名 / 改色 / 合并事务（改色入口已由 `interaction-refine.md` 取消，颜色改程序随机生成）；删除表情由应用层事务包裹 `deleteByIds` + `purgeEmptyTags`。不依赖 features。
- **应用层**（`lib/features/library/application/`）：`LibraryFilterController`（筛选与搜索状态、随机种子）、`LibrarySelectionController`（多选选中集与锚点）、`libraryGridProvider`（筛选 + 分页 provider）、`MemeActionsController`（收藏 / 取消收藏 / 批量标签 / 删除 / 随机抽取）。
- **应用层**（`lib/features/tags/application/`）：`TagManagementController`（新建 / 改色 / 重命名合并 / 删除 / 显式合并，并与库页筛选选中集联动；改色入口已由 `interaction-refine.md` 取消，新建改为自动随机赋色）。
- **表现层**：`library_page.dart`（工具条、计数、快捷键、返回键）、`meme_grid.dart`（多选、角标、悬停快捷条、右键菜单、动图播放、分页触发）、多选操作条、批量标签面板、`tags_page.dart`。
- **平台能力**：随机抽一张与瓦片点击复用既有 `PlatformServices.copyImage`（不新增平台分支）。

### 15.2 依赖与约束

- 不新增依赖（`visibility_detector` 已于 2026-12-30 随 Issue #43 移除，可见性改为网格几何重算；`super_clipboard` 已在 `pubspec.yaml`）；不改 schema v1、不改偏好键；不改导入流水线与复制内容契约。
- `memeCountProvider` 改为按当前筛选条件（含搜索交集）计数；`importFiltersM3Hint` 提示键删除。
- 依赖方向保持 `features → core`、`features → platform`；`core` 不依赖 features。
- 性能：万级库下分页 120 条 / 页；筛选、搜索、计数查询按 `data-model.md` §4.1 / §4.6 的索引与 CTE 形状实现；动图同屏播放并发 ≤ 8 张。

### 15.3 后续里程碑（不在 M3）

- M4 全局快捷键注册与录制、Android 系统分享（已于 2026-12-15 实施，见 `take-out.md`）；M4 快捷面板已于 2026-12-17 从设计中移除（`ux-fixes.md` D-UX03）。
- 详情预览、840–1080 px 标签滑出面板、Android SAF 目录导入已于 2026-12-17 从设计中移除（Q82 → D-043）。

## 16. 桌面体验与界面修正（2026-12-17）

> 需求、决策与验收见 [ux-fixes.md](./ux-fixes.md)（FR-UX01–07 / D-UX01–07 / T-UX01–08）。**状态：已实施（2026-12-17）。**

- **单实例**：`SingleInstanceService`（命名互斥量 + 命名事件 / 管道通知已有实例唤起，失败按多实例兜底记日志）；Android `singleTask`；启动流程 §4 已同步。
- **窗口状态机**：`normal ↔ hidden`（panel 形态与失焦收盘移除）；快捷键 `onPressed` 契约改「显示主窗 + 切表情库 + 前置」，幂等不隐藏。
- **窗口持久化**：偏好新增 `settings.window_bounds`（JSON：x/y/w/h/maximized），关窗 / 退出前保存、启动 / 唤出时恢复，恢复前做可见区域交集校验，越界回退默认居中。
- **关窗常驻**：桌面关窗一律 `hideToTray`，移除 `settings.close_to_tray` 读写与设置页开关（存量键忽略）；退出唯一入口为托盘菜单；Android 无托盘、行为不变。
- **设置页**：去页面级 title 与顶部介绍文本；快捷键分组改名；托盘开关移除。
- **棋盘格**：所有图片预览位在图片下层垫固定浅色棋盘格（16 px、`#FFFFFF` / `#E8E8E8`、不随主题），不检测透明通道统一垫底；瓦片 1 px 内描边保留。**（2026-12-26 修订，见 [no-crop.md](./no-crop.md) D-UX30 / D-UX31：棋盘格仅垫在图片显示矩形下方；图片改为 `BoxFit.contain` 居中完整显示，留边露出斜线纹底）**

## 17. 导入确认弹窗修正与版本号（2026-12-17）

> 需求、决策与验收见 [import-confirm.md](./import-confirm.md)（FR-UX08–12 / D-UX08–12 / T-UX09–13）。**状态：已实施（2026-12-17）。**

- **确认弹窗（步骤 2）**：去 title 与来源，信息区仅「已选 N 个文件 + 总大小」；目录流程保留「包含子目录」开关于信息区下方；按钮上下双排、居中、铺满内容区（重新选择在上、开始导入主按钮在下）；文件 / 目录、双端同一规格。
- **重新选择**：重开系统选择器（文件 → 多选、目录 → 目录），重选后重新扫描刷新信息区；选择器内取消 → 返回原弹窗、原选择不变。
- **移动端高度**：随内容自适应，无固定 / 最小高度；溢出时内容区滚动、按钮固定可见。
- **版本号**：全处 `0.1.1-beta.0`（pubspec build 递增、Windows 数字段 `0.1.1.0` + 字符串字段 `0.1.1-beta.0`、Android versionName + versionCode 递增、关于页单一来源、tag `v0.1.1-beta.0`、根 README 中英 6 处、CHANGELOG 标题、本文档 §10 / §16 相关口径）。

## 18. v0.1.2-beta.0 需求批次（2026-12-26）

> 需求、决策与验收见 [v0.1.2-beta.0.md](./v0.1.2-beta.0.md)（FR-UX33–42 / Q-UX24–27 / D-UX32–43 / T-UX36–45 / AC-UX34–42）。**状态：已实施（2026-12-26，T-UX36–45 与 `no-crop.md` T-UX32–35 全部实现并通过测试，用户确认）。**

- **存储路径（D-UX32 / D-UX36）**：数据目录（`littlememe.db` / `thumbs` / `tmp` / `logs`）不可修改；表情包文件根目录可配置（默认 `<数据目录>/memes/`，偏好 `settings.meme_dir`），仅桌面端设置页提供入口；导入写入、自检、缩略图源路径、复制 / 分享读取均统一从「表情包文件根目录」解析；更改目录时复制 → 校验 → 切换配置 → 清理旧文件，失败 / 取消保留原目录与原配置。
- **平台分支清理（D-UX37）**：Android 设置页不显示快捷键分组，启动不注册全局快捷键、不绑定唤起主窗切页逻辑；桌面快捷键三件套保持不变。
- **库页入口（D-UX38 / D-UX39 / D-UX40）**：桌面工具条移除「仅收藏」（侧栏 ★ 收藏保留）；移动筛选胶囊加入「仅收藏」于全部 / 未打标签之间、行 2 开关移除；多选操作条改底部居中悬浮胶囊容器 + Wrap 自动换行 + 保留「已选 N 张」；多选操作条新增「全选」按钮（仅当前已加载项，双端）。
- **Android 通知与最近任务（D-UX41 / D-UX42）**：常驻通知定时检测（30 秒 + 回前台补检），缺失即按同一通知 ID 重建并确保 `specialUse` 前台服务存活；新增「隐藏程序后台界面」开关（偏好 `settings.hide_from_recents`，默认关），开启前二次确认弹框提醒锁定后台，确认后调用 `setExcludeFromRecents(true)`，关闭直接恢复，失败回退并提示。
- **版本号（D-UX43）**：当前 / 待发布版本由 `v0.1.1-beta.2` 调整为 `v0.1.2-beta.0`（仅改当前口径，历史记录保留；build / versionCode 递增）。

## 19. 主界面在线搜索与表情包市场接入（2026-12-31）

> 需求、决策与验收见 [online-search.md](./online-search.md)（D-OS-01–19 / FR-OS-01–09 / AC-OS-01–12 / T-OS-01–07）。**状态：已实施并通过测试（2026-12-31，分支 `38-feature`）。**

- **新增模块与依赖方向**：新增 `lib/features/online_search/`，分 `domain/`（`MemeMarket` 契约与错误码）、`data/`（`MarketHttpClient` + `DoutulaMarket` 适配器）、`application/`（`marketRegistryProvider`、`OnlineSearchController`、`SearchImageCache`、`SearchImportService`）、`presentation/`（`SearchResultGrid`、`SearchResultTile`、`SearchStateViews`）；`settings`、`library` 与 `online_search` 均只依赖 `MemeMarket` 抽象与 `marketRegistryProvider`，业务层不耦合斗图啦 URL 与 DOM 选择器。
- **公共件抽取**：`lib/features/library/presentation/grid_visibility.dart` 抽出几何可见集重算 `GridVisibilityController` 与公共图片框 `GridTileFrame`，供 `MemeGrid` 与 `SearchResultGrid` 共用；`ImportItemResult` 增加可选 `meme` 字段供隐性导入复用。
- **网络与缓存策略**：传输层沿用 `dart:io` `HttpClient`（不引入 `http`），仅精确锁版本新增 `html: 0.15.8` 用于 HTML DOM 解析；搜索图片缓存落盘 `<root>/tmp/search/`（启动 `paths.clearTmp()` 自动清理，总量上限 256 MB、下载并发 ≤ 2、单图 > 2 MB 展示懒加载、点击导入走既有 100 MB / 32 MP 上限）；进入搜索态时清空本地多选与播放槽，退出时清空播放槽并 bump `memePlaybackResyncProvider`。
- **接入市场与致谢**：调研确认 `doutuba.com` 源站不可达，经用户确认接入 **斗图啦**（`https://www.doutula.com`，备用主机 `https://www.doutupk.com`）；中英文 README 与设置页「关于」区从 `marketRegistryProvider` 展示名称、链接、致谢与版权提示。
