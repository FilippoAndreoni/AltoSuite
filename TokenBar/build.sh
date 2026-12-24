#!/bin/bash
set -eu
cd "$(dirname "$0")"
app=TokenBar.app
mkdir -p "$app/Contents/Resources" "$app/Contents/MacOS"
cp Info.plist "$app/Contents/"
cp usage.exp "$app/Contents/Resources/"
swiftc -target arm64-apple-macos14.0 -O -import-objc-header scan.h Core.swift Live.swift Panel.swift main.swift -o "$app/Contents/MacOS/TokenBar"
swiftc -target arm64-apple-macos14.0 -O capture.swift -o "$app/Contents/MacOS/capture"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
