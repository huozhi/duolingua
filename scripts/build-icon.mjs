import { readFileSync } from "node:fs";
import { createRequire } from "node:module";

// Use the same SVG at favicon and Dock sizes. Sharp is Next's image dependency.
const sharp = createRequire(import.meta.resolve("next/package.json"))("sharp");
const mark = readFileSync("public/icon.svg", "utf8").replace("<svg ", '<svg x="183" y="235" width="658" height="554" ');
const tile = Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024">
  <rect x="90" y="90" width="844" height="844" rx="190" fill="#ffffff"/>
  ${mark}
</svg>`);
await sharp(tile).png().toFile("native-shell/assets/icon.png");
await sharp(tile).resize(180).png().toFile("src/app/icon.png");
