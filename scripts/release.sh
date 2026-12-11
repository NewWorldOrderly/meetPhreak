#!/bin/bash
# Builds, tests and publishes a GitHub release with the zipped app. Usage: scripts/release.sh 0.1.0
set -euo pipefail
cd "$(dirname "$0")/.."
V="${1:?usage: release.sh VERSION   (for example 0.1.0)}"
git diff --quiet && git diff --cached --quiet || { echo "Commit your changes first." >&2; exit 1; }

scripts/test.sh
MEETPHREAK_VERSION="$V" ./build.sh
codesign --verify --deep --strict build/meetPhreak.app
rm -f build/meetPhreak.zip
ditto -c -k --keepParent build/meetPhreak.app build/meetPhreak.zip

git push -q
gh release create "v$V" build/meetPhreak.zip --title "meetPhreak $V" --notes "Install on an Apple Silicon Mac (macOS 14+):

    curl -fsSL https://raw.githubusercontent.com/NewWorldOrderly/meetPhreak/main/get.sh | bash

Or download meetPhreak.zip below, unzip, and move meetPhreak.app to Applications. macOS will block a browser-downloaded copy the first time: open System Settings > Privacy & Security and click Open Anyway."
echo "Released v$V"
