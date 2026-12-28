#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
umask 077
swift build -c release
app="$PWD/dist/Spoken Notes Local.app"
mkdir -p "$app/Contents/MacOS"
cp "$(swift build -c release --show-bin-path)/SpokenNotes" "$app/Contents/MacOS/SpokenNotes"
cat >"$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>local.spokennotes.recorder</string>
<key>CFBundleIconFile</key><string>Notes.icns</string>
<key>CFBundleExecutable</key><string>SpokenNotes</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleName</key><string>Spoken Notes Local</string>
<key>NSMicrophoneUsageDescription</key><string>Record short sound clips on this Mac when you start listening.</string>
<key>CFBundleVersion</key><string>1</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>NSPrincipalClass</key><string>NSApplication</string>
</dict></plist>
PLIST
bash artwork/build.sh Notes "$app"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
if [[ "$#" -eq 0 ]]; then open "$app"; fi
