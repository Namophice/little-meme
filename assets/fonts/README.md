# 开发者字体目录

此目录用于存放随 LittleMeme 分发的字体文件。设计说明见
[`docs/design/custom-fonts.md`](../../docs/design/custom-fonts.md)。

> 状态：已实现（T-F02）。启动时应用会扫描本目录下的 `.ttf` / `.otf` 文件，
> 自动解析字体内部 `name` / `cmap` 表；`fonts.json` 登记内置默认字体的元数据；
> 字体通过 Flutter `FontLoader` 动态注册（懒加载，仅默认字体在启动时预加载）。

## 目录规范

- 仅支持 `.ttf` / `.otf`（D-F12）；`.ttc` / `.woff2` 等格式会被忽略并记录日志。
- 新增字体只需把文件放进本目录并重新构建，无需修改业务代码；
  字体族名与显示名从字体内部 `name` 表自动解析，解析失败时跳过并记录日志。
- 字体以“字体族（family）+ 来源”作为唯一标识；开发者字体排在通用字体族之前。
- 默认只显示支持当前界面语言的字体（用固定探针字符检查 `cmap` 覆盖，D-F13）；
  “显示全部字体”开关可查看缺字字体并带有缺字标记。

## `fonts.json`

只登记内置默认字体的元数据（D-F08）；其余字体无需登记。字段：

```json
{
  "defaultFont": {
    "family": "Noto Sans SC",
    "displayName": "Noto Sans SC",
    "asset": "assets/fonts/NotoSansSC-Regular.ttf",
    "weight": 400,
    "style": "normal",
    "license": "SIL Open Font License 1.1",
    "licenseFile": "assets/fonts/NotoSansSC-LICENSE.txt",
    "fallbackFamilies": ["Microsoft YaHei UI", "sans-serif"]
  }
}
```

- `family` 必须与 `lib/app/app_config.dart` 中 `AppConfig.defaultFont.family` 一致
  （族名以 AppConfig 为准，fonts.json 提供显示名、字重、许可证等元数据）。
- 清单缺失或格式错误只影响默认字体元数据，不阻塞应用启动。
- 若默认字体改为系统字体，可在 `app_config.dart` 中将
  `FontPreference.source` 配置为 `FontSource.system`。

## 默认字体

- 字体：Noto Sans SC（`NotoSansSC-Regular.ttf`，变量字体，约 17 MiB）
- 来源：https://github.com/google/fonts/tree/main/ofl/notosanssc
- 许可证：SIL Open Font License 1.1（全文见 `NotoSansSC-LICENSE.txt`）
- 该字体在启动时预加载，缺失时回退到平台默认字体（Windows Segoe UI /
  Android sans-serif），不阻塞启动。

## 可选开发者字体

### Iosevka Curly Medium

- 文件：`IosevkaCurly-Medium.ttf`
- 字体族：`Iosevka Curly Medium`
- 许可证：SIL Open Font License 1.1（Copyright © 2015–2026 Renzhi Li /
  Belleve Invis），全文见 `IosevkaCurly-Medium.LICENSE.txt`
- 注意：该字体不含中文字形；仅作为可选字体，不承担默认字体。
  中文界面下默认因缺字过滤而隐藏，可通过“显示全部字体”查看。

## 使用方式

1. 将 `.ttf` / `.otf` 字体文件放入本目录（仅支持这两种格式）。
2. 若为内置默认字体，更新 `fonts.json` 与 `lib/app/app_config.dart`；
   其他字体自动扫描并解析内部名称，无需登记。
3. 重新构建应用。

## 约束

- 只允许分发许可证与 GPL-3.0 兼容、允许随应用再分发的字体。
- 必须保留字体来源与许可证信息，并在发布页或应用“关于”页提供署名。
- 字体文件缺失或损坏时，应用必须能回退到默认字体，不得崩溃。
- 不建议提交体积过大的字体集合；优先选择子集化或按需字体。
