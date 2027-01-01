# LittleMeme 数据模型设计

> 状态：初稿 · 含字体/语言迭代（T-F01–T-F08 已实现）
> 最后更新：2026-12-26
>
> **2027-01-01 修订（见 [issue-49.md](./issue-49.md) §12.2，已实施）**：`memes` 表新增**四个全部可空**的列与一个组合索引，`schemaVersion` 由 2 升至 3——`record_source`（NULL = 用户导入 / 可见；`search_cache` = 仅在线市场搜索缓存，不进本地图库可见集）、`source_market`（缓存来源市场标识）、`source_url`（缓存图片原图地址，与 `source_market` 共同构成缓存键）、`cache_last_used_at`（缓存最近使用时间，UTC epoch millis，淘汰排序用）；索引 `idx_memes_cache_key ON memes (source_market, source_url)`。全部可空是关键：存量行 NULL 天然等于「用户导入、可见」，**不做任何数据回填**。可见集判定单点在 `MemeDao`（`m.record_source IS NULL`），只接入面向用户的查询；`all()` / `pendingThumbs()` / `withThumbName()` / `findByHash()` / `findByIds()` 一律保持全量（否则启动自检会把缓存文件当孤儿删除、缩略图不补跑、导入去重失效）。迁移逐列先查后加（`PRAGMA table_info`）以保证幂等。

## 1. 设计原则

- **文件与元数据分离**：图片本体存文件系统，SQLite 只存元数据与相对路径。
- **内容唯一**：以 `SHA-256` 作为内容身份，导入去重与后续同步都依赖它。
- **相对路径**：数据库内不出现绝对路径，便于数据目录迁移与未来 WebDAV 同步。
- **可演进**：所有表结构变更通过 `PRAGMA user_version` 做版本化迁移。

## 2. 存储布局

数据根目录（下称 `<root>`）：

> **2026-12-26 注记（`v0.1.2-beta.0.md` D-UX36）**：数据根目录 `<root>` 不可修改（`littlememe.db` / `thumbs/` / `tmp/` / `logs/` 位置不变）；`memes/` 为**默认表情包文件目录**，桌面端可在设置页将其改为自定义目录（自定义目录直接作为表情包文件根目录，分片布局不变，偏好 `settings.meme_dir`；Android 不提供入口）。数据库内仍只存相对路径（相对表情包文件根目录），不存绝对路径。

| 平台 | 实际位置 |
| ---- | ---- |
| Windows | `%APPDATA%\LittleMeme\`（`getApplicationSupportDirectory()`） |
| Android | 应用私有目录（`getApplicationSupportDirectory()`），卸载即清除 |

```text
<root>/
├── littlememe.db          # SQLite 主库
├── littlememe.db-wal      # WAL 日志（运行时）
├── memes/                 # 原图（随机编码命名）
│   └── a1/b2/<code>.gif   # 按编码前 4 位分片，避免单目录文件过多
├── thumbs/                # 缩略图（与原图同名，扩展名 .webp）
│   └── a1/b2/<code>.webp
├── tmp/                   # 导入中转目录，启动时清空
└── logs/                  # 运行日志（按天滚动，保留 7 天）
```

### 2.1 文件命名

- 采用 26 位 Crockford Base32 随机编码（ULID 风格，含时间前缀便于排查）。
- 原图与缩略图**同名不同扩展名**，通过数据库 `file_name` 关联，不依赖扩展名推断格式。
- 分片规则：取编码前 2 位 + 次 2 位组成两级目录（如 `a1/b2/`）。

## 3. 表结构（v1）

```sql
PRAGMA journal_mode = WAL;
PRAGMA foreign_keys = ON;

-- 表情包
CREATE TABLE memes (
  id           INTEGER PRIMARY KEY AUTOINCREMENT,
  file_name    TEXT    NOT NULL UNIQUE,   -- 相对 memes/ 的路径，如 a1/b2/01HX....gif
  thumb_name   TEXT,                      -- 相对 thumbs/ 的路径，生成失败时为 NULL
  content_hash TEXT    NOT NULL UNIQUE,   -- SHA-256（小写 hex）
  format       TEXT    NOT NULL,          -- png | jpg | webp | gif | apng
  is_animated  INTEGER NOT NULL DEFAULT 0,
  width        INTEGER NOT NULL,
  height       INTEGER NOT NULL,
  byte_size    INTEGER NOT NULL,
  imported_at  INTEGER NOT NULL,          -- epoch millis，UTC
  favorited_at INTEGER                     -- NULL = 未收藏；非 NULL = 收藏时间
);

CREATE INDEX idx_memes_imported_at ON memes(imported_at DESC);
CREATE INDEX idx_memes_favorited_at ON memes(favorited_at DESC)
  WHERE favorited_at IS NOT NULL;

-- 标签
CREATE TABLE tags (
  id         INTEGER PRIMARY KEY AUTOINCREMENT,
  name       TEXT    NOT NULL COLLATE NOCASE UNIQUE,  -- NOCASE 仅对 ASCII 生效，中文按原样
  color      INTEGER,                                 -- ARGB，NULL = 未设置
  created_at INTEGER NOT NULL
);

-- 表情 - 标签 多对多
CREATE TABLE meme_tags (
  meme_id INTEGER NOT NULL REFERENCES memes(id) ON DELETE CASCADE,
  tag_id  INTEGER NOT NULL REFERENCES tags(id)  ON DELETE CASCADE,
  PRIMARY KEY (meme_id, tag_id)
);

CREATE INDEX idx_meme_tags_tag ON meme_tags(tag_id, meme_id);

-- 应用内部键值（schema 版本、统计信息等）
CREATE TABLE app_meta (
  key   TEXT PRIMARY KEY,
  value TEXT NOT NULL
);
```

### 3.1 字段说明

| 表.字段 | 说明 |
| ---- | ---- |
| `memes.file_name` | 仅相对路径，不存绝对路径；迁移数据根目录时不需改库 |
| `memes.content_hash` | 导入去重依据；`UNIQUE` 保证同一内容只有一条记录 |
| `memes.format` | 由文件内容嗅探得出，不信任扩展名；`apng` 单独区分以便选择播放器 |
| `memes.is_animated` | 供网格决定是否需要动图播放逻辑，避免每帧再判断 |
| `memes.favorited_at` | 用时间而非布尔值，天然支持"按收藏时间排序" |
| `tags.color` | 存 ARGB int，UI 层与主题无关；NULL 时使用默认灰色 |
| `meme_tags` | 复合主键天然去重；两侧级联删除保证不留孤儿行 |

## 4. 核心查询

### 4.1 标签筛选（并集展示 + 交集优先）

```sql
-- :ids 为选中的标签 id 列表，:selected_count 为其数量
WITH matched AS (
  SELECT mt.meme_id,
         COUNT(DISTINCT mt.tag_id) AS hit_count
  FROM meme_tags mt
  WHERE mt.tag_id IN (:ids)
  GROUP BY mt.meme_id
)
SELECT m.*, x.hit_count
FROM memes m
JOIN matched x ON x.meme_id = m.id
ORDER BY (x.hit_count = :selected_count) DESC,  -- 命中全部标签的排前
         m.imported_at DESC
LIMIT :limit OFFSET :offset;
```

- 排序权重：交集优先 → 再按当前选择的排序方式（最新 / 最早 / 随机）。
- 随机排序：`ORDER BY RANDOM()` 在 1 万行内可接受；若变慢改为"随机种子 + 取模"。

### 4.2 未打标签

```sql
SELECT m.* FROM memes m
WHERE NOT EXISTS (SELECT 1 FROM meme_tags mt WHERE mt.meme_id = m.id)
ORDER BY m.imported_at DESC;
```

### 4.3 标签搜索（首版唯一可搜索维度）

```sql
SELECT DISTINCT m.*
FROM memes m
JOIN meme_tags mt ON mt.meme_id = m.id
JOIN tags t       ON t.id = mt.tag_id
WHERE t.name LIKE '%' || :keyword || '%'
ORDER BY m.imported_at DESC;
```

### 4.4 批量追加 / 移除标签

```sql
-- 追加（忽略已存在的组合）
INSERT OR IGNORE INTO meme_tags (meme_id, tag_id)
SELECT :meme_id, :tag_id;

-- 移除
DELETE FROM meme_tags WHERE meme_id = :meme_id AND tag_id = :tag_id;
```

批量操作包在单个事务中；1 万张表情 × 少量标签的写入可在毫秒级完成。

### 4.5 标签重命名 / 合并 / 删除

```sql
-- 重命名为已存在的标签：等价于合并
-- 1) target 已存在，先搬运关联（忽略重复）
INSERT OR IGNORE INTO meme_tags (meme_id, tag_id)
SELECT meme_id, :target_id FROM meme_tags WHERE tag_id = :source_id;

-- 2) 删除源标签，meme_tags 由外键级联清理
DELETE FROM tags WHERE id = :source_id;

-- 重命名为不存在的名字：直接改名
UPDATE tags SET name = :new_name WHERE id = :tag_id;

-- 删除标签（表情保留）
DELETE FROM tags WHERE id = :tag_id;  -- meme_tags 级联删除

-- 清理空标签（每次解除关联后执行）
DELETE FROM tags
WHERE NOT EXISTS (SELECT 1 FROM meme_tags mt WHERE mt.tag_id = tags.id);
```

合并操作必须在一个事务内完成，避免中途失败产生"关联已搬、源标签未删"的中间态。

### 4.6 组合筛选、分页与收藏（M3，2026-12-14）

> 详细交互与实现契约见 [library-organize.md](./library-organize.md) §2.15。

- **筛选条件组合**：「全部 / 仅收藏 / 未打标签 / 多选标签」为互斥快捷入口（沿用 `LibraryFilterController`）；搜索词 `query` 以 AND 叠加在其上（Q-M3-06）：
  - 选中标签：按 §4.1 并集展示 + 交集优先，打平后按当前排序；
  - 搜索：`EXISTS (SELECT 1 FROM meme_tags mt JOIN tags t ON t.id = mt.tag_id WHERE mt.meme_id = memes.id AND t.name LIKE '%' || :query || '%')`；
  - 仅收藏：`favorited_at IS NOT NULL`；未打标签：见 §4.2。
- **分页**：每页 120 条，`LIMIT :limit OFFSET :offset`；应用层滚动累加；筛选 / 搜索 / 排序变化重置分页。
- **随机排序**：使用会话内固定种子与确定性伪随机表达式（如 `((id * 1103515245 + :seed) & 2147483647)`）排序，保证分页不重复 / 不遗漏；种子不持久化。
- **随机抽一张**：同筛选条件 `ORDER BY RANDOM() LIMIT 1`，跨完整结果集（不限于已加载页）。
- **收藏写入**：收藏 `UPDATE memes SET favorited_at = COALESCE(favorited_at, :now) WHERE id IN (...)`（保留首次收藏时间）；取消 `SET favorited_at = NULL`；常规排序不按收藏置顶（Q-M3-04）。
- **删除表情**：事务内 `DELETE FROM memes WHERE id IN (...)`（`meme_tags` 级联）→ 清理空标签；事务提交后尽力删除原图与缩略图文件。
- **标签颜色**（2026-12-17 修订，见 [interaction-refine.md](./interaction-refine.md) §2.2 / §10）：`tags.color` 语义改为每个标签必有一个程序按色相随机生成的 ARGB 颜色，不再限制固定 10 色预设、不再存在 `NULL`（无颜色）；不随主题变化。创建时生成并持久化；存量标签升级后一次性全量重随机并记录完成标记。**迁移方案已落地（2026-12-17 实施）**：`schemaVersion` 1 → 2，`onUpgrade` 内逐标签生成避让随机色写回（单事务、失败版本不推进下次打开自动重试补齐，版本号即完成标记，未新增偏好键）；`tags.color` 保持可空列，非空由迁移 + 新建路径保证（`lib/core/db/app_database.dart`）。
- **标签重名判定**：去首尾空白后按 schema v1 `UNIQUE` 精确匹配（不新增 `COLLATE NOCASE` 迁移）；重命名遇到已存在名称走合并（见 §4.5）。

## 5. 缩略图规格

| 项目 | 规则 |
| ---- | ---- |
| 尺寸 | 最长边 320 px，等比缩放，不裁剪 |
| 格式 | WebP（质量 80）；编码失败回退 JPEG（质量 85） |
| 动图 | 只取第一帧，避免缩略图自身动起来 |
| 生成时机 | 导入期间异步生成、导入结束不等待；失败不阻塞入库，`thumb_name` 置 NULL，UI 回退加载原图（D-I05，见 `import.md` §7.3） |
| 网格加载 | 仍按瓦片实际像素设置 `cacheWidth/cacheHeight`，控制解码内存 |

## 6. 导入与一致性

> 实现级模块、错误码与验收见 [import.md](./import.md)；本节只约定持久化顺序与一致性。

单张图片的导入顺序：

1. 流式读取源文件写入 `tmp/`，同时计算 `SHA-256` 并保留首 64 字节（单遍）。
2. 魔数嗅探格式；不支持则删除临时文件并计入失败。
3. 查 `content_hash`：命中则**删除临时文件并计入"跳过重复"**。
4. 解码探测尺寸 / 首帧 / 可解码性（isolate）；失败或超限不入库。
5. 生成随机编码，移动到 `memes/<shard>/<code>.<ext>`。
6. 插入 `memes` 记录（与文件移动不构成事务，靠启动自检兜底）。
7. 入队生成缩略图。

**启动自检**：扫描 `memes/` 与数据库比对，删除无记录的孤儿文件；数据库中记录存在但文件缺失的条目标记为异常并在 UI 提示。`tmp/` 目录启动时清空。

## 7. 迁移策略

```sql
PRAGMA user_version;  -- v1 = 1
```

- 每个版本一个迁移函数，按序执行，失败则整库回滚并提示用户备份。
- 迁移前自动复制 `littlememe.db` 为 `littlememe.db.bak.<version>`，保留最近 3 份。

## 8. 为 WebDAV 同步预留的设计

> **2026-12-29 注记（`cloud-sync.md` D-SYNC-03 / 实施）**：本期需求形态已由「WebDAV 多端同步」改为 **WebDAV 备份 / 恢复**（手动备份快照 + 选任意快照全量覆盖），非双向同步。以下预留设计在备份 / 恢复中仍被复用：`content_hash` / `tags.name` 作为跨设备身份、时间 UTC epoch millis、相对路径、`memes/` 原图作为快照单元。缩略图不入备份（恢复后重建）。

本期不实现同步，但结构上避免将来返工：

- 记录身份用 `content_hash`（跨设备稳定），标签身份用 `tags.name`（跨设备稳定），不使用自增 id 做同步键。
- 时间统一存 UTC epoch millis，避免时区差异。
- 所有路径为相对路径，同步单元可以是"`memes/` + `thumbs/` + 数据库"整体。
- 冲突判定所需信息（内容哈希、导入时间、收藏时间）均已落库。

## 9. 容量估算

| 规模 | 原图（按均 300 KB） | 缩略图（按均 25 KB） | 数据库 |
| ---- | ---- | ---- | ---- |
| 1,000 张 | ≈ 300 MB | ≈ 25 MB | < 5 MB |
| 10,000 张 | ≈ 3 GB | ≈ 250 MB | < 50 MB |

结论：文件系统压力主要来自原图，缩略图开销可忽略；数据库在万级规模下无压力。

## 10. 语言与字体偏好（2026-12-12 迭代）

语言与字体属于**设备本地显示偏好**，不新增 SQLite 表，也不进入数据库备份或未来同步。

| 存储位置 | key | 类型 | 说明 |
| ---- | ---- | ---- | ---- |
| `shared_preferences` | `settings.locale` | String | 界面语言，如 `zh` / `en` |
| `shared_preferences` | `settings.font_source` | String | `bundled` / `system` |
| `shared_preferences` | `settings.font_family` | String | 字体族名，如 `Noto Sans SC` |
| `shared_preferences` | `settings.font_language` | String? | 选择字体时的界面语言，用于切换语言后的缺字回退判断（D-F16） |
| `shared_preferences` | `settings.font_selected_at` | int? | 字体选择时间戳（毫秒），便于排查 |
| `shared_preferences` | `onboarding.typography_completed` | bool | 是否完成首启语言/字体步骤 |
| `shared_preferences` | `onboarding.completed` | bool | 是否完成完整引导（沿用现有键） |

- 字体文件随应用打包在 `assets/fonts/`，不写入用户数据目录，也不参与 `memes/` / `thumbs/` 的备份与迁移。
- 启动时若已选字体不存在或不再支持当前语言，自动切回默认字体并更新上述键。
- 未来若做跨设备同步，语言/字体偏好需要单独设计，不能直接随数据库同步。
- 详细需求见 [custom-fonts.md](./custom-fonts.md)。
