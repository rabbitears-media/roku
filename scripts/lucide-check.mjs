// Fails when source or components name a lucide-*.png that
// lucide-icons.json does not draw, or when the list is malformed or unsorted;
// with --unused, also when a listed icon is named nowhere. lucide.mjs draws
// every listed icon at each build, so the images cannot go stale.
import { readFileSync, readdirSync } from "node:fs";
import { join } from "node:path";
import { readList } from "./lucide-list.mjs";

const unused = process.argv.includes("--unused");
const root = process.argv.slice(2).find((a) => a !== "--unused") ?? new URL("..", import.meta.url).pathname;
const drawn = new Set(readList(join(root, "scripts/lucide-icons.json")).icons.map((i) => i.stem));
const used = new Set();
const errors = [];
for (const dir of ["source", "components"])
  for (const file of readdirSync(join(root, dir), { recursive: true }).filter((f) => /\.(brs|xml)$/.test(f)))
    for (const [, stem] of readFileSync(join(root, dir, file), "utf8").matchAll(/(lucide-[a-z0-9-]+)\.png/g)) {
      used.add(stem);
      if (!drawn.has(stem)) errors.push(`${dir}/${file}: ${stem}.png is not in scripts/lucide-icons.json`);
    }
if (unused) for (const stem of drawn) if (!used.has(stem)) errors.push(`scripts/lucide-icons.json: ${stem}.png is used nowhere`);
for (const e of errors) console.error(e);
process.exit(errors.length ? 1 : 0);
