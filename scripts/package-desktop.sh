#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
mkdir -p .desktop-build/modules dist-desktop
stage=$(mktemp -d "${TMPDIR:-/tmp}/tria-XXXXXXXX")
app="$stage/tria.app"
dest=dist-desktop/tria.app
resources="$app/Contents/Resources"
mkdir -p "$resources" "$app/Contents/MacOS"

sh scripts/prepare-dictionary.sh
cp .desktop-build/dictionary.sqlite "$resources/dictionary.sqlite"
cp .desktop-build/credits.txt "$resources/credits.txt"

icons="$stage/app.iconset"
mkdir "$icons"
for size in 16 32 128 256 512; do
  for scale in 1 2; do
    suffix=""
    if [ "$scale" = 2 ]; then suffix="@2x"; fi
    sips -Z "$((size * scale))" macos/icon.png --out "$icons/icon_${size}x${size}$suffix.png" >/dev/null
  done
done
iconutil -c icns "$icons" -o "$resources/app.icns"
version=$(node -p "require('./package.json').version")
cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>tria</string>
<key>CFBundleIdentifier</key><string>app.duolingua.translator</string>
<key>CFBundleName</key><string>Tria</string>
<key>CFBundleDisplayName</key><string>Tria</string>
<key>CFBundleIconFile</key><string>app</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>$version</string>
<key>CFBundleVersion</key><string>$version</string>
<key>LSMinimumSystemVersion</key><string>26.0</string>
<key>NSPrincipalClass</key><string>NSApplication</string>
</dict></plist>
PLIST
set --
if [ -n "${HY_MT_MODEL:-}" ]; then
  cp "$HY_MT_MODEL" "$resources/hy-mt.gguf"
  llama=$(brew --prefix llama.cpp)
  ggml=$(brew --prefix ggml)
  set -- -D HY_MT -import-objc-header "$llama/include/llama.h" -I "$ggml/include" -L "$llama/lib" -lllama
fi
swiftc "$@" -target arm64-apple-macosx26.0 -O -module-cache-path .desktop-build/modules macos/*.swift -o "$app/Contents/MacOS/tria"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
if [ -d "$dest" ]; then mv "$dest" "$stage/previous.app"; fi
mv "$app" "$dest"
echo "Built $dest"
