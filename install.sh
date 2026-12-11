#!/bin/bash
# Installs meetPhreak on this Mac: whisper.cpp, the speech model, and the app.
# Usage: ./install.sh        (safe to re-run; it skips what is already done)
#        ./install.sh uninstall   (removes the app; keeps your transcripts and the model)
set -euo pipefail
cd "$(dirname "$0")"

SUPPORT="$HOME/Library/Application Support/meetPhreak"
MODEL="$SUPPORT/models/ggml-large-v3-turbo.bin"
MODEL_URL="https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-large-v3-turbo.bin"

if [ "${1:-}" = "uninstall" ]; then
  rm -rf /Applications/meetPhreak.app
  echo "Removed /Applications/meetPhreak.app. Transcripts in ~/Documents/Meetings and the model in $SUPPORT were kept."
  exit 0
fi

[ "$(uname -s)" = "Darwin" ] && [ "$(uname -m)" = "arm64" ] || { echo "Needs an Apple Silicon Mac." >&2; exit 1; }
[ "$(sw_vers -productVersion | cut -d. -f1)" -ge 14 ] || { echo "Needs macOS 14 or newer." >&2; exit 1; }

if ! xcode-select -p >/dev/null 2>&1 || ! command -v swiftc >/dev/null; then
  echo "Installing Apple's command line tools (a dialog will appear). Re-run this script when it finishes."
  xcode-select --install || true
  exit 1
fi
command -v brew >/dev/null || { echo "Homebrew is required: https://brew.sh" >&2; exit 1; }

echo "==> whisper.cpp"
brew list whisper-cpp >/dev/null 2>&1 || brew install whisper-cpp

echo "==> speech model (1.5 GB, one time)"
mkdir -p "$(dirname "$MODEL")"
if [ ! -f "$MODEL" ] || [ "$(stat -f%z "$MODEL")" -lt 1000000000 ]; then
  curl -L --fail -C - -o "$MODEL" "$MODEL_URL"
fi

echo "==> building the app"
./build.sh

echo "==> installing to /Applications"
rm -rf /Applications/meetPhreak.app
cp -R build/meetPhreak.app /Applications/

cat <<MSG

Installed. Open meetPhreak from /Applications (or Spotlight). On the first recording macOS will ask for:
  - Microphone
  - Screen & System Audio Recording  (this is how call audio is captured; no video is recorded)
Approve both, then quit and reopen the app once. Start/stop shortcut: Control-Option-Command-R.
Transcripts are saved in ~/Documents/Meetings.
MSG
