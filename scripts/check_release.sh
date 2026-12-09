#!/usr/bin/env bash
# 检查 dist/OffworkPet.zip：解压后签名有效、同时含 arm64 和 x86_64、8 张状态图齐全
set -euo pipefail
cd "$(dirname "$0")/.."
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
ditto -x -k dist/OffworkPet.zip "$T"
APP="$T/OffworkPet.app"
codesign --verify "$APP"
ARCHS=$(lipo -archs "$APP/Contents/MacOS/OffworkPet")
[[ "${ARCHS}" == *arm64* && "${ARCHS}" == *x86_64* ]] || { echo "[check] 架构不全：${ARCHS}"; exit 1; }
for s in morning lunch sleepy revive countdown offwork overtime slacking; do
    [ -f "$APP/Contents/Resources/pet_$s.png" ] || { echo "[check] 缺图：pet_$s.png"; exit 1; }
done
echo "[check] OK：签名有效，架构 ${ARCHS}，8 张图齐全"
