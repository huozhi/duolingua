#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
mkdir -p .desktop-build
db=.desktop-build/dictionary.sqlite
if [ ! -f "$db" ] || find data/dict scripts/build-sqlite.mjs src/lib/dict-format.ts src/lib/dict-types.ts -newer "$db" -print -quit | grep -q .; then
  node scripts/build-sqlite.mjs "$db"
fi

node --input-type=module > .desktop-build/credits.txt <<'JS'
import manifest from "./data/dict/manifest.json" with { type: "json" };
console.log("Adapted by duolingua. Indexed forms, reverse glosses, pinyin and editorial corrections. Dictionary data distributed under CC BY-SA 4.0.\n");
for (const s of manifest.sources) console.log([s.title, s.attribution, s.use, s.url, s.license, s.licenseUrl, ""].join("\n"));
JS
