#!/bin/bash
# Builds the Release app for the Simulator (no signing needed) and fails if any photo file is inside it.
# The sample photos are copied into Debug builds only, and the repo is public (spec, Sample images).
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
derived="$(mktemp -d)"
trap 'rm -rf "$derived"' EXIT

xcodebuild -project "$root/FinalTakeApp/FinalTake Lite.xcodeproj" -scheme "FinalTake Lite" \
  -configuration Release -sdk iphonesimulator -derivedDataPath "$derived" \
  CODE_SIGNING_ALLOWED=NO build > "$derived/build.log" 2>&1 || { tail -20 "$derived/build.log"; exit 1; }

app="$derived/Build/Products/Release-iphonesimulator/FinalTake Lite.app"
photos="$(find "$app" \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.heic' \))"
if [ -n "$photos" ]; then
  echo "FAIL: the Release app contains photo files:"
  echo "$photos"
  exit 1
fi
echo "OK: the Release app contains no photo files."
