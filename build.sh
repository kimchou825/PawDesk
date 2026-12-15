#!/bin/zsh
set -e
DIR="$(cd "$(dirname "$0")" && pwd)"
APP="$DIR/PawDesk.app"
BIN="$APP/Contents/MacOS/PawDesk"
TMP_BUILD="$(mktemp -d)"
trap 'rm -rf "$TMP_BUILD"' EXIT

# Stop running process BEFORE overwriting binary/signature on disk
pkill -x PawDesk 2>/dev/null || true
pkill -x KunKunPet 2>/dev/null || true
sleep 0.2

# Build optimized Universal binary (Apple Silicon + Intel, macOS 13.0+)
swiftc -O "$DIR/PawDesk.swift" \
  -target arm64-apple-macos13.0 \
  -o "$TMP_BUILD/PawDesk-arm64" \
  -framework Cocoa -framework ApplicationServices -framework ScreenCaptureKit -framework Vision -framework IOKit -framework EventKit
swiftc -O "$DIR/PawDesk.swift" \
  -target x86_64-apple-macos13.0 \
  -o "$TMP_BUILD/PawDesk-x86_64" \
  -framework Cocoa -framework ApplicationServices -framework ScreenCaptureKit -framework Vision -framework IOKit -framework EventKit
lipo -create "$TMP_BUILD/PawDesk-arm64" "$TMP_BUILD/PawDesk-x86_64" -output "$BIN"

SIGN_ID="-"
if security find-identity -v -p codesigning 2>/dev/null | grep -q '"KunKunPet Dev"'; then
  SIGN_ID="KunKunPet Dev"
fi
codesign --force --deep --sign "$SIGN_ID" "$APP"
codesign --verify --deep --strict "$APP"
sleep 0.2
open "$APP"
echo "Built Universal (-O, macOS 13.0+), signed ($SIGN_ID), and launched PawDesk.app!"
