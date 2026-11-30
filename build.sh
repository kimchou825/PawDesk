#!/bin/zsh
set -e
DIR="$(cd "$(dirname "$0")" && pwd)"
swiftc "$DIR/KunKunPet.swift" \
  -o "$DIR/KunKunPet.app/Contents/MacOS/KunKunPet" \
  -framework Cocoa -framework ApplicationServices -framework ScreenCaptureKit
codesign --force --deep --sign "KunKunPet Dev" "$DIR/KunKunPet.app"
pkill -x KunKunPet 2>/dev/null || true
sleep 0.3
open "$DIR/KunKunPet.app"
echo "Built, signed with 'KunKunPet Dev', and launched!"
