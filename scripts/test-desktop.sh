#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
app=dist-desktop/duolingua.app
codesign --verify --strict "$app"
test ! -d "$app/Contents/Resources/server"
test ! -d "$app/Contents/Resources/models"
mkdir -p .desktop-build/modules
swiftc -target arm64-apple-macosx26.0 -O -module-cache-path .desktop-build/modules \
  macos/lexicon.swift macos/reader.swift scripts/test-desktop.swift -o .desktop-build/test-desktop
.desktop-build/test-desktop "$app/Contents/Resources/dictionary.sqlite"
