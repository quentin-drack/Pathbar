#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
tmp=$(mktemp -d /private/tmp/PathbarLaunch.XXXXXX)
app="$tmp/Pathbar Probe.app"
mkdir -p "$tmp/Folder With Spaces" "$app/Contents/MacOS" "$app/Contents/Resources"
cp Info.plist "$app/Contents/"
plutil -replace CFBundleIdentifier -string "com.quentindrack.pathbar.probe.$(uuidgen)" "$app/Contents/Info.plist"
cp -R Resources/*.lproj "$app/Contents/Resources/"
swiftc -D SMOKE -swift-version 5 -framework AppKit *.swift Tests/Launch.swift -o "$app/Contents/MacOS/Pathbar"
codesign --force --sign - "$app"
(cd "$tmp/Folder With Spaces" && PATHBAR_APP="$app" "$OLDPWD/bin/pathbar" .)
for i in {1..100}; do
    if [ -f "$tmp/result" ]; then
        cat "$tmp/result"
        grep -q '^PASS' "$tmp/result"
        rm -rf "$tmp"
        exit 0
    fi
    sleep 0.15
done
echo "Timed out waiting for the test app."
exit 1
