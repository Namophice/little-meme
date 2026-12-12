# 品牌资源

| 文件 | 用途 |
| ---- | ---- |
| `little_meme_logo.svg` | 应用标志源文件（1024 × 1024），设计规格见 `docs/design/visual-refresh.md` §11 |
| `little_meme_logo.png` | README 与文档使用的 256 px 徽标 |

## 构图

固定 `#FF7A45 → #FFB07A` 渐变底板，不随主题色变化。白色圆角 L 构成外框，内角为原创动漫脸：双眼、`ω` 嘴、腮红与顶部呆毛。≤32 px 的导出和 Flutter 绘制会去除呆毛、腮红及高光，仅保留 L、双眼和单弧笑嘴。

## 导出

在项目根目录运行 `dart run tool/generate_icons.dart`，可重新生成：

- Android：`mipmap-mdpi` 至 `mipmap-xxxhdpi` 的 5 档启动图标；
- Windows：16 / 24 / 32 / 48 / 64 / 128 / 256 七档 PNG 内嵌 ICO；
- Web：普通与 maskable 的 192 / 512 PNG，以及 32 px favicon；maskable 前景使用 66% 安全区；
- 文档：256 px `little_meme_logo.png`。

Flutter 与生成脚本共享 `lib/app/branding/brand_geometry.dart` 中的归一化几何。旧 SVG 与旧导出物保存在 `docs/design/archive/2026-12-12-brand-refresh/`。
