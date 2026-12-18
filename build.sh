#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
app="${1:-../Pathbar.app}"
parent="$(dirname "$app")"
mkdir -p "$parent"
if [ -e "$app" ]; then
    [ ! -L "$app" ] && [ "$(plutil -extract CFBundleIdentifier raw "$app/Contents/Info.plist")" = com.quentindrack.pathbar ] || {
        echo "Refusing to overwrite an unrelated destination" >&2
        exit 1
    }
fi
temp="$(mktemp -d "$parent/.pathbar-build.XXXXXX")"
trap 'rm -rf "$temp"' EXIT
contents="$temp/Pathbar.app/Contents"
mkdir -p "$contents/MacOS" "$contents/Resources"
cp Info.plist "$contents/"
cp -R Resources/*.lproj Pathbar.icns "$contents/Resources/"
archs="${ARCHS:-$(uname -m)}"
bins=()
for arch in $archs; do
    case "$arch" in arm64|x86_64) ;; *) echo "Unexpected architecture" >&2; exit 1;; esac
    swiftc -swift-version 5 -Osize -target "$arch-apple-macosx13.0" -framework AppKit *.swift -o "$temp/$arch"
    bins+=("$temp/$arch")
done
xcrun lipo -create "${bins[@]}" -output "$contents/MacOS/Pathbar"
if [ -n "${DEVELOPER_ID:-}" ]; then
    codesign --force --options runtime --timestamp --sign "$DEVELOPER_ID" "$temp/Pathbar.app"
else
    codesign --force --sign - "$temp/Pathbar.app"
fi
codesign --verify --deep --strict "$temp/Pathbar.app"
if [ -e "$app" ]; then mv "$app" "$temp/previous.app"; fi
if ! mv "$temp/Pathbar.app" "$app"; then
    if [ -e "$temp/previous.app" ]; then mv "$temp/previous.app" "$app"; fi
    exit 1
fi
printf 'Built %s (%s)\n' "$app" "$archs"
