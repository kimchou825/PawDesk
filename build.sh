#!/bin/zsh
set -e
DIR="$(cd "$(dirname "$0")" && pwd)"
# Stop running process BEFORE overwriting binary/signature on disk
pkill -x PawDesk 2>/dev/null || true
pkill -x KunKunPet 2>/dev/null || true
sleep 0.2
swiftc "$DIR/PawDesk.swift" \
  -target arm64-apple-macos14.0 \
  -o "$DIR/PawDesk.app/Contents/MacOS/PawDesk" \
  -framework Cocoa -framework ApplicationServices -framework ScreenCaptureKit -framework Vision
codesign --force --deep --sign "KunKunPet Dev" "$DIR/PawDesk.app"
sleep 0.2
open "$DIR/PawDesk.app"
echo "Built, signed, and launched PawDesk.app!"
