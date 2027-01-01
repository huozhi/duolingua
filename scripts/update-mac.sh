#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
dest="$HOME/Applications/tria.app"
id=app.duolingua.translator
model=Contents/Resources/hy-mt.gguf

if [ -e "$dest" ] || [ -L "$dest" ]; then
  if [ -L "$dest" ] || [ "$(plutil -extract CFBundleIdentifier raw "$dest/Contents/Info.plist")" != "$id" ]; then
    echo "Refusing to replace an unrelated app at $dest." >&2
    exit 1
  fi
fi
if [ -z "${HY_MT_MODEL:-}" ]; then
  for candidate in .desktop-build/hy-mt.gguf "$dest/$model" "dist-desktop/tria.app/$model"; do
    if [ -s "$candidate" ]; then
      export HY_MT_MODEL="$candidate"
      break
    fi
  done
fi
sh scripts/package-desktop.sh
sh scripts/test-desktop.sh

mkdir -p "$HOME/Applications"
stage=$(mktemp -d "$HOME/Applications/.tria-update-XXXXXXXX")
ditto dist-desktop/tria.app "$stage/tria.app"
codesign --verify --strict "$stage/tria.app"
if [ -n "${HY_MT_MODEL:-}" ]; then test -s "$stage/tria.app/$model"; fi

if pgrep -x tria >/dev/null; then
  osascript -e 'tell application id "app.duolingua.translator" to quit'
  for i in 1 2 3 4 5; do
    pgrep -x tria >/dev/null || break
    sleep 1
  done
  if pgrep -x tria >/dev/null; then echo "Quit Tria before updating." >&2; exit 1; fi
fi
if [ -d "$dest" ]; then mv "$dest" "$stage/previous.app"; fi
if ! mv "$stage/tria.app" "$dest" || ! open "$dest"; then
  if [ -d "$dest" ]; then mv "$dest" "$stage/failed.app"; fi
  if [ -d "$stage/previous.app" ]; then mv "$stage/previous.app" "$dest"; fi
  exit 1
fi
if [ -d "$stage/previous.app" ]; then rm -rf "$stage/previous.app"; fi
rmdir "$stage"
echo "Installed $dest"
