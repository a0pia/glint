#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

APP_NAME="Hızlı Çeviri"
EXEC_NAME="HizliCeviri"
BUILD_DIR="build"
APP_BUNDLE="$BUILD_DIR/$APP_NAME.app"
CONTENTS="$APP_BUNDLE/Contents"

rm -rf "$APP_BUNDLE"
mkdir -p "$CONTENTS/MacOS" "$CONTENTS/Resources"

echo "▸ Derleniyor…"
swiftc -O -swift-version 5 \
  -target arm64-apple-macos13.0 \
  -o "$BUILD_DIR/$EXEC_NAME" \
  Sources/*.swift

cp Info.plist "$CONTENTS/Info.plist"
cp Resources/languages.json "$CONTENTS/Resources/"

ICNS="$BUILD_DIR/AppIcon.icns"
if [[ ! -f "$ICNS" || tools/make_icon.swift -nt "$ICNS" ]]; then
  echo "▸ Simge üretiliyor…"
  ICONSET="$BUILD_DIR/AppIcon.iconset"
  rm -rf "$ICONSET" && mkdir -p "$ICONSET"
  swift tools/make_icon.swift "$BUILD_DIR/AppIcon-1024.png" >/dev/null
  for s in 16 32 128 256 512; do
    sips -z $s $s "$BUILD_DIR/AppIcon-1024.png" --out "$ICONSET/icon_${s}x${s}.png" >/dev/null
    d=$((s * 2))
    sips -z $d $d "$BUILD_DIR/AppIcon-1024.png" --out "$ICONSET/icon_${s}x${s}@2x.png" >/dev/null
  done
  iconutil -c icns "$ICONSET" -o "$ICNS"
  rm -rf "$ICONSET"
fi
cp "$ICNS" "$CONTENTS/Resources/AppIcon.icns"
cp "$BUILD_DIR/$EXEC_NAME" "$CONTENTS/MacOS/$EXEC_NAME"
chmod +x "$CONTENTS/MacOS/$EXEC_NAME"

echo "▸ İmzalanıyor (ad-hoc)…"
codesign --force --sign - "$APP_BUNDLE" >/dev/null 2>&1

echo "▸ Hazır: $APP_BUNDLE"
if [[ "${1:-}" != "--no-open" ]]; then
  open "$APP_BUNDLE"
fi
