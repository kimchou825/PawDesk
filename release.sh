#!/bin/zsh
set -e
if [ -z "$1" ]; then
  echo "用法: ./release.sh <版本号> [更新说明]"
  echo "示例: ./release.sh 1.2 \"更名为 PawDesk，新增多皮肤架构与通用图标\""
  exit 1
fi

VERSION="$1"
NOTES="${2:-Release v${VERSION}}"
DIR="$(cd "$(dirname "$0")" && pwd)"
APP="$DIR/PawDesk.app"
PLIST="$APP/Contents/Info.plist"
DIST="$DIR/dist"
ZIP="$DIST/PawDesk-v${VERSION}.zip"

# 1. Update version in Info.plist
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString ${VERSION}" "$PLIST" 2>/dev/null || \
  /usr/libexec/PlistBuddy -c "Add :CFBundleShortVersionString string ${VERSION}" "$PLIST"
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion ${VERSION}" "$PLIST"

# 2. Build & sign with trusted local certificate
swiftc "$DIR/PawDesk.swift" \
  -target arm64-apple-macos14.0 \
  -o "$APP/Contents/MacOS/PawDesk" \
  -framework Cocoa -framework ApplicationServices -framework ScreenCaptureKit -framework Vision
codesign --force --deep --sign "KunKunPet Dev" "$APP"

# 3. Package PawDesk.app into zip (preserving macOS bundle & signature)
mkdir -p "$DIST"
rm -f "$ZIP"
ditto -c -k --sequesterRsrc --keepParent "$APP" "$ZIP"

echo "✅ 已打包完成: $ZIP"

# 4. Publish via gh CLI if installed and authenticated
if command -v gh >/dev/null 2>&1; then
  echo "检测到 gh CLI，正在发布到 GitHub Releases (v${VERSION})..."
  gh release create "v${VERSION}" "$ZIP" \
    --repo kimchou825/PawDesk \
    --title "v${VERSION}" \
    --notes "$NOTES"
  echo "🎉 已发布到 https://github.com/kimchou825/PawDesk/releases/tag/v${VERSION}"
else
  echo "请将 $ZIP 上传到 GitHub Release (tag: v${VERSION})，桌宠启动后会自动识别并提示一键更新！"
fi
