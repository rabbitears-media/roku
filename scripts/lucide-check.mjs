// Fails when source or components name a lucide-<name>.png that
// lucide-icons.json does not list; with --unused, also when a listed icon
// is named nowhere. lucide.mjs draws every listed icon at each build, so
// the images cannot go stale.
import { readFileSync, readdirSync } from "node:fs";
import { join } from "node:path";

const unused = process.argv.includes("--unused");
const root = process.argv.slice(2).find((a) => a !== "--unused") ?? new URL("..", import.meta.url).pathname;
const listed = new Set(JSON.parse(readFileSync(join(root, "scripts/lucide-icons.json"), "utf8")).icons);
const used = new Set();
const errors = [];
for (const dir of ["source", "components"])
  for (const file of readdirSync(join(root, dir), { recursive: true }).filter((f) => /\.(brs|xml)$/.test(f)))
    for (const [, name] of readFileSync(join(root, dir, file), "utf8").matchAll(/lucide-([a-z0-9-]+)\.png/g)) {
      used.add(name);
      if (!listed.has(name)) errors.push(`${dir}/${file}: lucide-${name}.png is not in scripts/lucide-icons.json`);
    }
if (unused) for (const name of listed) if (!used.has(name)) errors.push(`scripts/lucide-icons.json: ${name} is used nowhere`);
for (const e of errors) console.error(e);
process.exit(errors.length ? 1 : 0);
