#!/usr/bin/env bash
set -euo pipefail

# 打包 Linux x64 绿色版为 tar.gz（解压即用，D-PKG-03 / D-PKG-05）。
#
# 用法：bash tool/ci/package_linux.sh <version>
# 产物：little-meme-<version>-linux-x64.tar.gz（解压后含 little_meme、lib/、data/）。
#
# 由 .github/workflows/build-linux.yml 在 ubuntu-22.04 runner 上调用（保留较老
# glibc，产物可覆盖更多发行版）。产物为实验性支持（D-PKG-08），未经真机验证。

version="${1:-}"
if [[ -z "$version" ]]; then
  echo "用法：bash tool/ci/package_linux.sh <version>" >&2
  exit 1
fi

flutter build linux --release

bundle="build/linux/x64/release/bundle"
binary="$bundle/little_meme"

if [[ ! -f "$binary" || ! -x "$binary" ]]; then
  echo "::error::未找到可执行的 Linux bundle 产物：$binary" >&2
  exit 1
fi

staging="little-meme-$version-linux-x64"
rm -rf "$staging"
mkdir -p "$staging"

# 保持 bundle 的相对结构（little_meme 可执行文件 + lib/ + data/flutter_assets/），
# 解压即用（与 Windows zip 绿色版口径一致，D-PKG-03）。
cp -R "$bundle"/. "$staging"/

tar -czf "$staging.tar.gz" "$staging"
echo "已产出 $staging.tar.gz"
