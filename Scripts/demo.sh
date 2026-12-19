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
swiftc -D SMOKE -swift-version 5 -framework AppKit *.swift Tests/Demo.swift Tests/DemoFrames.swift -o "$app/MacOS/Pathbar"
hdiutil create -quiet -size 80m -fs APFS -volname Fieldwork "$tmp/demo.dmg"
hdiutil attach -quiet -nobrowse -mountpoint "$mount" "$tmp/demo.dmg"
trap 'hdiutil detach -quiet "$mount" && rm -rf "$tmp"' EXIT
cd "$tmp"
mkdir -p "$mount/Studio/"{Archive,Audio,Boards,"Color studies",Footage,"Project files",Stills} "$mount/Delivery/"{Audio,Exports,Masters,Subtitles}
for f in "Location notes.md" "Production schedule.csv" "Release notes.txt" "Shot list.csv" "Travel plans.txt"; do
    printf "North Coast\n%s\n" "$f" > "$mount/Studio/$f"
done
for f in "Boards/Cove map.pdf" "Boards/Sketches.txt" "Boards/Storyboard.pdf" "Audio/Cove mix.wav" "Stills/Cove sunrise.tif" "Footage/Cove aerial.mov" "Captions.srt"; do
    printf "North Coast\n%s\n" "$f" > "$mount/Studio/$f"
done
printf "Fieldwork\n" > "$mount/Delivery/Readme.md"
sips -s format png -Z 128 "$project/Pathbar.icns" --out icon.png >/dev/null
cp icon.png "$mount/Studio/Pathbar.png"
DEMO_MOUNT="$mount" "$app/MacOS/Pathbar" -AppleLanguages '(en)'
animate() {
    local name="$1" i
    shift
    for i in "$@"; do
        printf "file 'frame-%s.png'\nduration 2.0\n" "$i"
    done > frames.txt
    printf "file 'frame-%s.png'\n" "$i" >> frames.txt
    ffmpeg -v error -f concat -safe 0 -i frames.txt -filter_complex 'fps=5,split[a][b];[a]palettegen[p];[b][p]paletteuse=dither=bayer:bayer_scale=4' -t "$((2 * $#))" -loop 0 -y "$name.gif"
}
animate pathbar 1 2 3 4 6
animate search 8 9 10 11
# Keep EXIF and application-specific text out of the public stills.
mkdir public
for file in path.png split.png grid.png search.png social.png icon.png; do
    ffmpeg -v error -i "$file" -map_metadata -1 -frames:v 1 -c:v png -compression_level 9 "public/$file"
done
cp public/*.png pathbar.gif search.gif "$project/docs/media/"
