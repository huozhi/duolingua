#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
mkdir -p .desktop-build/modules dist-desktop
stage=$(mktemp -d "${TMPDIR:-/tmp}/duolingua-XXXXXXXX")
app="$stage/duolingua.app"
dest=dist-desktop/duolingua.app
resources="$app/Contents/Resources"
mkdir -p "$resources" "$app/Contents/MacOS"

db=.desktop-build/dictionary.sqlite
if [ ! -f "$db" ] || find data/dict scripts/build-sqlite.mjs src/lib/dict-format.ts -newer "$db" -print -quit | grep -q .; then
  node scripts/build-sqlite.mjs "$db"
fi
cp "$db" "$resources/dictionary.sqlite"
node --input-type=module > "$resources/credits.txt" <<'JS'
import manifest from "./data/dict/manifest.json" with { type: "json" };
console.log("Adapted by duolingua. Indexed forms, reverse glosses, pinyin and editorial corrections. Dictionary data distributed under CC BY-SA 4.0.\n");
for (const s of manifest.sources) console.log([s.title, s.attribution, s.use, s.url, s.license, s.licenseUrl, ""].join("\n"));
JS

icons="$stage/app.iconset"
mkdir "$icons"
for size in 16 32 128 256 512; do
  for scale in 1 2; do
    suffix=""
    if [ "$scale" = 2 ]; then suffix="@2x"; fi
    sips -Z "$((size * scale))" native-shell/assets/icon.png --out "$icons/icon_${size}x${size}$suffix.png" >/dev/null
  done
done
iconutil -c icns "$icons" -o "$resources/app.icns"
version=$(node -p "require('./package.json').version")
cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>duolingua</string>
<key>CFBundleIdentifier</key><string>app.duolingua.translator</string>
<key>CFBundleName</key><string>duolingua</string>
<key>CFBundleIconFile</key><string>app</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>$version</string>
<key>CFBundleVersion</key><string>$version</string>
<key>LSMinimumSystemVersion</key><string>26.0</string>
<key>NSPrincipalClass</key><string>NSApplication</string>
</dict></plist>
PLIST
swiftc -target arm64-apple-macosx26.0 -O -module-cache-path .desktop-build/modules macos/*.swift -o "$app/Contents/MacOS/duolingua"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
if [ -d "$dest" ]; then mv "$dest" "$stage/previous.app"; fi
mv "$app" "$dest"
echo "Built $dest"
