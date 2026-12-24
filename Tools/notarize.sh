#!/bin/bash
# Keep the submission ID for each distinct archive so an interrupted run can resume.
set -euo pipefail
artifact="$1"
profile=${NOTARY_PROFILE:-AltoSuite}
cache="$PWD/.build/submissions"
mkdir -p "$cache"
sha=$(shasum -a 256 "$artifact" | cut -d' ' -f1)
request="$cache/$sha"
if [[ ! -s "$request.json" ]];then
 xcrun notarytool submit "$artifact" --keychain-profile "$profile" --output-format json > "$request.pending"
 plutil -extract id raw "$request.pending" >/dev/null
 mv "$request.pending" "$request.json"
fi
id=$(plutil -extract id raw "$request.json")
echo "Notary service: $(basename "$artifact") $id"
xcrun notarytool wait "$id" --keychain-profile "$profile" --timeout 20m --output-format json > "$request.result" || true
xcrun notarytool info "$id" --keychain-profile "$profile" --output-format json > "$request.info"
status=$(plutil -extract status raw "$request.info")
echo "$status"
if [[ "$status" != Accepted ]];then
 if [[ "$status" == Invalid || "$status" == Rejected ]];then
  xcrun notarytool log "$id" --keychain-profile "$profile" "$request.log"
 fi
 exit 1
fi
