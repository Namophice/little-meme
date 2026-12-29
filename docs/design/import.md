# 导入流水线专题设计（M2）

> 状态：已实施（T-IM-01..11，2026-12-13）；导入入口流程 2026-12-17 由 [interaction-refine.md](./interaction-refine.md) §2.1 修订；**步骤 2 确认弹窗规格 2026-12-17 由 [import-confirm.md](./import-confirm.md) 修订（去 title 与来源、按钮双排、「重新选择」重开选择器、移动端高度自适应）**
> **2026-12-18 注记（见 [settings-options.md](./settings-options.md) D-UX22）**：「**不做前台服务**」（§2.1 平台矩阵 / §13 Q-I04）的既有口径被**局部推翻**：Android 新增前台服务用于「常驻通知栏入口」，但**导入任务仍不用前台服务**（被系统杀死仍中断）。
> **2026-12-18 取代注记（见 [ux-refine.md](./ux-refine.md) D-UX13）**：§3.2 **步骤 4 结果页**（结果弹框 + 失败明细 + 重试失败项 + 查看库）被**废弃**，改为导入结束后发一条 Toast（成功 / 跳过 / 失败计数）；REQ-IM-08 界面入口部分废弃（失败明细只写日志，不再提供重试与查看详情）；步骤 3 进度页与取消确认不变。
> **2026-12-30 修订注记（见 [progress-dialog.md](./progress-dialog.md)）**：§3.3「关闭 / 返回只最小化」被 **D-PDG-01 推翻**（进度中关闭 / 退出全途径禁用，移除「最小化」）；§3.2 步骤 3 的「关闭 = 最小化」移除；REQ-IM-07「不阻塞浏览」被 **D-PDG-04 修订**（进度中模态阻塞）；D-UX13 的「导入完成发 Toast」被 **D-PDG-03 修订**（进度页终态兼作结果态，关闭后不再发 Toast）。
> 最后更新：2026-12-17
> 关联文档：`requirements.md` §3.1 / §3.8 / §4、`architecture.md` §5 / §7.4 / §8 / §9、`data-model.md` §5 / §6、`ui-design.md` §7
> 决策来源：D-009、D-012、D-016、D-022、D-034、D-035

## 1. 背景与目标

### 1.1 要解决的问题

用户把表情包散落在多个本地目录中，需要一个动作把「目录 / 一批文件」安全地收进应用：复制到应用专属目录、按内容去重、生成缩略图、给出可追溯的结果报告，并且全程不阻塞浏览。

### 1.2 本期目标

- Windows 支持**目录导入**（默认递归，可关闭）与**文件导入**（多选，单文件为 N=1）。
- Android 支持**文件导入**（多选）；不提供目录导入（2026-12-17 从设计中移除，D-043）。
- 导入结果可量化：成功 / 跳过重复 / 失败，失败项可查看、可重试（仅瞬时错误）。
- 导入任务可取消、可最小化；已完成部分保留。
- 导入成功后库页可见；缩略图异步补齐，不阻塞入库。

### 1.3 现状核实（2026-12-13，仅依据目录与文件名）

| 能力 | 现状 | 依据 |
| ---- | ---- | ---- |
| 导入入口弹层 | 已有 | `lib/features/import/presentation/import_options_sheet.dart`；库页与外壳已调用 |
| 扫描 / 任务 / 进度 / 取消 / 落库 / 缩略图 | 未实现 | `lib/features/import/` 无 application、domain 层；`lib/core/` 无 `hashing/`、`image/` |
| 数据表与 DAO | 已有 | `lib/core/db/tables.dart`、`daos/meme_dao.dart` |
| 导入测试 | 无 | `test/` 下无导入相关文件 |

结论：**导入流水线未实现**，只有来源选择 UI。本设计以 `data-model.md` §6 的入库顺序与 `architecture.md` §5 的流水线为基线。

### 1.4 非本专题

- 品牌显示名 `Little Meme` 的落地（D-033 / T-B01）不在导入专题内，规格见 `requirements.md` §4。
- 标签编辑、网格墙、收藏、删除等属于 M3，本专题只约定「导入后如何通知库页刷新」。
- 不改数据库表结构。若实施中发现确需新增字段（如缩略图失败计数），必须回到设计 / 数据建模角色，不允许自行加列。

## 2. 范围与优先级

| 编号 | 需求 | 优先级 | 来源 | 状态 |
| ---- | ---- | ---- | ---- | ---- |
| REQ-IM-01 | Windows 目录导入，支持递归开关 | P0 | requirements §3.1、D-016、D-035 | 已实施（2026-12-13） |
| REQ-IM-02 | Windows / Android 文件导入，支持多选 | P0 | requirements §3.1、D-035 | 已实施（2026-12-13） |
| REQ-IM-03 | 按内容嗅探格式，不信任扩展名 | P0 | architecture §5.1 | 已实施（2026-12-13） |
| REQ-IM-04 | SHA-256 去重，重复跳过并计数 | P0 | requirements §3.1、D-012 | 已实施（2026-12-13） |
| REQ-IM-05 | 复制到应用目录，随机编码命名，按编码分片 | P0 | requirements §3.1、D-005、D-007 | 已实施（2026-12-13） |
| REQ-IM-06 | 异步生成缩略图，失败不阻塞入库 | P0 | architecture M2、D-022、D-034 | 已实施（2026-12-13） |
| REQ-IM-07 | 扫描 / 导入进度可见，可取消，不阻塞浏览 | P0 | requirements §3.8、ui-design §7 | 已实施（2026-12-13） |
| REQ-IM-08 | 结果报告（成功 / 跳过 / 失败）与失败重试 | P1 | ui-design §7、D-034 | 已实施（2026-12-13） |
| REQ-IM-09 | 导入完成后库页自动刷新 | P0 | D-034 | 已实施（2026-12-13） |
| REQ-IM-10 | 导入过程不强制打标签 | P0 | D-009 | 保持不变 |
| REQ-IM-11 | 全局单任务；重复触发聚焦当前任务 | P1 | ui-design §7、本设计 D-I07 | 已实施（2026-12-13） |
| REQ-IM-12 | 崩溃 / 退出后清理中转文件，启动自检兜底 | P1 | data-model §6、architecture §8 | 已实施（2026-12-13） |

### 2.1 平台矩阵

| 能力 | Windows | Android | 说明 |
| ---- | ---- | ---- | ---- |
| 目录选择 | ✅ | ❌ | Android 不提供目录导入（2026-12-17 起 SAF 方案已从设计移除，D-043） |
| 递归子目录开关 | ✅ | — | 默认开启（D-016） |
| 多文件选择 | ✅ | ✅ | 单文件是 N=1 的特例（D-I02） |
| 后台导入（应用存活期间） | ✅ | ✅ | 应用被系统杀死即中断，不做前台服务 |
| 缩略图生成 | ✅ | ✅ | 纯 Dart `image`，isolate 中执行 |

### 2.2 明确不在本期范围

- Android 目录导入与 SAF 树遍历（2026-12-17 从设计中移除，D-043：Android 仅多选文件）。
- 导入任务跨应用重启续跑。
- 从剪贴板、拖拽、URL、云盘直接导入。
- 导入时批量打标签、自动标签、智能分类。
- 导入后自动跳转库页（结果页提供「查看库」）。
- 视频、RAW、BMP 等未列入支持格式的内容。
- 多任务并行导入。

## 3. 用户流程

### 3.1 入口

> 2026-12-17 修订（[interaction-refine.md](./interaction-refine.md) §2.1 / D-IR01 / D-IR05）：来源选择弹层下线，入口直接打开系统选择器；目录导入入口仅保留在空库空态与首启引导（桌面）；扫描后的确认 / 进度 / 结果流程不变。

| 入口 | 行为 |
| ---- | ---- |
| 桌面侧栏 / 图标轨「导入」 | 直接打开系统多选文件选择器；取消无后续动作 |
| 移动 dock 居中「导入」 | 直接打开系统多选文件选择器（仅文件） |
| 空库主按钮「导入第一批表情」 | 直接打开系统多选文件选择器；桌面空库同区保留次入口「从目录导入」直接打开系统目录选择器 |
| 首启引导第 3 步 | 说明导入方式；桌面提供「选择文件导入 / 从目录导入」两个显式入口，移动仅文件入口 |
| 导入进行中的外壳进度条 | 重新打开进度对话框 |

应用内不再保留来源选择弹层；通过任一系统选择器选定来源后直接进入扫描与后续向导（确认页保留）。

### 3.2 四步流程

```mermaid
flowchart TD
    A[入口] --> B[步骤 1 选择来源]
    B -->|目录 Windows| C[步骤 2 扫描与确认]
    B -->|文件 Windows/Android| C
    C --> D{扫描到可导入文件?}
    D -- 否 --> E[空结果：重新选择]
    D -- 是 --> F[步骤 3 导入进度]
    F -->|最小化| G[外壳进度条]
    G -->|点击| F
    F --> H[步骤 4 结果]
    H -->|重试瞬时失败| F
    H -->|查看库| I[关闭并定位到库]
    H -->|完成| J[关闭]
```

- **步骤 1**（2026-12-17 修订）：系统选择器。桌面点击侧栏 / 图标轨 / dock 导入直接打开系统多选文件选择器；目录导入入口仅保留在桌面空库空态与首启引导；Android 仅文件选择器。选定来源后进入扫描与确认，不再经过来源选择弹层。
- **步骤 2**：扫描与确认。目录模式展示路径、文件数、总体积、递归开关、扫描警告；文件模式展示文件数、总体积、文件列表摘要。扫描期间显示不确定进度，可取消；切换递归开关会重新扫描。
- **步骤 3**：导入进度。展示总进度、成功 / 跳过 / 失败计数、当前文件、取消按钮、最小化按钮。关闭对话框等同最小化，不取消任务。
- **步骤 4**：结果。展示成功 / 跳过 / 失败数量、耗时、失败明细（文件名 + 原因）、可重试项按钮、「查看库」。

### 3.3 交互约束

- 取消是显式动作，必须二次确认；关闭 / 返回只最小化。
- 导入期间可以浏览、筛选、打标签；库页不因导入弹层存在而阻塞。
- 结果页的「查看库」关闭向导并把库页排序切到「最新导入」；不强制跳转。
- 扫描到 0 个可导入文件时，不计为失败，明确提示「未找到支持的图片」并提供重新选择。
- 同一来源重复导入：全部内容命中哈希时，结果为「成功 0 / 跳过 N」，文案说明「这些表情已经在库里」。

## 4. 状态与任务模型

### 4.1 任务状态机

```mermaid
stateDiagram-v2
    [*] --> Idle
    Idle --> Scanning: 选择来源后开始扫描
    Scanning --> Ready: 扫描完成且总数大于 0
    Scanning --> Empty: 扫描完成且总数 = 0
    Scanning --> Canceled: 取消扫描
    Ready --> Importing: 开始导入
    Importing --> Importing: 单文件成功 / 跳过 / 失败
    Importing --> Completed: 全部处理完毕
    Importing --> Canceled: 用户取消
    Importing --> Aborted: 致命错误
    Completed --> Importing: 重试可重试失败项
    Canceled --> Importing: 重试可重试失败项
    Aborted --> Importing: 重试可重试失败项
    Completed --> Idle: 关闭
    Empty --> Idle: 关闭
    Canceled --> Idle: 关闭
    Aborted --> Idle: 关闭
```

- `Ready` 是确认页状态；用户关闭确认页回到 `Idle`。
- `Aborted` 用于存储不可写、磁盘写满且无法继续、数据库不可用等无法逐文件恢复的错误；已完成项保留。
- 任务只存在于内存，不跨应用重启恢复（D-I06）。

### 4.2 单文件状态

```mermaid
flowchart LR
    P[待处理] --> C[复制到 tmp + 同步哈希]
    C --> S[格式嗅探]
    S -->|不支持| F1[失败: unsupportedFormat]
    S --> D[哈希查重]
    D -->|已存在| K[跳过: duplicate]
    D -->|新内容| V[解码探测: 尺寸/动图/可解码]
    V -->|失败| F2[失败: corruptedFile]
    V -->|超限| F3[失败: tooLarge]
    V --> M[移动到 memes 分片目录]
    M --> I[写入 memes 记录]
    I -->|唯一键冲突| K
    I -->|其他错误| F4[失败: dbError]
    I --> T[缩略图入队]
    T --> O[成功]
```

失败时删除当前文件的 `tmp` 副本；已移动到 `memes/` 但入库失败的文件立即尽力删除，残留由启动自检兜底。

### 4.3 进度语义

- 扫描阶段：不确定进度，显示已扫描文件数；不显示百分比。
- 导入阶段：`processed / total`，`total` 为扫描确认后的可导入文件数，导入过程中不变。
- 成功 / 跳过 / 失败均为累计值，`processed = succeeded + skipped + failed`。
- 进度事件在任务层节流到 **≤ 10 次/秒**；UI 不因单文件事件逐条重建。
- 重试阶段使用独立的子进度（`retryTotal`），最终结果按「来源项」合并，不把重试次数计入总数。

### 4.4 并发与取消

- 文件复制 + 哈希 + 探测 + 入库：**2 个 worker**（常量可调）。Windows 机械盘或网络盘可降为 1。
- 缩略图：独立队列，**单并发**，与导入并行但不占用导入 worker；导入结果不等待缩略图。
- 取消：`CancelToken` 在扫描每 512 个条目、复制每 1 MB、单文件边界检查；取消后停止取新任务，等待在途文件清理完成再发结果。
- 取消响应目标：扫描 ≤ 1 s，导入 ≤ 2 s（在途文件完成当前块后退出）。
- 全局只允许一个任务；任务进行中再次触发导入时，不新建任务，直接打开当前进度（D-I07）。

## 5. 模块设计

### 5.1 分层与职责

```text
lib/
├── core/
│   ├── hashing/
│   │   ├── sha256_stream.dart          # 流式 SHA-256 与字节计数
│   │   └── image_format_sniffer.dart   # 魔数、APNG / 动态 WebP 判定
│   ├── image/
│   │   ├── image_probe.dart            # 尺寸、帧数、可解码性（isolate）
│   │   └── thumbnail_generator.dart    # 最长边 320、首帧、WebP
│   ├── storage/
│   │   ├── meme_storage.dart           # tmp / memes / thumbs 路径与原子移动
│   │   └── storage_self_check.dart     # tmp 清理、孤儿文件与缺失文件自检
│   └── events/
│       └── library_revision.dart       # 库页刷新信号（int 版本号）
├── platform/
│   └── file_picker_service.dart        # 文件/目录选择抽象 + file_picker 适配
└── features/import/
    ├── domain/
    │   ├── import_source.dart          # 来源与选项
    │   ├── import_event.dart           # 扫描/进度/完成事件
    │   ├── import_result.dart          # 结果、失败项、错误码
    │   └── import_error.dart
    ├── application/
    │   ├── import_scanner.dart         # 目录遍历、过滤、取消
    │   ├── import_pipeline.dart        # 单文件流水线
    │   ├── import_job.dart             # worker、取消、结果聚合
    │   ├── import_controller.dart      # Riverpod 单任务状态机
    │   └── thumbnail_queue.dart        # 缩略图队列与启动补跑
    └── presentation/
        ├── import_options_sheet.dart   # 来源选择弹层（2026-12-17 下线，见 interaction-refine.md）
        ├── import_wizard.dart          # 向导容器（确认 / 进度 / 结果；桌面 dialog / 移动全屏）
        ├── import_confirm_view.dart
        ├── import_progress_view.dart
        └── import_result_view.dart
```

依赖方向：`presentation → application → domain / core / platform`；`core` 不依赖 `features`。`platform/file_picker_service.dart` 只暴露抽象与适配器，便于 widget 测试注入假实现。

### 5.2 关键对象

| 对象 | 职责 | 不负责 |
| ---- | ---- | ---- |
| `FilePickerService` | 选择目录 / 多文件，返回本地可读路径 | 扫描、导入 |
| `ImportScanner` | 目录递归、扩展名粗筛、排除规则、生成候选列表 | 读文件内容、写库 |
| `ImportPipeline` | 单文件复制、哈希、嗅探、探测、移动、入库、缩略图入队 | 任务编排、UI |
| `ImportJob` | worker 池、取消、事件节流、结果聚合、重试 | 具体文件处理 |
| `ImportController` | 全局单任务状态、来源选择、重试、最小化 | 文件 I/O |
| `ThumbnailQueue` | 缩略图生成、更新 `thumb_name`、启动补跑 | 导入主流程 |
| `LibraryRevision` | 通知库页数据变化 | 具体查询 |

### 5.3 与数据层的关系

本期沿用现有表结构，不新增字段。`MemeDao` 需要提供（语义层，不规定 SQL）：

- 按 `content_hash` 查询是否存在；
- 插入 `memes` 记录，并把唯一键冲突映射为「重复」；
- 查询 `thumb_name IS NULL` 的记录用于补跑；
- 更新 `thumb_name`。

数据库写入不包住文件移动；一致性靠「先移动、后入库 + 启动自检」兜底（data-model §6）。

## 6. 接口契约

### 6.1 来源与选项

| 类型 | 语义 |
| ---- | ---- |
| `ImportSource.directory(path)` | Windows 目录来源；路径必须是本地可读目录 |
| `ImportSource.files(paths)` | 文件来源；Android 为 picker 提供的缓存路径 |
| `ImportOptions.includeSubdirectories` | 仅目录来源有效，默认 `true`，对应 D-016 |
| `ImportOptions.skipDuplicates` | 固定 `true`，不暴露开关（D-012） |
| `ImportScanResult.candidates` | 确认后的候选文件（源路径、显示名、字节数）；导入只处理这些 |
| `ImportScanResult.warnings` | 子目录无权限等非阻断问题；不进入失败计数 |

### 6.2 任务接口

| 方法 / 属性 | 语义 |
| ---- | ---- |
| `Future<ImportScanResult> scan(ImportSource, ImportOptions, CancelToken, {void Function(ScanProgress)? onProgress})` | 扫描并返回候选列表、总体积、警告；不读图片内容；`onProgress` 供 UI 显示不确定进度 |
| `Future<ImportResult> run(ImportScanResult, {required CancelToken cancel, void Function(ImportProgress)? onProgress})` | 使用确认页的扫描结果启动导入，不重新扫描；进度经回调节流（≤ 10 次/秒），最终结果由 Future 返回（D-I15） |
| `Future<void> cancel()` | 幂等；已完成后调用无副作用 |
| `Future<ImportResult> retryFailed({required CancelToken cancel, onProgress})` | 只重试 `isRetryable` 的失败项；无失败项时不做任何事；计数就地更新 |
| `ImportResult result` | 当前累计结果，重试后就地更新来源项状态 |

`ImportController` 暴露 `pickDirectory()` / `pickFiles()` / `start(ImportScanResult)` / `cancel()` / `retryFailed()` / `minimize()` / `restore()`；`state`（`phase`、`scanResult`、`progress`、`result`）是 UI 的唯一数据源。

### 6.3 事件

| 事件 | 字段 | 说明 |
| ---- | ---- | ---- |
| `ScanProgress` | `scannedCount`, `currentName?` | 不确定进度，节流 ≥ 100 ms |
| `ScanCompleted` | `total`, `totalBytes`, `warnings` | 扫描结束（由 `scan` 的返回值表达） |
| `ImportProgress` | `processed`, `total`, `succeeded`, `skipped`, `failed`, `currentName?` | 导入中，≤ 10 次/秒（D-I15 后经 `onProgress` 回调） |
| `ImportResult` | `status` / 计数 / `failures` | 完成 / 取消 / 中止共用，以 `status` 区分（由 `run` 的返回值表达） |

`ScanProgress` / `ScanCompleted` 由 `ImportController` 在扫描阶段发出；`ImportProgress` / `ImportFinished` 由 `ImportJob` 发出。UI 只订阅控制器聚合后的状态，不直接订阅扫描器。

### 6.4 错误码

| 错误码 | 用户文案（中文） | 可重试 | 说明 |
| ---- | ---- | ---- | ---- |
| `unsupportedFormat` | 不支持的格式 | 否 | 魔数不属于 PNG/JPEG/WebP/GIF |
| `corruptedFile` | 文件损坏或无法解码 | 否 | 尺寸 / 首帧读取失败 |
| `tooLarge` | 图片过大，已跳过 | 否 | 超过文件或像素上限 |
| `permissionDenied` | 没有读取权限 | 是 | 权限变化后可重试 |
| `notFound` | 源文件不存在或已被移动 | 是 | 用户恢复文件后可重试 |
| `sourceChanged` | 文件在导入过程中发生变化 | 是 | 复制前后大小 / 修改时间不一致 |
| `diskFull` | 磁盘空间不足 | 是 | 清理空间后可重试 |
| `dbError` | 写入数据库失败 | 是 | 记录原始异常到日志 |
| `unknown` | 未知错误 | 是 | 兜底，附日志编号 |

- 用户文案走 ARB；错误码稳定，供测试与日志使用。
- 失败项只展示文件名与错误文案；原始异常、堆栈写日志，不进入 UI。

### 6.5 缩略图与库页刷新

| 接口 | 语义 |
| ---- | ---- |
| `ThumbnailQueue.enqueue(meme)` | 幂等入队；同一 `meme` 不重复排队 |
| `ThumbnailQueue.drain()` | 处理队列直到清空（单并发，可等待） |
| `ThumbnailQueue.backfillMissing()` | 首帧后异步补跑 `thumb_name IS NULL`，不阻塞启动；以 `id ASC` 游标分批读取（默认每批 50）并逐批入队 / drain，生成失败也推进游标，确保超过一批的记录全部补跑、不遗漏 |
| drift 流（`watchCount` / `watchPage`） | 库页计数与首屏网格直接 watch，入库后自动刷新（D-I16 修订 D-I14） |

## 7. 关键流程

### 7.1 扫描规则

- **扩展名粗筛**（大小写不敏感）：`.png`、`.jpg`、`.jpeg`、`.webp`、`.gif`、`.apng`。白名单外的文件不计入总数，也不计为失败，避免「导入一个文件夹报 5000 个失败」。
- **内容为准**：白名单内的文件仍以魔数嗅探结果为准；伪装成图片的文件计入 `unsupportedFormat`。
- **递归**：默认开启；关闭时只扫描所选目录第一层。
- **排除**：点文件、点目录、目录符号链接、`$RECYCLE.BIN`、`System Volume Information`、应用数据根目录下的 `memes/`、`thumbs/`、`tmp/`（防止把库内文件再次导入）。
- **权限**：子目录不可读时记录 `ScanWarning` 并继续；来源根目录不可读时任务直接失败。
- **取消**：每 512 个条目检查一次。
- **规模**：候选列表保存在内存；1 万条为常规量级，10 万条时给出「数量较大」提示但不阻断。
- **不读内容**：扫描只做 `stat` 与路径遍历，不打开图片，保证确认页快速出现。

### 7.2 单文件流水线

```mermaid
sequenceDiagram
    participant J as ImportJob
    participant P as ImportPipeline
    participant FS as 文件系统
    participant DB as SQLite
    participant T as ThumbnailQueue

    J->>P: process(candidate)
    P->>FS: 打开源文件，流式复制到 tmp
    Note over P: 同遍计算 SHA-256、字节数、首 64 字节
    P->>P: 魔数嗅探 format / isAnimated
    alt 不支持
        P->>FS: 删除 tmp
        P-->>J: failed(unsupportedFormat)
    else 支持
        P->>DB: findByHash
        alt 已存在
            P->>FS: 删除 tmp
            P-->>J: skipped(duplicate)
        else 新内容
            P->>P: 解码探测尺寸 / 首帧（isolate）
            P->>FS: 移动 tmp → memes/<2>/<2>/<code>.<ext>
            P->>DB: insertMeme
            P->>T: enqueue(memeId)
            P-->>J: succeeded
        end
    end
```

- **单遍复制 + 哈希**：读源文件时同时写 tmp、更新 SHA-256、保留首 64 字节；避免为了哈希再读一遍源文件。
- **探测在入库前**：解码失败或超限的文件不进入 `memes/`。
- **扩展名来自嗅探**：目标文件扩展名用 `format` 映射（`jpg` / `png` / `webp` / `gif`），不使用源扩展名。
- **编码**：26 位 Crockford Base32 随机编码，含时间前缀；分片取前 2 + 次 2 位。
- **原子性**：同盘 `rename` 移动；跨盘时先复制到目标临时名再重命名，失败清理。
- **并发写入**：`content_hash` 唯一键是最终裁判；插入冲突按「跳过重复」处理，并删除刚落盘的文件。

### 7.3 缩略图

- 规格沿用 `data-model.md` §5：最长边 320 px、等比缩放、不裁剪、取首帧、WebP 质量 80；编码失败回退 JPEG 质量 85。
- **`image` 4.13.1 的 WebP 编码默认 `lossless: true`，会静默忽略 quality；必须显式 `lossless: false`（D-I17）**。
- 在 isolate 中解码；单并发；一张完成立即更新 `thumb_name` 并发事件。
- 动图只解码首帧；JPEG 应用 EXIF Orientation 后再缩放。
- 失败重试 1 次；仍失败保留 `thumb_name = NULL`，网格回退加载原图（ui-design §10）。
- 启动后首帧完成时补跑 `thumb_name IS NULL`；补跑与用户新导入共用队列。
- 导入结果不等待缩略图；结果页不展示缩略图进度。

### 7.4 取消、失败与重试

- 取消只停止「未开始」和「在途」项；已完成项保留（D-I08）。
- 取消后在途文件的 tmp 副本删除；已入库项不回滚。
- 结果页按来源项展示最终状态；重试只允许 `isRetryable` 的错误。
- 重试时重新走完整流水线：重新读取源文件、重新哈希、重新查重；源文件已被删除则记录 `notFound`。
- 致命错误（存储根不可写、数据库不可用）立即停止取新任务，等待在途项，结果标记 `aborted`，已完成项保留。

### 7.5 库页刷新

- `LibraryRevision` 是唯一刷新信号，放在 `core/events/`，避免导入 feature 直接依赖库 feature。
- 导入期间每 2 秒或每 50 张成功入库触发一次（取先到者）；任务结束后再触发一次。
- 缩略图队列完成一张触发一次，节流 1 秒；队列清空再触发一次。
- 库页处理：位于顶部时直接刷新第一页；不在顶部时显示「新导入内容已就绪」提示，点击回到顶部并刷新，避免打断浏览位置。

## 8. 异常与边界场景

| 场景 | 期望行为 |
| ---- | ---- |
| 文件夹内没有支持的图片 | 确认页提示「未找到支持的图片」，不启动导入 |
| 全部重复 | 成功 0 / 跳过 N；提示「已经在库里」，提供「查看库」 |
| 同一批内重复 | 第一份入库，后续跳过；计数正确 |
| 伪装扩展名 | 以魔数为准，失败 `unsupportedFormat` |
| 文件损坏 / 截断 | 失败 `corruptedFile`，不影响其他文件 |
| 权限不足（子目录） | 记录扫描警告，继续；结果页可展开警告 |
| 源文件在导入中被删除 / 改名 | 失败 `notFound`；可重试 |
| 源文件在复制中变化 | 失败 `sourceChanged`；可重试 |
| 磁盘空间不足（开始前） | 可探测时按总体积 × 1.2 预检，不足则阻断并提示；不可探测时运行中处理 |
| 磁盘空间不足（进行中） | 当前文件失败 `diskFull`；连续失败或写入不可恢复时中止任务，保留已完成项 |
| 数据库唯一键冲突 | 视为重复跳过，删除刚落盘文件 |
| 应用被杀死 / 断电 | 启动清空 `tmp/`；`memes/` 孤儿文件与 DB 孤儿记录由自检处理 |
| 目录符号链接成环 | 不跟随目录符号链接，避免死循环 |
| 超长路径 / 网络盘断开 | 失败 `unreadable` / `notFound`，不中断其他文件 |
| 超大图片 | 超过 100 MB 或 32 MP，失败 `tooLarge`；阈值可配置 |
| Android 选择大量文件 | 按复制语义尽快转存；不长期持有 picker 缓存路径 |
| 导入过程中再次点导入 | 不新建任务，打开当前进度 |

## 9. 非功能设计

| 维度 | 目标 / 约束 |
| ---- | ---- |
| 扫描性能 | 1 万文件 ≤ 3 s（SSD，仅元数据） |
| 单文件耗时 | 1 MB 以内：复制 + 哈希 + 探测 + 入库 ≤ 300 ms（不含缩略图） |
| 批量预算 | 1,000 张 × 300 KB：≤ 5 min（2 worker，SSD，不含缩略图）；需实测校准 |
| 缩略图预算 | 1,000 张 ≤ 5 min 后台完成；不阻塞导入与浏览 |
| UI 响应 | 主线程无 > 16 ms 的同步 I/O；取消 ≤ 2 s；进度刷新 ≤ 10 Hz |
| 内存 | 复制缓冲 64 KB × worker；单张解码在 isolate；缩略图单并发；峰值增量目标 ≤ 300 MB |
| 数据库 | WAL；逐条插入，不用长事务；忙等待超时后按 `dbError` 处理 |
| 日志 | 任务 ID、开始 / 结束、计数、耗时、致命错误；失败项记录错误码与路径；不逐条记录成功 |
| 国际化 | 所有用户文案走 ARB（简中 / 英文）；错误码与文案解耦 |
| 隐私 | 全程本地，不访问网络；日志只落本地 |
| 可访问性 | 进度与结果提供语义标签；结果计数可被读屏逐项读出 |
| 兼容性 | Windows 10+；Android 沿用工程现有 minSdk；不升级 `file_picker` / `image` 大版本 |

## 10. 验收标准

| 编号 | Given / When / Then |
| ---- | ---- |
| AC-IM-01 | Given Windows 用户选择一个含子目录的文件夹，When 保持「包含子目录」开启并开始导入，Then 子目录内支持的图片全部入库，计数等于扫描确认数。 |
| AC-IM-02 | Given 关闭「包含子目录」，When 导入同一文件夹，Then 只导入第一层图片。 |
| AC-IM-03 | Given 重复导入同一批文件，When 导入完成，Then 成功 0、跳过 N，库内记录数不变。 |
| AC-IM-04 | Given 一批文件含 PNG / JPG / WebP / GIF / APNG，When 导入完成，Then 格式与动图标记由内容判定，扩展名不影响结果。 |
| AC-IM-05 | Given 一个扩展名为 `.png` 的文本文件，When 导入，Then 计入失败 `unsupportedFormat`，不入库。 |
| AC-IM-06 | Given 导入 1,000 张图片，When 导入进行中，Then 界面可继续浏览，进度可见，取消后已完成项保留。 |
| AC-IM-07 | Given 导入进行中用户关闭对话框，When 再次点击外壳进度条，Then 回到当前进度，任务未中断。 |
| AC-IM-08 | Given 导入完成，When 打开库页，Then 新导入的表情可见（缩略图未完成时回退原图），排序可按最新导入。本期由只读最小网格承接（T-IM-11）。 |
| AC-IM-09 | Given 部分文件因权限失败，When 用户修复权限并点击「重试失败项」，Then 仅重试可重试项，成功计数更新。 |
| AC-IM-10 | Given Android 用户打开导入，When 查看来源选项，Then 只看到「选择文件」，看不到目录选项。 |
| AC-IM-11 | Given 应用在导入中被杀死，When 下次启动，Then `tmp/` 为空，已入库文件可浏览，孤儿文件被清理或标记。 |
| AC-IM-12 | Given 磁盘空间不足，When 开始导入，Then 可探测时提前阻断；不可探测时失败项标记 `diskFull`，不产生半截图。 |

### 10.1 测试拆分

- **单元**：魔数嗅探（含 APNG / 动态 WebP）、流式哈希、编码生成与分片、扫描过滤 / 递归 / 排除 / 取消、错误码映射、结果聚合与重试。
- **集成**（临时目录 + 真实 drift）：单文件全流程、重复跳过、批内重复、取消、权限失败、DB 冲突、缩略图回退。
- **Widget**：四步向导、扫描空结果、进度、取消确认、最小化 / 恢复、结果页、重试、Android 隐藏目录选项。
- **性能**：1,000 张小图批量导入与扫描基准（可选、手动触发），记录耗时与内存。
- Widget 测试使用假 `FilePickerService` 与假 job，避免真实文件 I/O 与 `FakeAsync` 挂起（沿用仓库测试约定）。

## 11. 实施拆分

| 任务 | 内容 | 依赖 | 验收 |
| ---- | ---- | ---- | ---- |
| T-IM-01 | `core/hashing`：流式 SHA-256、魔数嗅探、APNG / 动图判定 | 无 | 单测覆盖全部支持格式与伪扩展名 |
| T-IM-02 | `core/image`：解码探测、缩略图生成（isolate、首帧、WebP → JPEG 回退） | T-IM-01 | 单测含损坏图、超大图、动图首帧 |
| T-IM-03 | `core/storage`：tmp / memes / thumbs 路径、分片、原子移动；`platform/file_picker_service` | 无 | 临时目录单测；桌面路径正确 |
| T-IM-04 | `ImportScanner`：递归、排除、权限警告、取消 | T-IM-03 | 单测覆盖开关 / 隐藏目录 / 符号链接 / 数据根排除 |
| T-IM-05 | `ImportPipeline` + DAO 语义接口：单文件全流程 | T-IM-01..04 | 集成测试：成功 / 重复 / 损坏 / 冲突 / 取消 |
| T-IM-06 | `ImportJob` + `ImportController`：worker、节流、取消、重试、单任务 | T-IM-05 | 单测 + 控制器测试 |
| T-IM-07 | 四步向导 UI、l10n、最小化 / 恢复、结果页 | T-IM-06 | Widget 测试覆盖 AC-IM-06/07/09/10 |
| T-IM-08 | `ThumbnailQueue`、启动补跑、drift 流式刷新、库页刷新 | T-IM-02/05 | 集成测试 + 库页 Widget 测试 |
| T-IM-09 | 启动自检、`tmp/` 清理、孤儿兜底、日志 | T-IM-03/05 | 模拟中断后启动的集成测试 |
| T-IM-10 | 性能基准与发布前冒烟 | 全部 | 记录 1k 扫描 / 导入耗时与内存 |
| T-IM-11 | 只读最小网格（Q48）：首屏 120 条、缩略图回退原图、不接筛选（M3 接线） | T-IM-08/09 | AC-IM-08 由网格承接 |

建议顺序：T-IM-01 → 03 → 02 → 04 → 05 → 06 → 07 → 08 → 09 → 10。UI 可在 06 后并行。

## 12. 决策记录（ADR 风格）

| 编号 | 决策 | 背景 | 备选方案（否决原因） | 结论 / 影响 |
| ---- | ---- | ---- | ---- | ---- |
| D-I01 | 四步向导；桌面对话框、移动全屏；关闭 = 最小化 | 导入是动作而非页面（visual-refresh D3），同时要支持后台任务 | 独立导航页（打断浏览）；单页内联进度（信息密度不足） | 保留来源弹层，新增向导容器；关闭不取消任务 |
| D-I02 | 文件导入支持多选，单文件为 N=1 | `file_picker` 原生支持多选，用户常成批导入 | 仅单文件（不符合实际使用） | 多选与单文件共用同一流水线 |
| D-I03 | 扫描按扩展名白名单粗筛，内容嗅探为准 | 避免对目录内所有文件做魔数读取；又不信任扩展名 | 全量嗅探（慢、噪音大）；仅看扩展名（不安全） | 白名单外不计入总数；白名单内失败计入失败 |
| D-I04 | 单遍复制 + 哈希到 tmp，再做解码探测 | 大文件读两遍成本高；tmp 先落地便于失败清理 | 先复制再单独哈希（多一次读）；先哈希源文件再复制（源文件可能变化） | 同时得到 tmp、哈希、首 64 字节 |
| D-I05 | 缩略图队列与导入并行、单并发，导入结果不等待 | 缩略图影响浏览体验，但不应拖慢入库 | 导入完成后统一生成（首屏长期无缩略图）；多并发（内存峰值高） | 已同步至 data-model §5：导入期间异步、结束不等待 |
| D-I06 | 任务不跨应用重启恢复 | 续跑需要持久化任务状态与断点，成本高 | 持久化任务表（需要数据建模与恢复协议） | 退出即取消；启动清 tmp + 自检 |
| D-I07 | 全局单任务，重复触发聚焦进度 | 多任务会争抢磁盘与数据库，结果页也难管理 | 多任务并行（复杂度高、无明确收益） | `ImportController` 常驻，不 autoDispose |
| D-I08 | 取消保留已完成项 | 导入是增量操作，回滚已完成项反而破坏预期 | 全部回滚（需要删除已入库文件与记录） | 取消后结果标记 `canceled`，可重试 |
| D-I09 | 仅瞬时错误可重试 | 格式不支持 / 损坏 / 超限重试也不会成功 | 全部可重试（制造无意义等待） | 错误码携带 `isRetryable` |
| D-I10 | Android 本期仅文件导入 | SAF 目录树需原生遍历，`dart:io` 不可直接读取 | 双端目录导入（工作量与风险增加，D-035 已否决） | Android 隐藏目录选项；后续里程碑补 SAF |
| D-I11 | 排除应用数据目录、点文件、目录符号链接 | 避免自我导入、隐藏噪音、符号链接死循环 | 全部扫描（可能把库文件再导入一遍） | 扫描器统一维护排除表 |
| D-I12 | 单文件 100 MB、解码 32 MP 上限 | 纯 Dart 解码大图会显著抬升内存，需保护 | 不设上限（OOM 风险）；过小上限（误杀长图 / 大 GIF） | 常量可配置；超限计入 `tooLarge` |
| D-I13 | 缩略图优先 WebP，编码失败回退 JPEG | `image` 4.13 支持 WebP 写；仍需为异常留退路 | 仅 WebP（编码失败即缺失）；仅 JPEG（体积更大） | `thumb_name` 记录实际扩展名，UI 不推断 |
| D-I14 | 用 `LibraryRevision` 解耦导入与库页 | 避免 feature 之间直接依赖 | 库页 watch 全表（分页与增量复杂）；导入直接调用库 provider（耦合） | **已修订：改用 drift 流式查询（D-I16），不需要版本信号** |
| D-I15 | `ImportJob` 契约改为 `Future<ImportResult> + onProgress` | 与 `scan` 对称，少一层订阅生命周期管理 | `Stream<ImportEvent>`（订阅与取消逻辑复杂） | 进度节流 ≤ 10 次/秒；最终结果由返回值表达 |
| D-I16 | 库页刷新用 drift 流（`watchCount` / `watchPage`） | 入库后流自动刷新，无需手动 bump 信号 | `LibraryRevision` 版本号（多余，修订 D-I14） | 删除 `core/events` 规划 |
| D-I17 | WebP 编码必须显式 `lossless: false` | `image` 4.13.1 默认 lossless，会静默忽略 quality | 默认参数（缩略图体积失控） | 缩略图统一显式参数 + 回退 JPEG |
| D-I18 | 只读最小网格：首屏 120 条、不接筛选 | 导入结果需在库页可见，但 M3 才有完整网格 | 继续占位（导入不可见）；完整网格（超出本期） | 筛选激活时显示「筛选将在 M3 上线」提示 |
| D-I19 | 魔数嗅探读前 4 KB；`isAnimated` 以解码探测为准 | 部分格式（APNG `acTL` / 动态 WebP `ANIM`）分块可能超出一段小缓冲 | 只读 64 B（可能漏判）；全文件读（慢） | 探测结果落库，嗅探结果仅作提示 |

## 13. 待确认问题（低影响，已按默认假设执行）

| 编号 | 问题 | 默认假设 | 影响面 | 状态 |
| ---- | ---- | ---- | ---- | ---- |
| Q-I01 | 100 MB / 32 MP 阈值是否合适 | 按此执行，集中在常量中，便于调整 | 极端大图会被跳过 | 已按默认执行 |
| Q-I02 | 磁盘剩余空间如何探测 | 可探测则预检（×1.2），否则运行中处理 `diskFull` | 预检体验 | 已按默认执行 |
| Q-I03 | 扫描警告是否阻断导入 | 不阻断，结果页展示警告 | 少量无权限子目录 | 已按默认执行 |
| Q-I04 | Android 后台被杀是否接受 | 接受；M2 不做前台服务 | 长任务稳定性 | 已按默认执行 |
| Q-I05 | 结果页是否自动跳库 | 不跳转，提供「查看库」 | 交互习惯 | 已按默认执行 |
| Q-I06 | 重试后计数如何展示 | 按来源项合并，不累计尝试次数 | 结果可读性 | 已按默认执行 |
| Q-I07 | 扫描是否需要文件数上限 | 不设硬上限；超过 10 万条提示数量较大 | 极端目录 | 已按默认执行 |
| Q-I08 | 是否导入隐藏文件 | 跳过点文件 / 点目录；不读取 Windows 隐藏属性 | 少数用户预期 | 已按默认执行 |
| Q-I09 | 库页无网格、导入结果不可见，是否本期补最小网格 | **已确认（2026-12-13）：纳入只读最小网格**（T-IM-11 / D-I18） | 验收可见性 | 用户选择 A |

## 14. 风险与缓解

| 风险 | 影响 | 缓解 |
| ---- | ---- | ---- |
| Android picker 返回缓存副本，大批量占用缓存 | 导入后缓存膨胀 | 尽快复制转存；任务结束调用 picker 清理临时文件（按锁定版本 API 确认） |
| Windows 长路径 / 网络盘断开 | 读取失败、任务卡住 | 单文件超时与 `unreadable` / `notFound`；不因单项中断整体 |
| 纯 Dart 解码大图 OOM | 应用崩溃 | 32 MP / 100 MB 上限；isolate 解码；缩略图单并发 |
| WebP 编码异常 | 缩略图缺失 | 回退 JPEG；仍失败保留 NULL，UI 回退原图 |
| 数据库唯一键竞争 | 重复记录 / 孤儿文件 | 捕获冲突按重复处理并删除刚落盘文件；启动自检兜底 |
| 应用在导入中被杀 | tmp 残留、DB 与文件不一致 | 启动清 tmp；孤儿 / 缺失文件自检 |
| 缩略图长期缺失 | 网格加载原图，滚动变慢 | 启动补跑；失败标记 NULL 并回退原图；后续版本可加失败计数 |
| 扫描超大目录 | 确认页等待久、内存上升 | 仅 stat；取消每 512 条检查；10 万条提示 |
| `file_picker` 版本 API 差异 | 目录 / 多选行为不一致 | 锁定 11.x；抽象 `FilePickerService`；接入前做双端冒烟 |

## 15. 变更记录

| 日期 | 变更 | 原因 | 影响 |
| ---- | ---- | ---- | ---- |
| 2026-12-13 | 初稿：M2 导入流水线设计 | 导入功能未实现，用户要求开始设计；Q46 确认完整 M2 | 新增 REQ-IM-01..12、D-I01..14；同步 requirements / architecture / ui-design / data-model / README / 进展 |
| 2026-12-13 | 实施回写：契约与决策落地 | 按计划实施 T-IM-01..11；实施中发现与设计不一致处 | 契约改 `Future + onProgress`（D-I15）；WebP `lossless: false`（D-I17）；drift 流替代 `LibraryRevision`（D-I16，修订 D-I14）；新增 D-I15..19、T-IM-11、Q-I09 |
