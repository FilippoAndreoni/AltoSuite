#!/bin/bash
set -eu
cd "$(dirname "$0")"
app=AltoBar.app
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp Info.plist "$app/Contents/"
swift Icon.swift
iconutil -c icns AltoBar.iconset -o "$app/Contents/Resources/AltoBar.icns"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
for cpu in arm64 x86_64; do
  clang -target ${cpu}-apple-macos14.0 -O2 -c Temperature.c -o "$tmp/$cpu.o"
  swiftc -target ${cpu}-apple-macos14.0 -O -import-objc-header Sensors.h -framework IOKit Fan.swift Data.swift Menu.swift Panel.swift Chrome.swift main.swift "$tmp/$cpu.o" -o "$tmp/$cpu-AltoBar"
done
xcrun lipo -create "$tmp/arm64-AltoBar" "$tmp/x86_64-AltoBar" -output "$app/Contents/MacOS/AltoBar"
for cpu in arm64 x86_64; do xcrun lipo -archs "$app/Contents/MacOS/AltoBar" | grep -qw "$cpu"; done
codesign --force --sign - "$app/Contents/MacOS/AltoBar"
codesign --force --sign - "$app"
codesign --verify --strict --all-architectures "$app"
