#!/bin/zsh
set -e
DIR="$(cd "$(dirname "$0")" && pwd)"
swiftc "$DIR/PawDesk.swift" \
  -o "$DIR/PawDesk.app/Contents/MacOS/PawDesk" \
  -framework Cocoa -framework ApplicationServices -framework ScreenCaptureKit -framework Vision
codesign --force --deep --sign "KunKunPet Dev" "$DIR/PawDesk.app"
pkill -x PawDesk 2>/dev/null || true
pkill -x KunKunPet 2>/dev/null || true
sleep 0.3
open "$DIR/PawDesk.app"
echo "Built, signed, and launched PawDesk.app!"
