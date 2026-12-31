// Helpers the source-structure tests share.
import assert from "node:assert/strict";
import { readdirSync, readFileSync, statSync } from "node:fs";
import { join } from "node:path";

// The text of the sub or function name in a BrightScript source, "" for none.
export const body = (source, name) => new RegExp(`^(?:sub|function) ${name}\\(.*?^end (?:sub|function)`, "ms").exec(source)?.[0] ?? "";

const root = new URL("..", import.meta.url).pathname;

// The paths under dir, at any depth, that end in ext.
export function files(dir, ext) {
  return readdirSync(dir).flatMap((f) => {
    const p = join(dir, f);
    if (statSync(p).isDirectory()) return files(p, ext);
    return f.endsWith(ext) ? [p] : [];
  });
}

// The .brs files under each of dirs, as paths relative to the project.
export const brsFiles = (...dirs) =>
  dirs.flatMap((dir) =>
    readdirSync(join(root, dir), { recursive: true })
      .filter((f) => f.endsWith(".brs"))
      .map((f) => join(dir, f)),
  );

// The info.version match of the OpenAPI spec's text, null for none.
export const specInfoVersion = (yaml) => /^info:[\s\S]*?^  version:\s*"?([^"\s]+)"?\s*$/m.exec(yaml);

// A file's text, from its path relative to tests/ (read) or to the project (readRoot).
export const read = (p) => readFileSync(new URL(p, import.meta.url), "utf8");
export const readRoot = (p) => readFileSync(join(root, p), "utf8");

// a is in text before the first b.
export function before(text, a, b) {
  const i = text.search(a);
  const j = text.search(b);
  assert.ok(i >= 0 && j >= 0 && i < j, `${a} before ${b}`);
}
