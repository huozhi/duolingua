import { readFile, writeFile } from "node:fs/promises";
import { resolve } from "node:path";

const requestedVersion = process.argv[2]?.replace(/^v/, "");

if (!requestedVersion || !/^\d+\.\d+\.\d+$/.test(requestedVersion)) {
  console.error("Usage: npm run version:bump <major.minor.patch>");
  process.exit(1);
}

const path = resolve(import.meta.dirname, "../package.json");
const data = JSON.parse(await readFile(path, "utf8"));
data.version = requestedVersion;
await writeFile(path, JSON.stringify(data, null, 2) + "\n");
console.log(`Duolingua version ${requestedVersion}.`);
