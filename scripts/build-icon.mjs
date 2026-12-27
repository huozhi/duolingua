// Run `npm install --no-save --no-package-lock sharp@0.35.3` first.
import { readFileSync } from "node:fs";
import sharp from "sharp";

// Use the same SVG at favicon and Dock sizes.
const mark = readFileSync("public/icon.svg", "utf8").replace("<svg ", '<svg x="183" y="235" width="658" height="554" ');
const tile = Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024">
  <rect x="90" y="90" width="844" height="844" rx="190" fill="#ffffff"/>
  ${mark}
</svg>`);
await sharp(tile).png().toFile("macos/icon.png");
await sharp(tile).resize(180).png().toFile("icon.png");
await sharp(tile).flatten({ background: "white" }).png()
  .toFile("ios/assets.xcassets/app-icon.appiconset/icon.png");
