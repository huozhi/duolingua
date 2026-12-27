import { DatabaseSync } from "node:sqlite";
import { readFileSync, renameSync } from "node:fs";
import { gunzipSync } from "node:zlib";
import { parseWordLine, parseFormLine, shardName, SHARD_COUNT } from "../src/lib/dict-format.ts";

const output = process.argv[2];
if (!output) throw new Error("Provide an output database path");
const temporary = output + "." + process.pid;
const db = new DatabaseSync(temporary);
db.exec(`
  PRAGMA journal_mode=OFF;
  PRAGMA synchronous=OFF;
  BEGIN;
  CREATE TABLE entry(id INTEGER PRIMARY KEY, lemma TEXT, pos TEXT, gender TEXT, en TEXT, es TEXT, zh TEXT);
  CREATE TABLE term(key TEXT, rank INTEGER, entry INTEGER, lang TEXT, label TEXT);
  CREATE TABLE form(key TEXT, entry INTEGER, label TEXT, readings TEXT);
`);
const entry = db.prepare("INSERT INTO entry VALUES(?,?,?,?,?,?,?)");
const term = db.prepare("INSERT INTO term VALUES(?,?,?,?,?)");
const form = db.prepare("INSERT INTO form VALUES(?,?,?,?)");
const ids = new Map();
function* lines(family) {
  for (let i = 0; i < SHARD_COUNT; i++) {
    const data = gunzipSync(readFileSync("data/dict/" + shardName(family, i)));
    for (const line of data.toString().split("\n")) if (line) yield line;
  }
}
function key(text) {
  return text.normalize().toLowerCase();
}
// Correct common missing senses and false friends in the truncated source glosses.
const corrections = new Map([
  ["gehen\tverb", ["go;walk;leave", "ir;caminar;retirarse", "去|qù;走|zǒu;前往|qiánwǎng"]],
  ["Film\tnoun", ["film;movie", "película;filme;capa", "电影|diànyǐng;胶卷|jiāojuǎn;薄膜|bómó"]],
  ["Bank\tnoun", ["bank;bench", "banco;escaño", "银行|yínháng;长椅|chángyǐ"]],
  ["Gift\tnoun", ["poison;toxin", "veneno;toxina", "毒药|dúyào;毒物|dúwù"]],
]);
let id = 0;
for (const line of lines("w")) {
  const fields = line.split("\t");
  const correction = corrections.get(fields.slice(0, 2).join("\t"));
  if (correction) fields.splice(3, 3, ...correction);
  const word = parseWordLine(fields.join("\t"));
  const { lemma, pos, glosses } = word;
  ids.set(lemma + "\t" + pos, ++id);
  entry.run(id, ...fields);
  // Prefer headwords, then earlier glosses and entries with wider coverage.
  const penalty = Object.values(glosses).filter(list => !list.length).length;
  term.run(key(lemma), penalty, id, "de", lemma);
  for (const lang of ["en", "es", "zh"]) {
    glosses[lang].forEach(({text, pinyin}, index) => {
      const rank = 3 + index * 4 + penalty;
      term.run(key(text), rank, id, lang, text);
      if (pinyin) {
        const plain = pinyin.normalize("NFD").replace(/[\p{M}\s]/gu, "");
        term.run(key(plain), rank + 20, id, "zh", text);
      }
    });
  }
}
for (const line of lines("f")) {
  const item = parseFormLine(line);
  for (const analysis of item.analyses) {
    const id = ids.get(analysis.lemma + "\t" + analysis.pos);
    if (!id) continue;
    const readings = analysis.readings.map(r => Object.values(r).join(" · "));
    form.run(key(item.form), id, item.form, readings.join("\n"));
  }
}
db.exec(`
  CREATE INDEX search ON term(key, rank);
  CREATE INDEX inflection ON form(key);
  CREATE INDEX paradigm ON form(entry);
  COMMIT;
`);
db.close();
renameSync(temporary, output);
console.log("Indexed", id, "entries");
