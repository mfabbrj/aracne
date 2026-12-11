#!/bin/bash
# Packages dist/Aracne.app into dist/Aracne-<version>.dmg (drag-to-Applications layout).
#   SIGN_IDENTITY=... ./Scripts/make_dmg.sh   # also signs the DMG
set -euo pipefail
cd "$(dirname "$0")/.."
source Resources/version.env
APP=dist/Aracne.app
DMG="dist/Aracne-$VERSION.dmg"
[ -d "$APP" ] || { echo "Run Scripts/build_app.sh first"; exit 1; }
STAGE="$(mktemp -d)"
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"
rm -f "$DMG"
# hdiutil occasionally fails with "Resource busy" on CI runners: retry.
for attempt in 1 2 3 4 5; do
  hdiutil create -volname "Aracne $VERSION" -srcfolder "$STAGE" -fs HFS+ -format UDZO -imagekey zlib-level=9 -ov "$DMG" && break
  [ "$attempt" = 5 ] && exit 1
  echo "hdiutil failed, retrying ($attempt)"; sleep $((attempt * 3))
done
rm -rf "$STAGE"
if [ -n "${SIGN_IDENTITY:-}" ]; then codesign --force --timestamp --sign "$SIGN_IDENTITY" "$DMG"; fi
hdiutil verify "$DMG"
echo "==> $DMG"
