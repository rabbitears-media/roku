import { test } from "node:test";
import assert from "node:assert/strict";
import { execFileSync, spawnSync } from "node:child_process";
import { cpSync, mkdirSync, mkdtempSync, readFileSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { inflateSync } from "node:zlib";

const root = new URL("..", import.meta.url).pathname;
const { icons } = JSON.parse(readFileSync(join(root, "scripts/lucide-icons.json"), "utf8"));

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

test("every listed Lucide icon is drawn 52 pixels square, white on clear", () => {
  const out = mkdtempSync(join(tmpdir(), "roku-lucide-"));
  execFileSync("node", [join(root, "scripts/lucide.mjs"), out]);
  for (const name of icons) {
    const { w, h, px } = decode(join(out, `lucide-${name}.png`));
    assert.deepEqual([w, h], [52, 52], name);
    let drawn = 0;
    for (let i = 0; i < px.length; i += 4)
      if (px[i + 3]) {
        drawn++;
        assert.deepEqual([...px.subarray(i, i + 3)], [255, 255, 255], `${name} is white where drawn`);
      }
    assert.ok(drawn > 50, `${name} has a glyph`);
  }
});

test("lucide-check fails on an unlisted icon, and on an unused one only when asked", () => {
  const dir = mkdtempSync(join(tmpdir(), "roku-lucide-check-"));
  mkdirSync(join(dir, "scripts"));
  mkdirSync(join(dir, "source"));
  mkdirSync(join(dir, "components/widgets"), { recursive: true });
  cpSync(join(root, "scripts/lucide-icons.json"), join(dir, "scripts/lucide-icons.json"));
  const check = (...args) => spawnSync("node", [join(root, "scripts/lucide-check.mjs"), ...args, dir], { encoding: "utf8" });
  writeFileSync(join(dir, "components/widgets/Row.brs"), `uiImage(m.top, "lucide-${icons[0]}.png", 0, 0, 52, 52)\n`);
  assert.equal(check().status, 0, "a listed icon passes");
  assert.equal(check("--unused").status, 1, "the other listed icons are unused");
  writeFileSync(join(dir, "components/widgets/Row.xml"), `<Poster uri="pkg:/images/lucide-not-listed.png" />\n`);
  const r = check();
  assert.equal(r.status, 1);
  assert.match(r.stderr, /components\/widgets\/Row\.xml: lucide-not-listed\.png is not in/);
});
