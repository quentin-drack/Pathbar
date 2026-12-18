#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mode="${1:-local}"
case "$mode" in
    local) unset DEVELOPER_ID ;;
    --notarize)
        : "${DEVELOPER_ID:?Set a Developer ID Application signing identity}"
        : "${NOTARY_PROFILE:?Set the name of a notarytool keychain profile}"
        [[ "$DEVELOPER_ID" = "Developer ID Application:"* ]] || exit 1
        ;;
    *) echo "Usage: Scripts/release.sh [--notarize]" >&2; exit 1 ;;
esac
version="$(plutil -extract CFBundleShortVersionString raw Info.plist)"
out="dist/$version"
mkdir -p "$out"
ARCHS="arm64 x86_64" ./build.sh "$out/Pathbar.app"
cd "$out"
if [ "$mode" = --notarize ]; then
    ditto -c -k --sequesterRsrc --keepParent Pathbar.app submit.zip
    xcrun notarytool submit submit.zip --keychain-profile "$NOTARY_PROFILE" --wait
    xcrun stapler staple Pathbar.app
    xcrun stapler validate Pathbar.app
    spctl --assess --type execute Pathbar.app
    suffix=macOS
else
    suffix=local
fi
zipname="Pathbar-$version-$suffix.zip"
codesign --verify --deep --strict Pathbar.app
ditto -c -k --sequesterRsrc --keepParent Pathbar.app "$zipname"
unzip -tq "$zipname"
shasum -a 256 "$zipname" > "$zipname.sha256"
