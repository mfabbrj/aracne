#!/bin/bash
# Builds Aracne.app (Universal: arm64 + x86_64) into ./dist.
#   SIGN_IDENTITY="Developer ID Application: Name (TEAMID)" ./Scripts/build_app.sh
# Without SIGN_IDENTITY the app is ad-hoc signed (runs locally, cannot be notarized).
#   ARCHS="arm64" ./Scripts/build_app.sh    # single architecture
set -euo pipefail
cd "$(dirname "$0")/.."
source Resources/version.env
ARCHS="${ARCHS:-arm64 x86_64}"
DIST=dist
APP="$DIST/Aracne.app"

echo "==> Building release for: $ARCHS"
BINARIES=()
for arch in $ARCHS; do
  swift build -c release --triple "$arch-apple-macosx14.0" --scratch-path ".build/$arch"
  BINARIES+=(".build/$arch/release/Aracne")
done

echo "==> Assembling bundle"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
if [ ${#BINARIES[@]} -gt 1 ]; then
  lipo -create "${BINARIES[@]}" -output "$APP/Contents/MacOS/Aracne"
else
  cp "${BINARIES[0]}" "$APP/Contents/MacOS/Aracne"
fi
sed -e "s/\$(VERSION)/$VERSION/" -e "s/\$(BUILD_NUMBER)/$BUILD_NUMBER/" -e "s/\$(BUNDLE_ID)/$BUNDLE_ID/" \
  Resources/Info.plist > "$APP/Contents/Info.plist"
printf "APPL????" > "$APP/Contents/PkgInfo"

echo "==> Rendering icon"
ICONSET="$(mktemp -d)/AppIcon.iconset"
"$APP/Contents/MacOS/Aracne" --render-iconset "$ICONSET"
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"

echo "==> Signing"
if [ -n "${SIGN_IDENTITY:-}" ]; then
  codesign --force --options runtime --timestamp --entitlements Resources/Aracne.entitlements \
    --sign "$SIGN_IDENTITY" "$APP"
else
  codesign --force --sign - --entitlements Resources/Aracne.entitlements "$APP"
fi
codesign --verify --deep --strict "$APP"
lipo -info "$APP/Contents/MacOS/Aracne"
echo "==> Done: $APP ($VERSION build $BUILD_NUMBER)"
