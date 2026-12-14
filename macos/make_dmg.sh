#!/bin/bash
# Baut Paperless Desk.app (Release, nur Apple-Chips) und packt sie in PaperlessDesk.dmg.
#   macos/make_dmg.sh [Version]
set -e
cd "$(dirname "$0")/.."
VERSION="${1:-$(tr -d ' \r\n' < VERSION)}"
flutter build macos --release --build-name="$VERSION" --build-number="${GITHUB_RUN_NUMBER:-1}"
APP="build/macos/Build/Products/Release/Paperless Desk.app"
# Ad-hoc-Signatur (ohne Apple-Zertifikat), damit macOS die App startet.
codesign --force --deep --sign - "$APP"
STAGE=$(mktemp -d)
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Programme"
mkdir -p build/dmg
rm -f build/dmg/PaperlessDesk.dmg
hdiutil create -volname "Paperless Desk" -srcfolder "$STAGE" -ov -format UDZO build/dmg/PaperlessDesk.dmg
echo "→ build/dmg/PaperlessDesk.dmg"
