#!/bin/sh
# Build the complete macOS icon family using only system tools.
set -eu

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
SOURCE_BASE64="$ROOT/Resources/AppIconSource.png.base64"
BUILD_DIR="$ROOT/.build/icon"
SOURCE_PNG="$BUILD_DIR/AppIconSource.png"
ICONSET="$BUILD_DIR/AppIcon.iconset"
OUTPUT="$BUILD_DIR/AppIcon.icns"

if [ ! -f "$SOURCE_BASE64" ]; then
    echo "No icon source found; using the system placeholder." >&2
    exit 0
fi

mkdir -p "$BUILD_DIR" "$ICONSET"
base64 -D -i "$SOURCE_BASE64" -o "$SOURCE_PNG"

sips -z 16 16 "$SOURCE_PNG" --out "$ICONSET/icon_16x16.png" >/dev/null
sips -z 32 32 "$SOURCE_PNG" --out "$ICONSET/icon_16x16@2x.png" >/dev/null
sips -z 32 32 "$SOURCE_PNG" --out "$ICONSET/icon_32x32.png" >/dev/null
sips -z 64 64 "$SOURCE_PNG" --out "$ICONSET/icon_32x32@2x.png" >/dev/null
sips -z 128 128 "$SOURCE_PNG" --out "$ICONSET/icon_128x128.png" >/dev/null
sips -z 256 256 "$SOURCE_PNG" --out "$ICONSET/icon_128x128@2x.png" >/dev/null
sips -z 256 256 "$SOURCE_PNG" --out "$ICONSET/icon_256x256.png" >/dev/null
sips -z 512 512 "$SOURCE_PNG" --out "$ICONSET/icon_256x256@2x.png" >/dev/null
sips -z 512 512 "$SOURCE_PNG" --out "$ICONSET/icon_512x512.png" >/dev/null
sips -z 1024 1024 "$SOURCE_PNG" --out "$ICONSET/icon_512x512@2x.png" >/dev/null

rm -f "$OUTPUT"
iconutil -c icns "$ICONSET" -o "$OUTPUT"
echo "Built app icon: $OUTPUT"
