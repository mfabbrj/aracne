#!/bin/bash
# Removes Aracne completely: app, data, preferences, login item, logs.
set -euo pipefail
BUNDLE_ID=app.aracne.Aracne
osascript -e 'tell application "Aracne" to quit' 2>/dev/null || true
pkill -x Aracne 2>/dev/null || true
rm -rf "/Applications/Aracne.app" "$HOME/Applications/Aracne.app"
rm -rf "$HOME/Library/Application Support/Aracne"
rm -rf "$HOME/Library/Saved Application State/$BUNDLE_ID.savedState"
rm -f  "$HOME/Library/Preferences/$BUNDLE_ID.plist"
rm -rf "$HOME/Library/Caches/$BUNDLE_ID"
defaults delete "$BUNDLE_ID" 2>/dev/null || true
echo "Aracne removed. (If it was set to open at login, macOS drops the login item when the app is deleted.)"
