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
// Where an open shape starts.
const start = (el) => {
  const attr = (n) => Number(new RegExp(`\\s${n}="([^"]*)"`).exec(el)?.[1]);
  if (/^<line\b/.test(el)) return [attr("x1"), attr("y1")];
  const [x, y] = (/\s(?:d|points)="([^"]*)"/.exec(el)[1].match(/-?\d*\.?\d+/g) ?? []).map(Number);
  return [x, y];
};
// Whether a point lies inside a circle, ellipse or rect.
const holds = (el, [x, y]) => {
  const attr = (n, d) => Number(new RegExp(`\\s${n}="([^"]*)"`).exec(el)?.[1] ?? d);
  if (/^<(circle|ellipse)\b/.test(el)) {
    const [rx, ry] = [attr("rx", attr("r", 0)), attr("ry", attr("r", 0))];
    return ((x - attr("cx")) / rx) ** 2 + ((y - attr("cy")) / ry) ** 2 < 1;
  }
  if (/^<rect\b/.test(el)) return x > attr("x", 0) && x < attr("x", 0) + attr("width") && y > attr("y", 0) && y < attr("y", 0) + attr("height");
  return false;
};
const encloses = (a, b) => a.x0 < b.x0 && a.y0 < b.y0 && a.x1 > b.x1 && a.y1 > b.y1;

// The icon's SVG in white. Filled paints each closed shape with the stroke's
// color, keeping the stroke so corners stay round; open shapes (a padlock's
// shackle, skip-forward's bar) stay strokes, and so does a closed shape that
// holds another, as contrast's ring around its half disc. An open shape
// starting inside a filled one is cut out of its fill, as square-check's tick.
// Mirrored flips the icon about x=12.
// Wedge lays over the icon's first circle a filled wedge of the share a watch
// step of wedge leaves: the circle cleared clockwise from 12 o'clock through
// wedge percent of a turn.
function lucideSvg(name, { filled = false, mirrored = false, wedge } = {}) {
  const svg = readFileSync(require.resolve(`lucide-static/icons/${name}.svg`), "utf8");
  const [, open, inner] = /(<svg[^>]*>)([\s\S]*)<\/svg>/.exec(svg);
  let body = inner;
  if (filled) {
    const shapes = body.match(SHAPE).filter(closed);
    const boxes = new Map(shapes.map((el) => [el, box(el)]));
    const solid = shapes.filter((el) => ![...boxes].some(([other, b]) => other !== el && encloses(boxes.get(el), b)));
    const opens = body.match(SHAPE).filter((el) => !closed(el));
    solid.forEach((el, n) => {
      const holes = opens.filter((o) => holds(el, start(o)));
      let fill = el.replace(/^<(\w+)/, '<$1 fill="currentColor"');
      if (holes.length) {
        for (const o of holes) body = body.replace(o, "");
        const knock = holes.map((o) => o.replace(/^<(\w+)/, '<$1 stroke="black"')).join("");
        fill = `<mask id="cut${n}" maskUnits="userSpaceOnUse" x="0" y="0" width="24" height="24"><rect width="24" height="24" fill="white" stroke="none"/>${knock}</mask>${fill.replace(/^<(\w+)/, `<$1 mask="url(#cut${n})"`)}`;
      }
      body = body.replace(el, fill);
    });
  }
  if (mirrored) body = `<g transform="translate(24 0) scale(-1 1)">${body}</g>`;
  if (wedge !== undefined) body += wedgeOf(name, wedge, inner.match(SHAPE)?.find((el) => /^<circle\b/.test(el)));
  return `${open}${body}</svg>`.replaceAll("currentColor", "#ffffff");
}

const coord = (n) => String(Number(n.toFixed(3)));

function wedgeOf(name, step, circle) {
  if (!circle) throw new Error(`${name}: a wedge needs a circle to lie over`);
  const attr = (n) => Number(new RegExp(`\\s${n}="([^"]*)"`).exec(circle)[1]);
  const [cx, cy, r] = [attr("cx"), attr("cy"), attr("r")];
  const a = (2 * Math.PI * step) / 100;
  const large = step < 50 ? 1 : 0;
  return `<path fill="currentColor" d="M${cx} ${cy} L${coord(cx + r * Math.sin(a))} ${coord(cy - r * Math.cos(a))} A${r} ${r} 0 ${large} 1 ${cx} ${cy - r} Z"/>`;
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
