#!/usr/bin/env bash
set -euo pipefail

# 打包 macOS 双架构（universal）安装镜像 .dmg（D-PKG-04 / D-PKG-05）。
#
# 用法：bash tool/ci/package_macos.sh <version>
# 产物：little-meme-<version>-macos-universal.dmg（内含 Little Meme.app 与
#       Applications 软链，拖入 Applications 安装）。
#
# 不签名、不公证（D-PKG-02）：README 已写明首次打开需右键「打开」或在系统设置
# 「隐私与安全性」中放行。产物为实验性支持（D-PKG-08），未经真机验证。
#
# 架构：A-PKG-09 方案 A —— 期望单次构建产出 universal（x86_64 + arm64），用
# lipo -archs 硬校验；若产物非 universal（例如某插件仅单架构），脚本直接失败
# 并提示改用方案 B（拆 x64 / arm64 两份构建）。

version="${1:-}"
if [[ -z "$version" ]]; then
  echo "用法：bash tool/ci/package_macos.sh <version>" >&2
  exit 1
fi

flutter build macos --release

app="build/macos/Build/Products/Release/little_meme.app"
if [[ ! -d "$app" ]]; then
  echo "::error::未找到 macOS .app 产物：$app" >&2
  exit 1
fi

main_binary="$app/Contents/MacOS/little_meme"
framework="$app/Contents/Frameworks/FlutterMacOS.framework/FlutterMacOS"

archs="$(lipo -archs "$main_binary" 2>/dev/null || true)"
if [[ "$archs" != *"x86_64"* || "$archs" != *"arm64"* ]]; then
  echo "::error::主可执行文件非 universal（架构：${archs:-未知}）。" >&2
  echo "::error::请改用双架构矩阵方案（A-PKG-09 方案 B）：拆 x64 / arm64 两份构建。" >&2
  exit 1
fi

framework_archs="$(lipo -archs "$framework" 2>/dev/null || true)"
if [[ "$framework_archs" != *"x86_64"* || "$framework_archs" != *"arm64"* ]]; then
  echo "::error::FlutterMacOS.framework 非 universal（架构：${framework_archs:-未知}）。" >&2
  echo "::error::请改用双架构矩阵方案（A-PKG-09 方案 B）：拆 x64 / arm64 两份构建。" >&2
  exit 1
fi

# 暂存目录：.app 重命名为 Finder 显示名，并建 Applications 软链（拖入即安装）。
staging="little-meme-$version-macos-universal"
rm -rf "$staging"
mkdir -p "$staging"
cp -R "$app" "$staging/Little Meme.app"
ln -s /Applications "$staging/Applications"

dmg="little-meme-$version-macos-universal.dmg"
rm -f "$dmg"
hdiutil create -volname "Little Meme" -srcfolder "$staging" -ov -format UDZO "$dmg"
hdiutil verify "$dmg"

# 仅日志确认无 Developer ID 签名（不判失败，D-PKG-02 不签名不公证）。
echo "签名信息（预期无 Developer ID）："
codesign -dv "$staging/Little Meme.app" 2>&1 || true

echo "已产出 $dmg"
