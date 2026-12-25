#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
root=$PWD
app=$1
chrome=Chrome.swift
case "$app" in
 ToolBar) display=ToolBar; chrome=../Shared/Chrome.swift; flags=(-D TOOLBAR -framework Quartz -framework PDFKit ../Shared/Shelf.swift ../Shared/FilePanel.swift Export.swift Utilities.swift Panel.swift);;
 AltoBar) display=StatBar; flags=(-D STATBAR -import-objc-header Sensors.h -framework IOKit Ranking.swift Fan.swift Energy.swift EnergyPanel.swift ../Shared/Processes.swift Data.swift Menu.swift Panel.swift);;
 TokenBar) display=TokenBar; flags=(-D TOKENBAR -import-objc-header scan.h Core.swift Live.swift Panel.swift Connections.swift);;
 NetBar) display=NetBar; flags=(-D NETBAR -import-objc-header Traffic.h -framework CoreWLAN -framework Network ../Shared/Processes.swift Data.swift Panel.swift);;
 ClipBar) display=ClipBar; flags=(-D CLIPBAR History.swift ../Shared/Shelf.swift ../Shared/FilePanel.swift);;
 *) exit 1;;
esac
if [[ "$app" == ToolBar ]];then
 webp="$root/.build/webp"
 if [[ ! -f "$webp/libsharpyuv.a" ]];then bash Tools/webp.sh;fi
 flags+=(-import-objc-header "$webp/libwebp-1.6.0/src/webp/encode.h" "$webp/libwebp.a" "$webp/libsharpyuv.a")
fi
sparkle=$root/.build/sparkle
if [[ ! -d "$sparkle/Sparkle.framework" ]];then
 mkdir -p "$sparkle"
 curl -fLsS https://github.com/sparkle-project/Sparkle/releases/download/2.11.1/Sparkle-2.11.1.tar.xz -o .build/s.tar.xz
 echo 'd1ab0b72bb04127d1bc3c530a65521a69399149c772d18937e4b5a18a73ade98  .build/s.tar.xz'|shasum -a 256 -c -
 tar -xf .build/s.tar.xz -C "$sparkle"
fi
cd "$app"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
out="$tmp/$display.app"
c="$out/Contents"
mkdir -p "$c"/{MacOS,Resources,Frameworks}
cp Info.plist "$c/"
for lang in en it fr de; do
 mkdir -p "$c/Resources/$lang.lproj"
 plutil -convert binary1 -o "$c/Resources/$lang.lproj/Localizable.strings" "../Shared/Locales/$lang.lproj/Localizable.strings"
done
if [[ "$app" == ToolBar ]];then
 cp "$webp/libwebp-1.6.0"/{COPYING,PATENTS} "$c/Resources/"
fi
art="$root/.build/$display"
mkdir -p "$art/App.iconset"
swift ../Tools/Art.swift "$display" "$art"
if [[ "$app" != AltoBar ]];then
 iconutil -c icns "$art/App.iconset" -o "$c/Resources/App.icns"
 plutil -insert CFBundleIconFile -string App "$c/Info.plist"
fi
if [[ "${LOCAL_INSTALL:-0}" == 1 && "$app" != ClipBar ]];then
 plutil -replace CFBundleIdentifier -string "local.filippo.$app" "$c/Info.plist"
fi
sign(){
 if [[ -n "${IDENTITY:-}" ]];then
  codesign --force --options runtime --timestamp --sign "$IDENTITY" "$1"
 else
  codesign --force --sign - "$1"
 fi
}
ditto "$sparkle/Sparkle.framework" "$c/Frameworks/Sparkle.framework"
cp "$sparkle/LICENSE" "$c/Resources/Sparkle-LICENSE.txt"
sf="$c/Frameworks/Sparkle.framework/Versions/B"
if [[ -n "${IDENTITY:-}" ]];then
 for nested in "$sf"/XPCServices/*.xpc "$sf/Autoupdate" "$sf/Updater.app" "$c/Frameworks/Sparkle.framework"; do sign "$nested"; done
fi
if [[ "$app" == AltoBar ]];then
 swift Icon.swift
 iconutil -c icns AltoBar.iconset -o "$c/Resources/AltoBar.icns"
 for cpu in arm64 x86_64;do
  clang -target ${cpu}-apple-macos14.0 -O2 -c Temperature.c -o "$tmp/$cpu.o"
  clang -target ${cpu}-apple-macos14.0 -O2 -framework CoreFoundation -framework IOKit FanHelper.c "$tmp/$cpu.o" -o "$tmp/$cpu-fan"
 done
 lipo -create "$tmp"/{arm64,x86_64}-fan -output "$c/MacOS/StatFan"
 sign "$c/MacOS/StatFan"
 printf 'let fanDigest = "%s"\n' "$(shasum -a 256 "$c/MacOS/StatFan"|cut -d' ' -f1)" > "$tmp/Digest.swift"
elif [[ "$app" == TokenBar ]];then
 cp usage.exp "$c/Resources/"
fi
for cpu in arm64 x86_64; do
 extra=()
 if [[ "$app" == AltoBar ]];then extra=("$tmp/$cpu.o" "$tmp/Digest.swift");fi
 swiftc -target ${cpu}-apple-macos14.0 -O -whole-module-optimization -F "$sparkle" -framework Sparkle -Xlinker -rpath -Xlinker @executable_path/../Frameworks "${flags[@]}" ${extra[@]+"${extra[@]}"} "$chrome" ../Shared/MenuFace.swift ../Shared/Setup.swift main.swift -o "$tmp/$cpu"
done
lipo -create "$tmp/arm64" "$tmp/x86_64" -output "$c/MacOS/$app"
sign "$out"
codesign --verify --deep --strict --all-architectures "$out"
for cpu in arm64 x86_64;do lipo -archs "$c/MacOS/$app" | grep -qw "$cpu";done
dir="$root/.build/${BUILD_FOLDER:-apps}"
mkdir -p "$dir"
if [[ -d "$dir/$display.app" ]];then mv "$dir/$display.app" "$tmp/previous.app";fi
ditto "$out" "$dir/$display.app"
