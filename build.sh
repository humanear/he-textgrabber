#!/bin/bash
# Builds MenuText, installs it in ~/Applications, and starts it.
set -e   # Stop at the first error so a broken build never replaces a working app
cd "$(dirname "$0")"
APP="build/MenuText.app"
DEST="$HOME/Applications/MenuText.app"

mkdir -p "$APP/Contents/MacOS" "$HOME/Applications"
cp Info.plist "$APP/Contents/Info.plist"
swiftc -O -swift-version 5 Sources/*.swift -o "$APP/Contents/MacOS/MenuText"

# "-" is a free local signature. It changes with every build, so macOS may ask
# for Screen Recording again. If you have a signing certificate, run
# SIGN_ID="certificate name" ./build.sh and the permission will stick.
codesign --force --sign "${SIGN_ID:--}" "$APP"

# Quit the old copy first, otherwise it keeps running the old code
pkill -x MenuText || true
sleep 1
ditto "$APP" "$DEST"
open "$DEST"
echo "Installed and started: $DEST"
