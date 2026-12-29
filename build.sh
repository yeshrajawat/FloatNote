#!/bin/zsh
# Builds FloatNote.app and installs it in /Applications.
set -e
cd "$(dirname "$0")"
APP="/Applications/FloatNote.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
swiftc -O main.swift -o "$APP/Contents/MacOS/FloatNote"
cp Info.plist "$APP/Contents/Info.plist"
cp AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
codesign --force --sign - "$APP"
echo "Installed $APP"
