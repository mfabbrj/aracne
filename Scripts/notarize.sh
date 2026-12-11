#!/bin/bash
# Notarizes and staples the DMG. One-time setup of credentials in the keychain:
#   xcrun notarytool store-credentials aracne-notary --apple-id <id> --team-id <TEAMID> --password <app-specific-password>
# Then:
#   NOTARY_PROFILE=aracne-notary ./Scripts/notarize.sh
set -euo pipefail
cd "$(dirname "$0")/.."
source Resources/version.env
DMG="dist/Aracne-$VERSION.dmg"
PROFILE="${NOTARY_PROFILE:?Set NOTARY_PROFILE to a notarytool keychain profile}"
xcrun notarytool submit "$DMG" --keychain-profile "$PROFILE" --wait
xcrun stapler staple "$DMG"
xcrun stapler validate "$DMG"
spctl --assess --type open --context context:primary-signature -v "$DMG"
