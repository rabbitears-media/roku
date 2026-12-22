// Rasterizes the Lucide icons in lucide-icons.json as lucide-<name>.png:
// white on clear at the 52-pixel size of images.mjs's icons, for Posters
// to tint with blendColor.
import { readFileSync, writeFileSync, mkdirSync } from "node:fs";
import { createRequire } from "node:module";
import { join } from "node:path";
import { Resvg } from "@resvg/resvg-js";

const require = createRequire(import.meta.url);
const list = JSON.parse(readFileSync(new URL("lucide-icons.json", import.meta.url), "utf8"));
const installed = require("lucide-static/package.json").version;
if (installed !== list.version) {
  console.error(`lucide-icons.json pins lucide-static ${list.version}, but ${installed} is installed`);
  process.exit(1);
}

const out = process.argv[2];
if (!out) {
  console.error("usage: node lucide.mjs <out dir>");
  process.exit(64);
}
mkdirSync(out, { recursive: true });
for (const name of list.icons) {
  const svg = readFileSync(require.resolve(`lucide-static/icons/${name}.svg`), "utf8").replaceAll("currentColor", "#ffffff");
  const png = new Resvg(svg, { fitTo: { mode: "width", value: 52 }, font: { loadSystemFonts: false } }).render().asPng();
  writeFileSync(join(out, `lucide-${name}.png`), png);
}
