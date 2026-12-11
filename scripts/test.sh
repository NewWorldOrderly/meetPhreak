#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/sdk.sh; pick_sdk
OUT="$(mktemp -d)"
swiftc -sdk "$SDK" -o "$OUT/tests" Sources/MeetPhreakCore/*.swift Tests/main.swift
"$OUT/tests" || { rm -f "$HOME"/Library/Preferences/test.meetphreak.*.plist; exit 1; }
rm -f "$HOME"/Library/Preferences/test.meetphreak.*.plist   # throwaway settings from the location tests
