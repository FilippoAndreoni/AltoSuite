#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
dest=${DEST:-"$PWD/.build/dist"}
clang -DSIMULATE -IAltoBar AltoBar/FanHelper.c -o .build/simulation
.build/simulation
mount=$(mktemp -d)
trap 'hdiutil detach "$mount" >/dev/null 2>&1 || true; rmdir "$mount" 2>/dev/null || true' EXIT
for name in StatBar TokenBar ClipBar NetBar ToolBar;do
 file=$(echo "$dest/$name"-*.dmg)
 hdiutil attach -nobrowse -readonly -mountpoint "$mount" "$file" >/dev/null
 app="$mount/$name.app"
 test "$(readlink "$mount/Applications")" = /Applications
 test -f "$mount/.DS_Store"
 codesign --verify --deep --strict --all-architectures "$app"
 for binary in "$app"/Contents/MacOS/*; do
  for cpu in arm64 x86_64;do lipo -archs "$binary"|grep -qw "$cpu";done
 done
 plist="$app/Contents/Info.plist"
 feed="$dest/updates/$name.xml"
 signature=$(python3 - "$file" "$feed" "$plist" <<'PY'
import os,sys,plistlib,xml.etree.ElementTree as ET
file,feed,plist=sys.argv[1:]
data=plistlib.load(open(plist,'rb'))
item=ET.parse(feed).find('channel/item')
ns='{http://www.andymatuschak.org/xml-namespaces/sparkle}'
assert data['CFBundleVersion']==item.findtext(ns+'version')
assert data['CFBundleShortVersionString']==item.findtext(ns+'shortVersionString')
e=item.find('enclosure')
assert int(e.get('length'))==os.path.getsize(file)
assert e.get('url').endswith('/'+os.path.basename(file))
print(e.get(ns+'edSignature'))
PY
 )
 swift Tools/verify.swift "$(plutil -extract SUPublicEDKey raw "$plist")" "$file" "$signature"
 hdiutil detach "$mount" >/dev/null
 echo "$name OK"
done
