#!/bin/bash
# Builds build/meetPhreak.app with swiftc (SwiftPM is not needed). Usage: ./build.sh
set -euo pipefail
cd "$(dirname "$0")"
source scripts/sdk.sh; pick_sdk

APP="build/meetPhreak.app"
rm -rf "$APP"; mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp Resources/AppIcon.icns "$APP/Contents/Resources/"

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
  <key>CFBundleShortVersionString</key><string>0.1.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSMicrophoneUsageDescription</key>
  <string>meetPhreak records your microphone so your side of the meeting can be transcribed on this Mac.</string>
</dict></plist>
PLIST

# A stable signing identity keeps macOS permission grants across rebuilds. Ad-hoc ("-") works, but
# macOS may ask for the permissions again after every rebuild.
IDENTITY="${MEETPHREAK_SIGN_IDENTITY:--}"
codesign --force --sign "$IDENTITY" "$APP"
echo "Built $APP (signed: $IDENTITY)"
