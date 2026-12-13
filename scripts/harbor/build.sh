#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
mkdir -p build/harbor
swiftc -swift-version 6 Whisky/Harbor/HarborPlan.swift Whisky/Harbor/LocalGames.swift scripts/harbor/main.swift -o build/harbor/plan-tests
build/harbor/plan-tests
export SKIP_SWIFTLINT_BUILD_PHASE=YES
xcodebuild -project Whisky.xcodeproj -scheme Whisky -configuration Release \
  -destination 'platform=macOS,arch=arm64' -derivedDataPath build/HarborDerived \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" ONLY_ACTIVE_ARCH=YES build
stage=$(mktemp -d "$PWD/build/harbor/export.XXXXXX")
trap 'rm -rf "$stage"' EXIT
app="$stage/Whisky Harbor.app"
ditto build/HarborDerived/Build/Products/Release/Whisky.app "$app"
test -x "$app/Contents/MacOS/Whisky"
test -x "$app/Contents/Resources/WhiskyCmd"
helper="$app/Contents/Helpers/HarborPlay.app"
# Sign Whisky's own frameworks first. Keep HarborPlay's signature and VM entitlements intact.
mv "$helper" "$stage/engine.app"
codesign --force --deep --sign - "$app"
mv "$stage/engine.app" "$helper"
codesign --force --entitlements Whisky/Whisky.entitlements --sign - "$app"
codesign --verify --deep --strict "$app"
codesign -d --entitlements :- "$helper" > "$stage/rights.plist"
[[ "$(/usr/libexec/PlistBuddy -c 'Print :com.apple.security.hypervisor' "$stage/rights.plist")" == true ]]
"$helper/Contents/MacOS/harborplay-vm" --selftest-graphics-path --launch-app 2406770 2>&1 | tee "$stage/runtime.log"
grep -F 'selftest-graphics-path: PASS' "$stage/runtime.log"
grep -F 'harborplay.fex_eac=1' "$stage/runtime.log"
grep -F 'harborplay.launch_app=2406770' "$stage/runtime.log"
mkdir "$stage/Local Games"
"$helper/Contents/MacOS/harborplay-vm" --selftest-graphics-path \
    --share "$stage/Local Games" --share-mount /home/steamos/WhiskyGames --no-share-library 2>&1 | tee "$stage/local.log"
grep -F 'selftest-graphics-path: PASS' "$stage/local.log"
grep -F 'harborplay.share=/home/steamos/WhiskyGames' "$stage/local.log"
if grep -Eq 'harborplay\.(share_library|launch_app)=' "$stage/local.log"; then exit 1; fi
ditto -c -k --keepParent "$app" "$stage/Whisky-Harbor-arm64.zip"
mv "$stage/Whisky-Harbor-arm64.zip" build/harbor/
if [[ -d "build/harbor/Whisky Harbor.app" ]]; then
    mv "build/harbor/Whisky Harbor.app" "$stage/previous.app"
fi
mv "$app" build/harbor/
(cd build/harbor && shasum -a 256 Whisky-Harbor-arm64.zip > SHA256SUMS)
