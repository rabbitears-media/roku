// Rasterizes the Lucide icons in lucide-icons.json as lucide-<name>.png:
// white on clear, square at the entry's size, for Posters to tint with
// blendColor.
import { readFileSync, writeFileSync, mkdirSync } from "node:fs";
import { createRequire } from "node:module";
import { join } from "node:path";
import { Resvg } from "@resvg/resvg-js";
import { readList } from "./lucide-list.mjs";

const require = createRequire(import.meta.url);
const SVG = (inner) => `<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24">${inner}</svg>`;
const SHAPE = /<(rect|circle|ellipse|polygon|path|line|polyline)\b[^>]*?\/>/g;

// A path is closed when every subpath ends in z.
const closed = (el) => {
  const tag = /^<(\w+)/.exec(el)[1];
  if (tag === "path") return (/\sd="([^"]*)"/.exec(el)[1].match(/[Mm][^Mm]*/g) ?? []).every((sub) => /[Zz]\s*$/.test(sub));
  return ["rect", "circle", "ellipse", "polygon"].includes(tag);
};

const box = (el) => {
  const b = new Resvg(SVG(el)).getBBox();
  return { x0: b.x, y0: b.y, x1: b.x + b.width, y1: b.y + b.height };
};
const encloses = (a, b) => a.x0 < b.x0 && a.y0 < b.y0 && a.x1 > b.x1 && a.y1 > b.y1;

// The icon's SVG in white. Filled paints each closed shape with the stroke's
// color, keeping the stroke so corners stay round; open shapes (a padlock's
// shackle, skip-forward's bar) stay strokes, and so does a closed shape that
// holds another, as contrast's ring around its half disc. Mirrored flips the
// icon about x=12.
function lucideSvg(name, { filled = false, mirrored = false } = {}) {
  const svg = readFileSync(require.resolve(`lucide-static/icons/${name}.svg`), "utf8");
  const [, open, inner] = /(<svg[^>]*>)([\s\S]*)<\/svg>/.exec(svg);
  let body = inner;
  if (filled) {
    const shapes = body.match(SHAPE).filter(closed);
    const boxes = new Map(shapes.map((el) => [el, box(el)]));
    for (const el of shapes)
      if (![...boxes].some(([other, b]) => other !== el && encloses(boxes.get(el), b))) body = body.replace(el, el.replace(/^<(\w+)/, '<$1 fill="currentColor"'));
  }
  if (mirrored) body = `<g transform="translate(24 0) scale(-1 1)">${body}</g>`;
  return `${open}${body}</svg>`.replaceAll("currentColor", "#ffffff");
}

const out = process.argv[2];
if (!out) {
  console.error("usage: node lucide.mjs <out dir> [icons list]");
  process.exit(64);
}
const list = readList(process.argv[3] ?? new URL("lucide-icons.json", import.meta.url).pathname);
const installed = require("lucide-static/package.json").version;
if (installed !== list.version) {
  console.error(`lucide-icons.json pins lucide-static ${list.version}, but ${installed} is installed`);
  process.exit(1);
}
mkdirSync(out, { recursive: true });
for (const i of list.icons) {
  const png = new Resvg(lucideSvg(i.name, i), { fitTo: { mode: "width", value: i.size }, font: { loadSystemFonts: false } }).render().asPng();
  writeFileSync(join(out, `${i.stem}.png`), png);
}
