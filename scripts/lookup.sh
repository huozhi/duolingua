#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
if [ "$#" -eq 0 ]; then
  echo "Usage: sh scripts/lookup.sh <word> [word…]" >&2
  exit 1
fi
sh scripts/prepare-dictionary.sh
bin=.desktop-build/lookup
if [ ! -x "$bin" ] || [ macos/lexicon.swift -nt "$bin" ] || [ scripts/lookup.swift -nt "$bin" ]; then
  mkdir -p .desktop-build/modules
  swiftc -module-cache-path .desktop-build/modules macos/lexicon.swift scripts/lookup.swift -o "$bin"
fi
exec "$bin" "$@"
