#!/bin/sh
# Usage: Scripts/build-app.sh [--install] [--open]
set -eu

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
cd "$ROOT"

IDENTITY="${SIGNING_IDENTITY:-Mote Local Development}"
INSTALL=0
OPEN=0
while [ "$#" -gt 0 ]; do
    case "$1" in
        --install) INSTALL=1 ;;
        --open) INSTALL=1; OPEN=1 ;;
        *) echo "Unknown option: $1" >&2; exit 64 ;;
    esac
    shift
done

IDENTITIES="$(security find-identity -v -p codesigning)"
case "$IDENTITIES" in
    *"\"$IDENTITY\""*) ;;
    *) sh "$ROOT/Scripts/setup-signing.sh" ;;
esac

swift build --disable-sandbox -c release --product Mote
BINARY="$ROOT/.build/release/Mote"
STAGE="$ROOT/dist/Mote.app"
CONTENTS="$STAGE/Contents"
MACOS="$CONTENTS/MacOS"
RESOURCES="$CONTENTS/Resources"
mkdir -p "$MACOS" "$RESOURCES"
cp "$BINARY" "$MACOS/Mote"
cp "$ROOT/Resources/Info.plist" "$CONTENTS/Info.plist"
printf 'APPL????' > "$CONTENTS/PkgInfo"
if [ -f "$ROOT/Resources/AppIconSource.png.base64" ]; then
    sh "$ROOT/Scripts/build-icon.sh"
    cp "$ROOT/.build/icon/AppIcon.icns" "$RESOURCES/AppIcon.icns"
elif [ -f "$ROOT/Resources/AppIcon.icns" ]; then
    cp "$ROOT/Resources/AppIcon.icns" "$RESOURCES/AppIcon.icns"
fi
plutil -lint "$CONTENTS/Info.plist" >/dev/null

# A stable identity and designated requirement allow normal code-only updates to
# retain TCC grants. This is deliberately NOT a fresh ad-hoc signature per build.
codesign --force --sign "$IDENTITY" \
    --identifier app.mote.local --timestamp=none --generate-entitlement-der "$STAGE"
codesign --verify --deep --strict --verbose=2 "$STAGE"
codesign -d -r- "$STAGE"

if [ "$INSTALL" -eq 1 ]; then
    if pgrep -x Mote >/dev/null 2>&1; then
        osascript -e 'quit app "Mote"' >/dev/null 2>&1 || true
        sleep 1
    fi
    ditto "$STAGE" "/Applications/Mote.app"
    codesign --verify --deep --strict "/Applications/Mote.app"
    echo "Installed: /Applications/Mote.app"
fi
if [ "$OPEN" -eq 1 ]; then
    open "/Applications/Mote.app"
fi

echo "Built: $STAGE"
echo "Signed with: $IDENTITY"
