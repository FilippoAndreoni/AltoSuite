#!/bin/bash
set -eu
cd "$(dirname "$0")"
app=AltoBar.app
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp Info.plist "$app/Contents/"
swift Icon.swift
iconutil -c icns AltoBar.iconset -o "$app/Contents/Resources/AltoBar.icns"
clang -target arm64-apple-macos14.0 -O2 -c Temperature.c -o Temperature.o
swiftc -target arm64-apple-macos14.0 -O -import-objc-header Sensors.h -framework IOKit Fan.swift Data.swift Menu.swift Panel.swift main.swift Temperature.o -o "$app/Contents/MacOS/AltoBar"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
