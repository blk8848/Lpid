#!/bin/bash
set -e

PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
BUILD_DIR="$PROJECT_DIR/.build"
TOOLS_DIR="$PROJECT_DIR/tools"
APP_DIR="$PROJECT_DIR/Lpid.app"
BUNDLE_DIR="$APP_DIR/Contents/MacOS"
RES_DIR="$APP_DIR/Contents/Resources"

echo "=== 编译 Lpid ==="
cd "$PROJECT_DIR"
mkdir -p "$BUILD_DIR"

swiftc -O -o "$BUILD_DIR/Lpid" \
    Sources/Lpid/main.swift \
    Sources/Lpid/AppDelegate.swift \
    Sources/Lpid/PortMonitor.swift \
    Sources/Lpid/SystemMonitor.swift \
    Sources/Lpid/PopoverController.swift \
    -framework AppKit \
    -framework Foundation

echo "=== 生成应用图标 ==="
cd "$BUILD_DIR"

swiftc -o GenerateIcon "$TOOLS_DIR/GenerateIcon.swift" -framework AppKit
./GenerateIcon
iconutil -c icns icon.iconset -o AppIcon.icns
rm -rf icon.iconset GenerateIcon

cd "$PROJECT_DIR"

echo "=== 创建 .app 包 ==="
rm -rf "$APP_DIR"
mkdir -p "$BUNDLE_DIR"
mkdir -p "$RES_DIR"

cp "$BUILD_DIR/Lpid" "$BUNDLE_DIR/Lpid"
cp "$BUILD_DIR/AppIcon.icns" "$RES_DIR/AppIcon.icns"

cat > "$APP_DIR/Contents/Info.plist" << 'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN"
 "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>
    <string>Lpid</string>
    <key>CFBundleIdentifier</key>
    <string>com.lpid.menubar</string>
    <key>CFBundleName</key>
    <string>Lpid</string>
    <key>CFBundleVersion</key>
    <string>1.0</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
</dict>
</plist>
PLIST

echo "=== 完成 ==="
echo "App 路径: $APP_DIR"
echo ""
echo "运行方式:"
echo "  open $APP_DIR"
echo ""
echo "或双击 Finder 中的 Lpid.app"
