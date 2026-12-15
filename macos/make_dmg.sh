#!/bin/bash
# ---------------------------------------------------------------------------
# Baut Paperless Desk.app (Release) und packt sie in build/dmg/PaperlessDesk.dmg.
#   macos/make_dmg.sh [Version]
#
# Weitergabe ohne Gatekeeper-Warnung (wie bei Mealie Recipes, eigener Mac):
#   MAC_SIGN_IDENTITY="<Hash oder Name des Developer-ID-Application-Zertifikats>"
#       → signiert Frameworks, App und DMG mit Hardened Runtime
#   MAC_NOTARY_PROFILE="profilname"
#       → zusätzlich notarisieren und „heften“ (einmalig vorher:
#         xcrun notarytool store-credentials profilname …)
# Ohne Identität: Ad-hoc-Signatur – läuft, aber andere Macs fragen beim
# ersten Start nach („Dennoch öffnen“).
# ---------------------------------------------------------------------------
set -euo pipefail
cd "$(dirname "$0")/.."
VERSION="${1:-$(tr -d ' \r\n' < VERSION)}"
SIGN_ID="${MAC_SIGN_IDENTITY:-}"
APP_NAME="Paperless Desk"
APP="build/macos/Build/Products/Release/$APP_NAME.app"
ENTITLEMENTS="macos/Runner/Release.entitlements"
OUT="build/dmg/PaperlessDesk.dmg"

echo "▸ Flutter-Release-Build $VERSION …"
flutter build macos --release --build-name="$VERSION" --build-number="${GITHUB_RUN_NUMBER:-1}"
[ -d "$APP" ] || { echo "✗ App nicht gefunden: $APP" >&2; exit 1; }

STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
ditto "$APP" "$STAGE/$APP_NAME.app"
# Finder-Dienst auf Deutsch („Zu Paperless hochladen“) – vor dem Signieren.
mkdir -p "$STAGE/$APP_NAME.app/Contents/Resources/de.lproj"
printf '"Upload to Paperless" = "Zu Paperless hochladen";\n' \
  > "$STAGE/$APP_NAME.app/Contents/Resources/de.lproj/ServicesMenu.strings"
ln -s /Applications "$STAGE/Programme"

if [ -n "$SIGN_ID" ]; then
  echo "▸ Signieren mit Developer ID (Hardened Runtime) …"
  SIGN=(codesign --force --timestamp --options runtime -s "$SIGN_ID")
else
  echo "▸ Ad-hoc-Signatur (keine MAC_SIGN_IDENTITY gesetzt)"
  SIGN=(codesign --force --options runtime -s -)
fi
# Erst die eingebetteten Frameworks/Bibliotheken, dann die App (kein --deep:
# das würde die Entitlements der App auch auf die Frameworks stempeln).
find "$STAGE/$APP_NAME.app/Contents/Frameworks" -maxdepth 1 \
     \( -name "*.framework" -o -name "*.dylib" \) -print0 |
  xargs -0 -I{} "${SIGN[@]}" "{}"
"${SIGN[@]}" --entitlements "$ENTITLEMENTS" "$STAGE/$APP_NAME.app"
codesign --verify --strict "$STAGE/$APP_NAME.app"

echo "▸ DMG erstellen …"
mkdir -p build/dmg
rm -f "$OUT"
hdiutil create -volname "$APP_NAME" -srcfolder "$STAGE" -ov -format UDZO "$OUT" >/dev/null

if [ -n "$SIGN_ID" ]; then
  codesign --force --timestamp -s "$SIGN_ID" "$OUT"
  if [ -n "${MAC_NOTARY_PROFILE:-}" ]; then
    echo "▸ Notarisieren (kann einige Minuten dauern) …"
    xcrun notarytool submit "$OUT" --keychain-profile "$MAC_NOTARY_PROFILE" --wait
    xcrun stapler staple "$OUT"
  fi
fi
echo "✓ $OUT"
