#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
volume="PathbarScratch-$(uuidgen)"
mount="$tmp/$volume"
hdiutil create -quiet -size 80m -fs APFS -volname "$volume" "$tmp/test.dmg"
mkdir -p "$mount"
hdiutil attach -quiet -nobrowse -mountpoint "$mount" "$tmp/test.dmg"
trap 'hdiutil detach -quiet "$mount" && rm -rf "$tmp"' EXIT
swiftc -swift-version 5 Files.swift Localization.swift Operations.swift Transfer.swift Tests/Disk.swift -o "$tmp/disk"
PATHBAR_TEST_VOLUME="$mount" "$tmp/disk"
