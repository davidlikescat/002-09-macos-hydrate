#!/bin/bash
# HydrateReminder.swift → ~/Applications/HydrateReminder.app 빌드
# swiftc 단일 파일 컴파일 + .app 번들 수동 구성 (LSUIElement = Dock 아이콘 없음)
set -e

HERE="$(cd "$(dirname "$0")" && pwd)"
SRC="$HERE/HydrateReminder.swift"
APP="$HOME/Applications/HydrateReminder.app"
MACOS="$APP/Contents/MacOS"
BIN="$MACOS/HydrateReminder"

mkdir -p "$MACOS" "$APP/Contents/Resources"

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>HydrateReminder</string>
  <key>CFBundleDisplayName</key><string>휴식 리마인더</string>
  <key>CFBundleIdentifier</key><string>com.aicoderlab.hydrate</string>
  <key>CFBundleExecutable</key><string>HydrateReminder</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST

echo "컴파일 중..."
swiftc -O -swift-version 5 "$SRC" -o "$BIN" -framework AppKit

echo "빌드 완료: $APP"
echo "실행:    open \"$APP\""
