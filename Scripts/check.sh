#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
swift Tests/CheckTranslations.swift
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
swiftc -swift-version 5 Files.swift Localization.swift Operations.swift Transfer.swift Tests/Disk.swift -o "$tmp/disk"
"$tmp/disk"
