#!/bin/sh
# Install the latest duolingua release for the current macOS user.
set -eu

fail() { printf '%s\n' "$*" >&2; exit 1; }

download() {
  curl --proto '=https' --proto-redir '=https' -fsSL --retry 3 --connect-timeout 15 "$1" -o "$2"
}

install_duolingua() {
  [ "$(uname -s)" = Darwin ] && [ "$(sysctl -n hw.optional.arm64)" = 1 ] ||
    fail "duolingua requires an Apple silicon Mac."
  major=$(sw_vers -productVersion | cut -d. -f1)
  [ "$major" -ge 26 ] || fail "duolingua requires macOS 26 or later."

  releases=https://github.com/huozhi/duolingua/releases
  dest="$HOME/Applications/duolingua.app"
  work=$(mktemp -d "${TMPDIR:-/tmp}/duolingua-install-XXXXXXXX")
  mounted=no
  cleanup() {
    if [ "$mounted" = yes ]; then
      hdiutil detach "$work/volume" -quiet || return
    fi
    rm -rf "$work"
  }
  trap cleanup EXIT
  trap 'exit 1' HUP INT TERM

  download "$releases/latest/download/SHA256SUMS.txt" "$work/sums"
  asset=$(awk '$2 ~ /^duolingua-v[0-9]+\.[0-9]+\.[0-9]+-macos-arm64\.dmg$/ {print $2; exit}' "$work/sums")
  [ -n "$asset" ] || fail "No Apple silicon disk image found in the release."
  tag=${asset#duolingua-}
  tag=${tag%-macos-arm64.dmg}
  expected=$(awk -v name="$asset" '$2 == name {print $1; exit}' "$work/sums")

  echo "Downloading duolingua ${tag}..."
  download "$releases/download/$tag/$asset" "$work/$asset"
  actual=$(shasum -a 256 "$work/$asset" | awk '{print $1}')
  [ -n "$actual" ] && [ "$actual" = "$expected" ] || fail "SHA-256 mismatch. Installation stopped."

  mkdir "$work/volume"
  hdiutil attach "$work/$asset" -readonly -nobrowse -mountpoint "$work/volume" -quiet
  mounted=yes
  app="$work/duolingua.app"
  ditto "$work/volume/duolingua.app" "$app"
  codesign --verify --strict --deep "$app"
  plist=Contents/Info.plist
  id=app.duolingua.translator
  [ "$(plutil -extract CFBundleIdentifier raw "$app/$plist")" = "$id" ] &&
    [ "$(plutil -extract CFBundleShortVersionString raw "$app/$plist")" = "${tag#v}" ] &&
    [ -s "$app/Contents/Resources/dictionary.sqlite" ] || fail "Unexpected app bundle."

  mkdir -p "$HOME/Applications"
  if [ -e "$dest" ] || [ -L "$dest" ]; then
    [ ! -L "$dest" ] && [ "$(plutil -extract CFBundleIdentifier raw "$dest/$plist")" = "$id" ] ||
      fail "Refusing to replace an unrelated file at $dest."
    if [ "$(plutil -extract CFBundleShortVersionString raw "$dest/$plist")" = "${tag#v}" ] &&
       codesign --verify --strict "$dest" 2>/dev/null; then
      echo "duolingua $tag is already installed at $dest."
      return
    fi
    if pgrep -x duolingua >/dev/null; then fail "Quit duolingua before updating."; fi
    backup=$(mktemp -d "$HOME/Applications/.duolingua-backup-XXXXXXXX")
    mv "$dest" "$backup/duolingua.app"
    if ! mv "$app" "$dest"; then
      mv "$backup/duolingua.app" "$dest"
      fail "Update failed. Restored the previous app."
    fi
    rm -rf "$backup"
  else
    mv "$app" "$dest"
  fi
  echo "Installed duolingua $tag at $dest."
}

install_duolingua
