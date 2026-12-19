#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
version="$(plutil -extract CFBundleShortVersionString raw Info.plist)"
grep -Fq "Pathbar $version " README.md
grep -Fq "bêta $version" docs/README.fr.md
grep -Fq "## $version " CHANGELOG.md
echo "PASS bundle, README and release notes agree on $version"
swift Tests/CheckTranslations.swift
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
swiftc -swift-version 5 Files.swift Localization.swift Operations.swift Transfer.swift Tests/Disk.swift -o "$tmp/disk"
"$tmp/disk"
