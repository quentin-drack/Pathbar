#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
project="$PWD"
tmp=$(mktemp -d)
mount=/Volumes/Fieldwork
[ ! -e "$mount" ] || { echo "Fieldwork volume already in use"; exit 1; }
app="$tmp/Pathbar.app/Contents"
mkdir -p "$app/MacOS" "$app/Resources" docs/media
cp Info.plist "$app/"
plutil -replace CFBundleIdentifier -string com.quentindrack.pathbar.demo "$app/Info.plist"
plutil -remove NSServices "$app/Info.plist"
plutil -remove CFBundleDocumentTypes "$app/Info.plist"
cp -R Resources/*.lproj "$app/Resources/"
swiftc -D SMOKE -swift-version 5 -framework AppKit *.swift Tests/Demo.swift -o "$app/MacOS/Pathbar"
hdiutil create -quiet -size 80m -fs APFS -volname Fieldwork "$tmp/demo.dmg"
hdiutil attach -quiet -nobrowse -mountpoint "$mount" "$tmp/demo.dmg"
trap 'hdiutil detach -quiet "$mount" && rm -rf "$tmp"' EXIT
cd "$tmp"
mkdir -p "$mount/Studio/"{Archive,Audio,Boards,"Color studies",Footage,"Project files",Stills} "$mount/Delivery/"{Audio,Exports,Masters,Subtitles}
for f in "Location notes.md" "Production schedule.csv" "Release notes.txt" "Shot list.csv" "Travel plans.txt"; do
    printf "North Coast\n%s\n" "$f" > "$mount/Studio/$f"
done
cp "$project/README.md" "$mount/Delivery/Readme.md"
cp "$project/Resources/en.lproj/Localizable.strings" "$mount/Studio/Captions.strings"
sips -s format png -Z 512 "$project/Pathbar.icns" --out "$mount/Studio/Pathbar.png" >/dev/null
DEMO_MOUNT="$mount" "$app/MacOS/Pathbar" -AppleLanguages '(en)'
cp path.png split.png grid.png "$project/docs/media/"
for i in 1 2 3 4 6; do
    printf "file 'frame-%s.png'\nduration 1.65\n" "$i"
done > frames.txt
printf "file 'frame-6.png'\n" >> frames.txt
ffmpeg -v error -f concat -safe 0 -i frames.txt -filter_complex 'fps=4,scale=1044:-1:flags=lanczos,split[a][b];[a]palettegen=stats_mode=diff[p];[b][p]paletteuse=dither=bayer:bayer_scale=3' -loop 0 -y "$project/docs/media/pathbar.gif"
