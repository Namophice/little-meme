# 品牌资源

| 文件 | 用途 |
| ---- | ---- |
| `little_meme_logo.svg` | 应用标志源文件（1024 × 1024），设计规格见 `docs/design/visual-refresh-2.md` §7 |
| `little_meme_logo.png` | README 与文档使用的 256 px 徽标 |
| `little_meme_logo_mono_black.png` | 单色黑版（黑底白猫），用于托盘与通知栏 |
| `little_meme_logo_mono_white.png` | 单色白版（白底黑猫），用于托盘与通知栏 |

## 构图

固定 `#4C9EEB → #A8DDFF` 蓝白渐变底板，不随主题色变化（D-V11/D-V14）。主体为原创萌系小猫脸：白色圆脸、天蓝双耳与头顶条带（内耳冰蓝）、深蓝动漫眼（双白高光）、`ω` 猫嘴、冰蓝腮红与白色呆毛。≤32 px 的导出和 Flutter 绘制会去除耳内色、腮红、呆毛及高光，仅保留底板、白脸、双眼圆点和单弧笑嘴；呆毛仅 ≥ 48 px 保留。单色版为纯黑 / 纯白两版：底板单色，脸与五官反白/镂空。

## 导出

在项目根目录运行 `dart run tool/generate_icons.dart`，可重新生成：

- Android：`mipmap-mdpi` 至 `mipmap-xxxhdpi` 的 5 档启动图标；
- Windows：16 / 24 / 32 / 48 / 64 / 128 / 256 七档 PNG 内嵌 ICO；
- Web：普通与 maskable 的 192 / 512 PNG，以及 32 px favicon；maskable 前景使用 66% 安全区；
- 文档：256 px `little_meme_logo.png`；
- 单色版：256 px `little_meme_logo_mono_black.png` / `little_meme_logo_mono_white.png`。

Flutter 与生成脚本共享 `lib/app/branding/brand_geometry.dart` 中的归一化几何。迭代二（蓝白猫脸）之前的旧 SVG 与旧导出物保存在 `docs/design/archive/2026-12-13-brand-blue/`，迭代一之前的资产保存在 `docs/design/archive/2026-12-12-brand-refresh/`。
