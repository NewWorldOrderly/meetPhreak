#!/bin/bash
# Regenerates Resources/AppIcon.icns from scripts/IconGen.swift. Only needed when the design changes.
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/sdk.sh; pick_sdk
T="$(mktemp -d)"; ICONSET="$T/AppIcon.iconset"; mkdir "$ICONSET"
cp scripts/IconGen.swift "$T/main.swift"   # top-level code must live in main.swift
swiftc -sdk "$SDK" -o "$T/icongen" "$T/main.swift" Sources/MeetPhreak/Ghost.swift
"$T/icongen" "$T/master.png" a
for s in 16 32 128 256 512; do
  sips -z $s $s "$T/master.png" --out "$ICONSET/icon_${s}x${s}.png" >/dev/null
  sips -z $((s*2)) $((s*2)) "$T/master.png" --out "$ICONSET/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o Resources/AppIcon.icns
cp "$T/master.png" Resources/icon-preview.png
echo "Wrote Resources/AppIcon.icns"
