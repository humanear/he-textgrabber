#!/bin/bash
# Builds HE TextGrabber, installs it in ~/Applications, and starts it.
set -e   # Stop at the first error so a broken build never replaces a working app
cd "$(dirname "$0")"
APP="build/HE TextGrabber.app"
DEST="$HOME/Applications/HE TextGrabber.app"

mkdir -p "$APP/Contents/MacOS" "$HOME/Applications"
cp Info.plist "$APP/Contents/Info.plist"
# Without a target, the app would only run on the macOS version that built it
swiftc -O -swift-version 5 -target "$(uname -m)-apple-macosx13.0" Sources/*.swift -o "$APP/Contents/MacOS/HETextGrabber"

# "-" is a free local signature. It changes with every build, so macOS asks for
# Screen Recording again each time. To avoid that, create a file named
# sign.local.sh that sets SIGN_ID to your own signing certificate's name, and
# SIGN_KEYCHAIN if the certificate is not in your main keychain.
# Git ignores that file, so personal signing details never get shared.
if [ -f sign.local.sh ]; then source ./sign.local.sh; fi
if [ -n "$SIGN_KEYCHAIN" ]; then
  codesign --force --keychain "$SIGN_KEYCHAIN" --sign "${SIGN_ID:--}" "$APP"
else
  codesign --force --sign "${SIGN_ID:--}" "$APP"
fi

# Quit the old copy first, otherwise it keeps running the old code
pkill -x HETextGrabber || true
sleep 1
ditto "$APP" "$DEST"
open "$DEST"
echo "Installed and started: $DEST"
