// Helpers the source-structure tests share.
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { join } from "node:path";

// The text of the sub or function name in a BrightScript source, "" for none.
export const body = (source, name) => new RegExp(`^(?:sub|function) ${name}\\(.*?^end (?:sub|function)`, "ms").exec(source)?.[0] ?? "";

const root = new URL("..", import.meta.url).pathname;

// A file's text, from its path relative to tests/ (read) or to the project (readRoot).
export const read = (p) => readFileSync(new URL(p, import.meta.url), "utf8");
export const readRoot = (p) => readFileSync(join(root, p), "utf8");

// a is in text before the first b.
export function before(text, a, b) {
  const i = text.search(a);
  const j = text.search(b);
  assert.ok(i >= 0 && j >= 0 && i < j, `${a} before ${b}`);
}
