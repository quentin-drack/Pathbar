#!/bin/bash
set -eu
cd "$(dirname "$0")"
swift Tests/CheckTranslations.swift
tmp=$(mktemp -d /private/tmp/Pathbar.XXXXXX)
trap 'rm -rf "$tmp"' EXIT
app="$tmp/Pathbar.app/Contents"
mkdir -p "$app/MacOS" "$app/Resources"
cp Info.plist "$app/"
plutil -replace CFBundleIdentifier -string com.quentindrack.pathbar.tests "$app/Info.plist"
plutil -remove NSServices "$app/Info.plist"
plutil -remove CFBundleDocumentTypes "$app/Info.plist"
cp -R Resources/*.lproj "$app/Resources/"
swiftc -D SMOKE -swift-version 5 -framework AppKit *.swift Tests/Smoke.swift -o "$app/MacOS/Pathbar"
(
    cd "$tmp"
    mkdir -p fixture/Projets/{Applications,Design,Documents,"Dossier partagé",Illustrations,Photos,Séquences}
    (cd fixture/Projets
     touch .hidden "Documents/Test été.txt"
     for name in "Budget.xlsx" "Cahier des charges.docx" "Maquette du site.pdf" "Notes de réunion.txt" "Plan de tournage.pdf" "Présentation.key" "Scénario.pages"; do
        mkfile -n "$((1+RANDOM%1800))k" "$name"
     done)
    if [ -n "${CHECK_LOCALES:-}" ]; then
        for language in en fr de es it pt ja zh-Hans; do
            CHECK_LANGUAGE="$language" "$app/MacOS/Pathbar" -AppleLanguages "($language)"
        done
        CHECK_LANGUAGE=es "$app/MacOS/Pathbar" -AppleLanguages '(sv,es-MX,en)'
        CHECK_LANGUAGE=en "$app/MacOS/Pathbar" -AppleLanguages '(sv)'
        if [ -d "$CHECK_LOCALES" ]; then cp language-*.png "$CHECK_LOCALES/"; fi
    fi
    "$app/MacOS/Pathbar" -AppleLanguages "(${TEST_LANG:-fr})"
)
if [ -n "${1:-}" ]; then cp "$tmp/preview.png" "$1"; fi
if [ -n "${2:-}" ]; then cp "$tmp/split.png" "$2"; fi
if [ -n "${3:-}" ]; then cp "$tmp/grid.png" "$3"; fi
if [ "${SPEED:-0}" = "1" ]; then
    swiftc -Osize Files.swift Localization.swift Tests/Speed.swift -o "$tmp/speed"
    "$tmp/speed"
fi
