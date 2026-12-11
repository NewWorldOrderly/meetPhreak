#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/sdk.sh; pick_sdk
OUT="$(mktemp -d)"
swiftc -sdk "$SDK" -o "$OUT/tests" Sources/MeetPhreakCore/*.swift Tests/main.swift
"$OUT/tests"
