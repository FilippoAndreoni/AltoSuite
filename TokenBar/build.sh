#!/bin/bash
set -eu
cd "$(dirname "$0")"
app=TokenBar.app
mkdir -p "$app/Contents/Resources" "$app/Contents/MacOS"
cp Info.plist "$app/Contents/"
cp usage.exp "$app/Contents/Resources/"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
for cpu in arm64 x86_64; do
  swiftc -target ${cpu}-apple-macos14.0 -O -import-objc-header scan.h Core.swift Live.swift Panel.swift Chrome.swift main.swift -o "$tmp/$cpu-TokenBar"
  swiftc -target ${cpu}-apple-macos14.0 -O capture.swift -o "$tmp/$cpu-capture"
done
xcrun lipo -create "$tmp/arm64-TokenBar" "$tmp/x86_64-TokenBar" -output "$app/Contents/MacOS/TokenBar"
for cpu in arm64 x86_64; do xcrun lipo -archs "$app/Contents/MacOS/TokenBar" | grep -qw "$cpu"; done
codesign --force --sign - "$app/Contents/MacOS/TokenBar"
xcrun lipo -create "$tmp/arm64-capture" "$tmp/x86_64-capture" -output "$app/Contents/MacOS/capture"
for cpu in arm64 x86_64; do xcrun lipo -archs "$app/Contents/MacOS/capture" | grep -qw "$cpu"; done
codesign --force --sign - "$app/Contents/MacOS/capture"
codesign --force --sign - "$app"
codesign --verify --strict --all-architectures "$app"
