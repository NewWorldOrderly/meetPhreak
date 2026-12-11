# Sourced by build.sh and test.sh. Sets SDK to one the installed swiftc can actually use.
# A Command Line Tools install can end up with a default SDK newer than its compiler;
# in that case fall back to the newest older SDK that works.
pick_sdk() {
  local probe; probe="$(mktemp -d)/p.swift"; echo 'import Foundation' > "$probe"
  local default; default="$(xcrun --show-sdk-path 2>/dev/null)"
  local sdk
  for sdk in "$default" $(ls -d /Library/Developer/CommandLineTools/SDKs/MacOSX1[5-9]*.sdk 2>/dev/null | sort -r); do
    [ -n "$sdk" ] || continue
    if swiftc -sdk "$sdk" -typecheck "$probe" >/dev/null 2>&1; then SDK="$sdk"; return 0; fi
  done
  echo "No usable macOS SDK for this Swift compiler. Run: xcode-select --install" >&2; return 1
}
