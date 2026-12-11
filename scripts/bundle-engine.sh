#!/bin/bash
# Copies the whisper.cpp engine (from Homebrew, on the build machine only) into the app so the finished
# app runs on a Mac that has no Homebrew. Usage: bundle-engine.sh DEST_DIR "SIGN_IDENTITY"
# Layout: DEST/bin/whisper-cli + ggml backend plugins, DEST/lib/*.dylib
set -euo pipefail
DEST="$1"; IDENTITY="${2:--}"

WHISPER="$(brew --prefix whisper-cpp 2>/dev/null)" || { echo "Building needs Homebrew's whisper-cpp: brew install whisper-cpp" >&2; exit 1; }
GGML="$(brew --prefix ggml)"; OMP="$(brew --prefix libomp)"

rm -rf "$DEST"; mkdir -p "$DEST/bin" "$DEST/lib"
cp -L "$WHISPER/bin/whisper-cli" "$DEST/bin/"
cp -L "$WHISPER/lib/libwhisper.1.dylib" "$GGML/lib/libggml.1.dylib" "$GGML/lib/libggml-base.1.dylib" \
      "$OMP/lib/libomp.dylib" "$DEST/lib/"
cp -L "$GGML"/libexec/*.so "$DEST/bin/"          # GPU (Metal) and CPU backends, found next to the executable
chmod -R u+w "$DEST"

# Point every /opt/homebrew reference at the bundled copy.
fix() {
  local f="$1" dep base
  while read -r dep; do
    base="$(basename "$dep")"
    [ -f "$DEST/lib/$base" ] || { echo "missing bundled lib for $dep" >&2; exit 1; }
    install_name_tool -change "$dep" "@rpath/$base" "$f"
  done < <(otool -L "$f" | tail -n +2 | awk '{print $1}' | grep -E "^/opt/homebrew|^/usr/local" || true)
}
for f in "$DEST"/lib/*.dylib; do
  install_name_tool -id "@rpath/$(basename "$f")" "$f"
  install_name_tool -add_rpath "@loader_path" "$f" 2>/dev/null || true
  fix "$f"
done
for f in "$DEST"/bin/*; do
  install_name_tool -add_rpath "@loader_path/../lib" "$f" 2>/dev/null || true
  fix "$f"
done

# ggml has the Homebrew plugin folder compiled in and would load those copies first. Overwrite it (same
# length, so the binary stays valid) so the bundled app only ever uses the plugins inside itself.
for f in "$DEST"/lib/*.dylib; do
  LC_ALL=C perl -0777 -pi -e 's{(/opt/homebrew/Cellar/ggml/[0-9.]+/libexec)}{"/nonexistent" . ("x" x (length($1) - 12))}ge' "$f"
done

# Nothing may still point outside the app.
if otool -L "$DEST"/bin/* "$DEST"/lib/* 2>/dev/null | grep -E "/opt/homebrew|/usr/local"; then
  echo "Bundled engine still references Homebrew" >&2; exit 1
fi
for f in "$DEST"/lib/*.dylib "$DEST"/bin/*; do codesign --force --sign "$IDENTITY" "$f" 2>/dev/null; done
echo "Bundled engine: $(du -sh "$DEST" | cut -f1)"
