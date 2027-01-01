#!/bin/sh
# Build a compressed, read-only DMG with a drag-to-Applications entry.
set -eu

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
cd "$ROOT"

sh "$ROOT/Scripts/build-app.sh"

VERSION="${VERSION:-$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$ROOT/Resources/Info.plist")}"
ARCH="$(uname -m)"
STAGE="$ROOT/.build/dmg-root"
DMG="$ROOT/dist/Mote-${VERSION}-${ARCH}.dmg"

rm -rf "$STAGE"
mkdir -p "$STAGE" "$ROOT/dist"
ditto "$ROOT/dist/Mote.app" "$STAGE/Mote.app"
ln -s /Applications "$STAGE/Applications"

codesign --verify --deep --strict "$STAGE/Mote.app"
hdiutil create \
    -volname "Mote" \
    -srcfolder "$STAGE" \
    -ov \
    -format UDZO \
    -imagekey zlib-level=9 \
    "$DMG"
hdiutil verify "$DMG"

printf 'DMG created: %s\n' "$DMG"
