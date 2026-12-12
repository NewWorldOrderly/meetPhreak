#!/bin/bash
# Builds build/meetPhreak.app with swiftc (SwiftPM is not needed). Usage: ./build.sh
set -euo pipefail
cd "$(dirname "$0")"
source scripts/sdk.sh; pick_sdk

APP="build/meetPhreak.app"
rm -rf "$APP"; mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp Resources/AppIcon.icns LICENSE THIRD_PARTY_NOTICES.txt "$APP/Contents/Resources/"

swiftc -sdk "$SDK" -O -parse-as-library -target "$(uname -m)-apple-macos14.0" \
  -o "$APP/Contents/MacOS/meetPhreak" Sources/MeetPhreakCore/*.swift Sources/MeetPhreak/*.swift

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>meetPhreak</string>
  <key>CFBundleDisplayName</key><string>meetPhreak</string>
  <key>CFBundleIdentifier</key><string>app.meetphreak</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundleExecutable</key><string>meetPhreak</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>${MEETPHREAK_VERSION:-0.1.0}</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSMicrophoneUsageDescription</key>
  <string>meetPhreak records your microphone so your side of the meeting can be transcribed on this Mac.</string>
</dict></plist>
PLIST

# Sign with the stable local certificate so macOS keeps the Microphone / Screen Recording grants across
# rebuilds (scripts/make-signing-identity.sh creates it). Falls back to ad-hoc, which works but makes
# macOS forget the permissions on every rebuild.
scripts/make-signing-identity.sh || true
IDENTITY="${MEETPHREAK_SIGN_IDENTITY:-meetPhreak Local Signing}"
security find-identity -p codesigning | grep -q "$IDENTITY" || IDENTITY="-"
# Bundle the transcription engine so the app runs on a Mac without Homebrew.
scripts/bundle-engine.sh "$APP/Contents/Resources/engine" "$IDENTITY"

codesign --force --sign "$IDENTITY" "$APP"
echo "Built $APP (signed: $IDENTITY)"
