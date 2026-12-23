// Reads lucide-icons.json. An entry is `name`, then `:filled` and `:mirrored`
// in that order, then `@size` for a size other than DEFAULT_SIZE; the list
// stays sorted. An icon drawn at several sizes carries its size in every
// file name, and one drawn at a single size has none.
import { readFileSync } from "node:fs";

export const DEFAULT_SIZE = 52;

export function parseEntry(entry) {
  const m = /^([a-z0-9-]+)(:filled)?(:mirrored)?(?:@(\d+))?$/.exec(entry);
  if (!m) throw new Error(`lucide-icons.json: bad entry "${entry}"`);
  return { entry, name: m[1], filled: !!m[2], mirrored: !!m[3], size: m[4] ? Number(m[4]) : DEFAULT_SIZE };
}

export function readList(file) {
  const list = JSON.parse(readFileSync(file, "utf8"));
  const icons = list.icons.map(parseEntry);
  const sorted = [...list.icons].sort();
  if (list.icons.some((e, i) => e !== sorted[i])) throw new Error("lucide-icons.json: icons are not sorted");
  const stem = (i) => `lucide-${i.name}${i.filled ? "-filled" : ""}${i.mirrored ? "-mirrored" : ""}`;
  const sizes = Map.groupBy(icons, stem);
  for (const i of icons) i.stem = sizes.get(stem(i)).length > 1 ? `${stem(i)}-${i.size}` : stem(i);
  return { version: list.version, icons };
}
