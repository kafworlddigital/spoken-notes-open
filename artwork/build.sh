#!/bin/bash
set -euo pipefail
umask 077
cd "$(dirname "$0")"
name=$1
app=$2
[[ "$name" == "Notes" ]] || exit 2
sourceFile="../script/icon.swift"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
resources="$app/Contents/Resources"
mkdir -p "$resources"
/usr/bin/swift "$sourceFile" "$work/$name.iconset"
/usr/bin/iconutil -c icns "$work/$name.iconset" -o "$resources/$name.icns"
# Keep the classic icon intact. Xcode 26+ can also supply explicit light and dark artwork.
if xcrun --find actool >/dev/null 2>&1 && xcrun --find ictool >/dev/null 2>&1; then
    mkdir -p "$work/compiled" "$work/Assets.xcassets"
    printf '%s\n' '{"info":{"author":"xcode","version":1}}' >"$work/Assets.xcassets/Contents.json"
    xcrun actool --compile "$work/compiled" --platform macosx --target-device mac \
        --minimum-deployment-target 14.0 --app-icon "$name" --output-partial-info-plist "$work/out.plist" \
        --output-format human-readable-text "$work/Assets.xcassets" "$PWD/$name.icon"
    cp "$work/compiled/Assets.car" "$resources/Assets.car"
    plutil -replace CFBundleIconName -string "$name" "$app/Contents/Info.plist"
fi
