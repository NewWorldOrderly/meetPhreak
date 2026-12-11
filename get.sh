#!/bin/bash
# Installs the latest meetPhreak release. Run this on any Apple Silicon Mac (macOS 14+):
#   curl -fsSL https://raw.githubusercontent.com/NewWorldOrderly/meetPhreak/main/get.sh | bash
# Downloading with curl (not a browser) means macOS does not quarantine the app, so it opens normally.
set -euo pipefail

[ "$(uname -m)" = "arm64" ] || { echo "meetPhreak needs an Apple Silicon Mac." >&2; exit 1; }
[ "$(sw_vers -productVersion | cut -d. -f1)" -ge 14 ] || { echo "meetPhreak needs macOS 14 or newer." >&2; exit 1; }

URL="https://github.com/NewWorldOrderly/meetPhreak/releases/latest/download/meetPhreak.zip"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT

echo "Downloading meetPhreak..."
curl -fL --progress-bar -o "$T/meetPhreak.zip" "$URL"
ditto -x -k "$T/meetPhreak.zip" "$T"
[ -d "$T/meetPhreak.app" ] || { echo "The download did not contain the app." >&2; exit 1; }

osascript -e 'tell application "meetPhreak" to quit' >/dev/null 2>&1 || true
sleep 1
rm -rf /Applications/meetPhreak.app
ditto "$T/meetPhreak.app" /Applications/meetPhreak.app
xattr -dr com.apple.quarantine /Applications/meetPhreak.app 2>/dev/null || true

echo "Installed to /Applications/meetPhreak.app. Opening it..."
open /Applications/meetPhreak.app
cat <<MSG

First launch: it asks your name, then downloads the speech model once (1.5 GB).
On the first recording, allow Microphone and Screen & System Audio Recording, then quit and reopen the app once.
MSG
