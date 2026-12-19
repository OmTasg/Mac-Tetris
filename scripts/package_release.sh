#!/bin/bash
set -euo pipefail

DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )/.." && pwd )"
cd "$DIR"

VERSION="${1:-1.1.0}"
VERSION="${VERSION#v}"
BUILD_NUM="${2:-2}"

PLIST_PATH="$DIR/Stacker.app/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $VERSION" "$PLIST_PATH"
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion $BUILD_NUM" "$PLIST_PATH"

echo "Building universal release binary (arm64 + x86_64) for v${VERSION}..."
swift build -c release --arch arm64 --arch x86_64
UNIVERSAL_BIN="$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path)/Stacker"

mkdir -p "$DIR/Stacker.app/Contents/MacOS"
cp "$UNIVERSAL_BIN" "$DIR/Stacker.app/Contents/MacOS/Stacker"
chmod +x "$DIR/Stacker.app/Contents/MacOS/Stacker"
/usr/bin/xattr -cr "$DIR/Stacker.app" >/dev/null 2>&1 || true
codesign --force --deep --sign - "$DIR/Stacker.app"

DIST_DIR="$DIR/dist"
rm -rf "$DIST_DIR"
mkdir -p "$DIST_DIR"

ZIP_PATH="$DIST_DIR/Stacker-macOS.zip"
DMG_PATH="$DIST_DIR/Stacker-v${VERSION}-Installer.dmg"
DMG_STAGE="$DIST_DIR/dmg_stage"

echo "Packaging $ZIP_PATH..."
/usr/bin/ditto -c -k --keepParent "$DIR/Stacker.app" "$ZIP_PATH"

echo "Packaging $DMG_PATH..."
mkdir -p "$DMG_STAGE"
/usr/bin/ditto "$DIR/Stacker.app" "$DMG_STAGE/Stacker.app"
ln -s /Applications "$DMG_STAGE/Applications"
cat > "$DMG_STAGE/How to Install.txt" << 'EOF'
Stacker - Falling Tetra Blocks (macOS)
======================================

1. Drag "Stacker.app" into the "Applications" folder.
2. Open Stacker from Applications (look for the Tetra icon in your top macOS menu bar).
3. If macOS Gatekeeper asks the first time because this app is community-distributed:
   Right-click Stacker.app -> Open -> Open
   (Or run in Terminal: xattr -cr /Applications/Stacker.app)

Future updates download and install automatically from GitHub Releases
(Right-click the menu bar icon -> Check for Updates...).
EOF

hdiutil create -volname "Stacker v${VERSION}" -srcfolder "$DMG_STAGE" -ov -format UDZO "$DMG_PATH"
rm -rf "$DMG_STAGE"

cp "$DIR/install.sh" "$DIST_DIR/install.sh"
chmod +x "$DIST_DIR/install.sh"

(
    cd "$DIST_DIR"
    shasum -a 256 "Stacker-macOS.zip" "Stacker-v${VERSION}-Installer.dmg" "install.sh" > SHA256SUMS.txt
)

echo "Packaged release artifacts in $DIST_DIR:"
ls -lh "$DIST_DIR"
file "$DIR/Stacker.app/Contents/MacOS/Stacker"
