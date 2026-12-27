#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
mkdir -p .desktop-build
db=.desktop-build/dictionary.sqlite
if [ ! -f "$db" ] || find data/dict scripts/build-sqlite.mjs src/lib/dict-format.ts src/lib/dict-types.ts -newer "$db" -print -quit | grep -q .; then
  node scripts/build-sqlite.mjs "$db"
fi
