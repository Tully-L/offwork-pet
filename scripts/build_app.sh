#!/usr/bin/env bash
# 构建 dist/OffworkPet.app：release 编译 + 拼 bundle + 拷资源 + ad-hoc 签名
set -euo pipefail
cd "$(dirname "$0")/.."

echo "[build] 1/4 swift build -c release"
swift build -c release --product OffworkPet
BIN="$(swift build -c release --show-bin-path)/OffworkPet"

APP=dist/OffworkPet.app
echo "[build] 2/4 拼装 $APP"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/OffworkPet"

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleIdentifier</key><string>com.tully.offworkpet</string>
    <key>CFBundleName</key><string>下班倒计时桌宠</string>
    <key>CFBundleDisplayName</key><string>下班倒计时桌宠</string>
    <key>CFBundleExecutable</key><string>OffworkPet</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>0.1.0</string>
    <key>CFBundleVersion</key><string>1</string>
    <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
    <key>LSMinimumSystemVersion</key><string>13.0</string>
    <key>LSUIElement</key><true/>
    <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST

echo "[build] 3/4 拷贝资源"
cp Resources/*.png "$APP/Contents/Resources/"

echo "[build] 4/4 ad-hoc codesign"
codesign --force --deep --sign - "$APP"
codesign --verify --verbose "$APP"
echo "[build] 完成：$APP"
