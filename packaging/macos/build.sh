#!/usr/bin/env bash
# Build a universal (Apple Silicon + Intel) DiffCraft.app and a drag-to-install .dmg in dist/.
# The disk image holds DiffCraft.app, a shortcut to /Applications and "Uninstall DiffCraft.command".
#
# Signing (all optional):
#   MACOS_SIGN_IDENTITY   "Developer ID Application: …" to sign with; without it the app is
#                         ad-hoc signed, which Apple Silicon needs to run it at all.
#   APPLE_ID, APPLE_TEAM_ID, APPLE_APP_PASSWORD
#                         with a real identity, notarize and staple the .dmg so Gatekeeper
#                         opens it without a warning.
set -euo pipefail
cd "$(dirname "$0")/../.."
VERSION=$(grep -m1 '^version' Cargo.toml | cut -d'"' -f2)
rustup target add aarch64-apple-darwin x86_64-apple-darwin
for t in aarch64-apple-darwin x86_64-apple-darwin; do
    MACOSX_DEPLOYMENT_TARGET=11.0 cargo build --release -p diffcraft --target "$t"
done

mkdir -p dist
APP=dist/DiffCraft.app
rm -rf "$APP" && mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
for bin in diffcraft diffcraft-cli; do
    lipo -create -output "$APP/Contents/MacOS/$bin" \
        "target/aarch64-apple-darwin/release/$bin" "target/x86_64-apple-darwin/release/$bin"
done

# Icon: build an .icns from the 1024 px PNG, with the sizes iconutil expects.
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
ICONSET="$WORK/DiffCraft.iconset"
mkdir -p "$ICONSET"
SRC_ICON=assets/brand/diffcraft-icon-1024.png
for s in 16 32 128 256 512; do
    sips -z $s $s "$SRC_ICON" --out "$ICONSET/icon_${s}x${s}.png" >/dev/null
    sips -z $((s*2)) $((s*2)) "$SRC_ICON" --out "$ICONSET/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/DiffCraft.icns"
sed "s/@VERSION@/${VERSION}/g" packaging/macos/Info.plist > "$APP/Contents/Info.plist"
printf 'APPL????' > "$APP/Contents/PkgInfo"

if [ -n "${MACOS_SIGN_IDENTITY:-}" ]; then
    for bin in diffcraft-cli diffcraft; do
        codesign --force --timestamp --options runtime --sign "$MACOS_SIGN_IDENTITY" "$APP/Contents/MacOS/$bin"
    done
    codesign --force --timestamp --options runtime --sign "$MACOS_SIGN_IDENTITY" "$APP"
else
    codesign --force --deep --sign - "$APP"
fi
codesign --verify --deep --strict "$APP"

# Disk image contents.
STAGE="$WORK/dmg"
mkdir -p "$STAGE"
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"
cp packaging/macos/uninstall.command "$STAGE/Uninstall DiffCraft.command"
chmod +x "$STAGE/Uninstall DiffCraft.command"

DMG="dist/DiffCraft-${VERSION}-macos-universal.dmg"
rm -f "$DMG"
hdiutil create -volname "DiffCraft ${VERSION}" -srcfolder "$STAGE" -ov -format UDZO "$DMG"

if [ -n "${MACOS_SIGN_IDENTITY:-}" ]; then
    codesign --force --timestamp --sign "$MACOS_SIGN_IDENTITY" "$DMG"
    if [ -n "${APPLE_ID:-}" ] && [ -n "${APPLE_TEAM_ID:-}" ] && [ -n "${APPLE_APP_PASSWORD:-}" ]; then
        xcrun notarytool submit "$DMG" --apple-id "$APPLE_ID" --team-id "$APPLE_TEAM_ID" \
            --password "$APPLE_APP_PASSWORD" --wait
        xcrun stapler staple "$DMG"
    fi
fi
echo "Wrote $DMG"
