#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
mkdir -p build/harbor
swiftc -swift-version 6 Whisky/Harbor/HarborPlan.swift scripts/harbor/main.swift -o build/harbor/plan-tests
build/harbor/plan-tests
export SKIP_SWIFTLINT_BUILD_PHASE=YES
xcodebuild -project Whisky.xcodeproj -scheme Whisky -configuration Release \
  -destination 'platform=macOS,arch=arm64' -derivedDataPath build/HarborDerived \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" ONLY_ACTIVE_ARCH=YES build
app="build/harbor/Whisky Harbor.app"
ditto build/HarborDerived/Build/Products/Release/Whisky.app "$app"
test -x "$app/Contents/MacOS/Whisky"
test -x "$app/Contents/Resources/WhiskyCmd"
codesign --force --deep --sign - "$app"
codesign --force --entitlements Whisky/Whisky.entitlements --sign - "$app"
codesign --verify --deep --strict "$app"
ditto -c -k --keepParent "$app" build/harbor/Whisky-Harbor-arm64.zip
(cd build/harbor && shasum -a 256 Whisky-Harbor-arm64.zip > SHA256SUMS)
