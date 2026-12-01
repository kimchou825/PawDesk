#!/bin/zsh
set -e
if [ -z "$1" ]; then
  echo "用法: ./release.sh <版本号> [更新说明]"
  echo "示例: ./release.sh 1.1 \"新增跨屏跟随与一键自动更新\""
  exit 1
fi

VERSION="$1"
NOTES="${2:-Release v${VERSION}}"
DIR="$(cd "$(dirname "$0")" && pwd)"
APP="$DIR/KunKunPet.app"
PLIST="$APP/Contents/Info.plist"
DIST="$DIR/dist"
ZIP="$DIST/KunKunPet-v${VERSION}.zip"

# 1. Update version in Info.plist
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString ${VERSION}" "$PLIST" 2>/dev/null || \
  /usr/libexec/PlistBuddy -c "Add :CFBundleShortVersionString string ${VERSION}" "$PLIST"
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion ${VERSION}" "$PLIST"

# 2. Build & sign with trusted KunKunPet Dev certificate
swiftc "$DIR/KunKunPet.swift" \
  -o "$APP/Contents/MacOS/KunKunPet" \
  -framework Cocoa -framework ApplicationServices -framework ScreenCaptureKit
codesign --force --deep --sign "KunKunPet Dev" "$APP"

# 3. Package KunKunPet.app into zip (preserving macOS bundle & signature)
mkdir -p "$DIST"
rm -f "$ZIP"
ditto -c -k --sequesterRsrc --keepParent "$APP" "$ZIP"

echo "✅ 已打包完成: $ZIP"

# 4. Publish via gh CLI if installed and authenticated
if command -v gh >/dev/null 2>&1; then
  echo "检测到 gh CLI，正在发布到 GitHub Releases (v${VERSION})..."
  gh release create "v${VERSION}" "$ZIP" \
    --repo kimchou825/kunkun-pet \
    --title "v${VERSION}" \
    --notes "$NOTES"
  echo "🎉 已发布到 https://github.com/kimchou825/kunkun-pet/releases/tag/v${VERSION}"
else
  echo "请将 $ZIP 上传到 GitHub Release (tag: v${VERSION})，桌宠启动后会自动识别并提示一键更新！"
fi
