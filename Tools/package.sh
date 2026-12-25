#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
dest=${DEST:-"$PWD/.build/dist"}
mkdir -p "$dest" "$dest/updates"
if [[ ! -x .build/venv/bin/dmgbuild ]];then
 python3 -m venv .build/venv
 .build/venv/bin/pip install dmgbuild==1.6.5
fi
package_one(){
 local name="$1"
 app="$PWD/.build/${BUILD_FOLDER:-apps}/$name.app"
 plist="$app/Contents/Info.plist"
 version=$(plutil -extract CFBundleShortVersionString raw "$plist")
 build=$(plutil -extract CFBundleVersion raw "$plist")
 dmg="$name-$version.dmg"
 file="$dest/$dmg"
 codesign --verify --strict --deep --all-architectures "$app"
 if [[ -n "${IDENTITY:-}" ]];then
  codesign -dv --verbose=4 "$app" 2>&1 |grep -F 'Authority=Developer ID Application:'
 fi
 if [[ "${REUSE_SIGNED_DMG:-0}" == 1 ]];then
  test -n "${IDENTITY:-}"
  codesign --verify --strict "$file"
  codesign -dv --verbose=4 "$file" 2>&1 |grep -F "Authority=$IDENTITY"
 else
  .build/venv/bin/dmgbuild -s Tools/dmg.py -D app="$app" -D background="$PWD/.build/$name/bg.png" "$name" "$file"
  if [[ -n "${IDENTITY:-}" ]];then
   codesign --force --timestamp --sign "$IDENTITY" "$file"
  fi
 fi
 if [[ -n "${IDENTITY:-}" ]];then
  if ! xcrun stapler validate "$file" >/dev/null 2>&1;then
   bash Tools/notarize.sh "$file"
   xcrun stapler staple "$file"
  fi
  xcrun stapler validate "$file"
 fi
 hdiutil verify "$file" >/dev/null
 }
pids=()
for name in StatBar TokenBar ClipBar NetBar ToolBar; do
 package_one "$name" &
 pids+=("$!")
done
failed=0
for pid in "${pids[@]}";do wait "$pid" || failed=1;done
[[ "$failed" == 0 ]] || exit 1
for name in StatBar TokenBar ClipBar NetBar ToolBar;do
 app="$PWD/.build/${BUILD_FOLDER:-apps}/$name.app"
 plist="$app/Contents/Info.plist"
 version=$(plutil -extract CFBundleShortVersionString raw "$plist")
 build=$(plutil -extract CFBundleVersion raw "$plist")
 dmg="$name-$version.dmg"
 file="$dest/$dmg"
 signer=.build/sparkle/bin/sign_update
 test "$(.build/sparkle/bin/generate_keys --account AltoSuite -p)" = "$(plutil -extract SUPublicEDKey raw "$plist")"
 signature=$("$signer" --account AltoSuite -p "$file")
 swift Tools/verify.swift "$(plutil -extract SUPublicEDKey raw "$plist")" "$file" "$signature"
 tag=${RELEASE_TAG:-v1.4.1-beta.1}
 cat > "$dest/updates/$name.xml" <<XML
<?xml version="1.0" encoding="utf-8"?>
<rss xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle" version="2.0">
<channel><title>$name</title><item>
<title>$name $version</title>
<sparkle:version>$build</sparkle:version>
<sparkle:shortVersionString>$version</sparkle:shortVersionString>
<sparkle:minimumSystemVersion>14.0</sparkle:minimumSystemVersion>
<enclosure url="https://github.com/FilippoAndreoni/AltoSuite/releases/download/$tag/$dmg" length="$(stat -f %z "$file")" type="application/octet-stream" sparkle:edSignature="$signature"/>
</item></channel></rss>
XML
 echo "$name $version OK"
done
(cd "$dest" && shasum -a 256 *.dmg > SHA256SUMS.txt)
