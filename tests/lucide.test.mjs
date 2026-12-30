import { after, test } from "node:test";
import assert from "node:assert/strict";
import { execFileSync, spawnSync } from "node:child_process";
import { mkdirSync, mkdtempSync, readFileSync, readdirSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { inflateSync } from "node:zlib";
import { readList } from "../scripts/lucide-list.mjs";

const root = new URL("..", import.meta.url).pathname;
const { version: "1.95.0", icons } = readList(join(root, "scripts/lucide-icons.json"));
const dirs = [];
after(() => dirs.forEach((d) => rmSync(d, { recursive: true, force: true })));
const tmp = (prefix) => dirs[dirs.push(mkdtempSync(join(tmpdir(), prefix))) - 1];

// 8-bit RGBA pixels of a non-interlaced PNG, any row filter.
function decode(file) {
  const b = readFileSync(file);
  const [w, h] = [b.readUInt32BE(16), b.readUInt32BE(20)];
  assert.deepEqual([b[24], b[25], b[28]], [8, 6, 0], "8-bit RGBA, not interlaced");
  const idat = [];
  for (let at = 8; at < b.length; at += 12 + b.readUInt32BE(at))
    if (b.toString("latin1", at + 4, at + 8) === "IDAT") idat.push(b.subarray(at + 8, at + 8 + b.readUInt32BE(at)));
  const raw = inflateSync(Buffer.concat(idat));
  const stride = w * 4;
  const px = Buffer.alloc(stride * h);
  for (let y = 0; y < h; y++) {
    const kind = raw[y * (stride + 1)];
    for (let i = 0; i < stride; i++) {
      const a = i >= 4 ? px[y * stride + i - 4] : 0;
      const up = y ? px[(y - 1) * stride + i] : 0;
      const c = y && i >= 4 ? px[(y - 1) * stride + i - 4] : 0;
      const p = a + up - c;
      const paeth = Math.abs(p - a) <= Math.abs(p - up) && Math.abs(p - a) <= Math.abs(p - c) ? a : Math.abs(p - up) <= Math.abs(p - c) ? up : c;
      const pred = [0, a, up, (a + up) >> 1, paeth][kind];
      px[y * stride + i] = (raw[y * (stride + 1) + 1 + i] + pred) & 0xff;
    }
  }
  return { w, h, px };
}

// Draws a list of entries and returns decode()d images by file stem.
function draw(...entries) {
  const dir = tmp("roku-lucide-draw-");
  writeFileSync(join(dir, "list.json"), JSON.stringify({ version: "1.95.0", icons: entries }));
  execFileSync("node", [join(root, "scripts/lucide.mjs"), join(dir, "out"), join(dir, "list.json")], { stdio: "pipe" });
  return Object.fromEntries(readdirSync(join(dir, "out")).map((f) => [f.replace(/\.png$/, ""), decode(join(dir, "out", f))]));
}
// Whether the pixel at a point of the 24-unit grid is drawn.
const at = ({ w, px }, x, y) => px[(Math.floor((y * w) / 24) * w + Math.floor((x * w) / 24)) * 4 + 3] > 200;

test("every listed Lucide icon is drawn at its size, white on clear", () => {
  const out = tmp("roku-lucide-");
  execFileSync("node", [join(root, "scripts/lucide.mjs"), out]);
  for (const { stem, size } of icons) {
    const { w, h, px } = decode(join(out, `${stem}.png`));
    assert.deepEqual([w, h], [size, size], stem);
    let drawn = 0;
    for (let i = 0; i < px.length; i += 4)
      if (px[i + 3]) {
        drawn++;
        assert.deepEqual([...px.subarray(i, i + 3)], [255, 255, 255], `${stem} is white where drawn`);
      }
    assert.ok(drawn > 50, `${stem} has a glyph`);
  }
});

test("a filled icon fills its closed shapes and leaves its open shapes as strokes", () => {
  const { "lucide-play": outline, "lucide-play-filled": play, "lucide-lock-open": open, "lucide-lock-open-filled": lock } = draw("lock-open", "lock-open:filled", "play", "play:filled");
  assert.ok(!at(outline, 11, 12), "the outline's inside is clear");
  assert.ok(at(play, 11, 12), "the triangle is solid");
  assert.ok(!at(open, 12, 17) && at(lock, 12, 17), "the padlock's body fills");
  assert.ok(!at(lock, 12, 5), "the open shackle does not fill its arc");
});

test("a filled icon holding another closed shape fills only the inner one", () => {
  const { "lucide-contrast-filled": half } = draw("contrast:filled");
  assert.ok(at(half, 15, 12), "the half disc is solid");
  assert.ok(!at(half, 9, 12), "the ring around it is not");
});

test("a filled icon cuts an open shape lying inside a filled one out of the fill", () => {
  const { "lucide-square-check-filled": box, "lucide-square-check": outline } = draw("square-check", "square-check:filled");
  assert.ok(at(box, 5, 5), "the box is solid");
  assert.ok(!at(box, 13, 11.8), "the tick is cut out of it");
  assert.ok(at(outline, 13, 11.8), "the outline form still strokes its tick");
});

test("a mirrored icon is flipped about the middle", () => {
  const { "lucide-contrast-filled-mirrored": left } = draw("contrast:filled:mirrored");
  assert.ok(at(left, 9, 12), "the left half is solid");
  assert.ok(!at(left, 15, 12), "the right half is clear");
});

test("a wedge fills what its step leaves of the ring, cleared clockwise from 12 o'clock", () => {
  const { "lucide-circle-wedge-25": quarter, "lucide-circle-wedge-75": most } = draw("circle:wedge-25", "circle:wedge-75");
  for (const icon of [quarter, most]) assert.ok(at(icon, 12, 2.2) && at(icon, 21.8, 12), "the ring is drawn");
  assert.ok(!at(quarter, 15, 8), "a quarter watched clears the top right");
  assert.ok(at(quarter, 15, 16) && at(quarter, 8, 16) && at(quarter, 8, 8), "and fills the rest");
  assert.ok(at(most, 8, 8), "three quarters watched leaves the top left");
  assert.ok(!at(most, 15, 8) && !at(most, 15, 16) && !at(most, 8, 16), "and clears the rest");
});

test("a wedge is 1 to 99, over an icon with a circle", () => {
  for (const entry of ["circle:wedge-0", "circle:wedge-100"]) assert.throws(() => draw(entry), /a wedge is 1 to 99/, entry);
  assert.throws(() => draw("square:wedge-50"), /a wedge needs a circle/);
});

test("an icon drawn at one size has a plain file name, and at several carries the size", () => {
  const one = draw("chevron-down@44", "play");
  assert.deepEqual([one["lucide-chevron-down"].w, one["lucide-play"].w], [44, 52]);
  const two = draw("circle@28", "circle@52");
  assert.deepEqual(Object.keys(two).sort(), ["lucide-circle-28", "lucide-circle-52"]);
  assert.deepEqual([two["lucide-circle-28"].w, two["lucide-circle-52"].w], [28, 52]);
});

test("lucide-check fails on an unlisted icon, and on an unused one only when asked", () => {
  const dir = tmp("roku-lucide-check-");
  mkdirSync(join(dir, "scripts"));
  mkdirSync(join(dir, "source"));
  mkdirSync(join(dir, "components/widgets"), { recursive: true });
  writeFileSync(join(dir, "scripts/lucide-icons.json"), JSON.stringify({ version: "1.95.0", icons: ["chevron-down@44", "circle@28", "circle@52", "play:filled"] }));
  const check = (...args) => spawnSync("node", [join(root, "scripts/lucide-check.mjs"), ...args, dir], { encoding: "utf8" });
  writeFileSync(join(dir, "components/widgets/Row.brs"), `uiImage(m.top, "lucide-play-filled.png", 0, 0, 52, 52)\nuiImage(m.top, "lucide-circle-28.png", 0, 0, 28, 28)\n`);
  assert.equal(check().status, 0, "a listed icon passes");
  const unused = check("--unused");
  assert.equal(unused.status, 1, "the other listed icons are unused");
  assert.match(unused.stderr, /lucide-chevron-down\.png is used nowhere/);
  assert.match(unused.stderr, /lucide-circle-52\.png is used nowhere/);
  writeFileSync(join(dir, "components/widgets/Row.xml"), `<Poster uri="pkg:/images/lucide-not-listed.png" />\n`);
  const r = check();
  assert.equal(r.status, 1);
  assert.match(r.stderr, /components\/widgets\/Row\.xml: lucide-not-listed\.png is not in/);
  writeFileSync(join(dir, "components/widgets/Row.xml"), `<Poster uri="pkg:/images/lucide-circle.png" />\n`);
  assert.match(check().stderr, /lucide-circle\.png is not in/, "an icon drawn at several sizes has no plain file");
});

test("lucide-check rejects an unsorted or malformed list", () => {
  const dir = tmp("roku-lucide-list-");
  mkdirSync(join(dir, "scripts"));
  mkdirSync(join(dir, "source"));
  mkdirSync(join(dir, "components"));
  for (const icons of [["play", "check"], ["Play"]]) {
    writeFileSync(join(dir, "scripts/lucide-icons.json"), JSON.stringify({ version: "1.95.0", icons }));
    assert.notEqual(spawnSync("node", [join(root, "scripts/lucide-check.mjs"), dir], { encoding: "utf8" }).status, 0, icons.join());
  }
});
