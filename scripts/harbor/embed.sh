#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Xcode build phase. Ship the signed, version-pinned engine as nested code.
set -euo pipefail
version=2.0.2
digest=412504156bcbef12a54f8450aeab6d48f5d82049775cd817f96986c2a1b50777
destination="$TARGET_BUILD_DIR/$CONTENTS_FOLDER_PATH/Helpers/HarborPlay.app"
cache="$PROJECT_TEMP_DIR/HarborDownloads"
mkdir -p "$cache" "$(dirname "$destination")"
image="$cache/HarborPlay-$version.dmg"
work=$(mktemp -d "$cache/staging.XXXXXX")
mounted=false
cleanup() {
    if $mounted; then hdiutil detach "$work/mount" || return; fi
    rm -rf "$work"
}
trap cleanup EXIT
verify() { [[ "$(shasum -a 256 "$1" | awk '{print $1}')" == "$digest" ]]; }
if [[ ! -f "$image" ]] || ! verify "$image"; then
    curl --proto '=https' --proto-redir '=https' -fLsS --retry 3 \
        "https://github.com/Bil0000/harborplay/releases/download/v$version/HarborPlay-$version.dmg" -o "$work/download"
    verify "$work/download" || { echo 'error: HarborPlay checksum mismatch'; exit 1; }
    mv "$work/download" "$image"
fi
mkdir "$work/mount"
hdiutil attach -nobrowse -readonly -mountpoint "$work/mount" "$image"
mounted=true
sourceApp="$work/mount/HarborPlay.app"
codesign --verify --deep --strict "$sourceApp"
[[ "$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$sourceApp/Contents/Info.plist")" == io.github.bil0000.harborplay ]]
[[ "$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$sourceApp/Contents/Info.plist")" == "$version" ]]
if [[ -e "$destination" ]]; then mv "$destination" "$work/old.app"; fi
ditto "$sourceApp" "$destination"
codesign --verify --deep --strict "$destination"
test -x "$destination/Contents/MacOS/harborplay-vm"
test -f "$destination/Contents/Resources/harborplay-layer.img"
