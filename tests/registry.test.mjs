// The screenshot build keeps its own registry section, so the store
// channel's sign-in, which a sideloaded build shares, is never touched.
import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { brsFiles } from "./helpers.mjs";

const root = new URL("..", import.meta.url).pathname;
const sources = brsFiles("source", "components");

test("only registryOpen opens the section, and only through registrySection", () => {
  for (const file of sources.filter((f) => f !== "source/registry.brs")) {
    const text = readFileSync(join(root, file), "utf8");
    assert.doesNotMatch(text, /roRegistrySection/, file);
    for (const m of text.matchAll(/(?<![.\w])registry\.Delete\([^\n]*/g)) assert.match(m[0], /^registry\.Delete\(registrySection\(\)\)/, file);
    assert.doesNotMatch(text, /"RabbitEars/, file);
  }
  const registry = readFileSync(join(root, "source/registry.brs"), "utf8");
  assert.equal(registry.match(/roRegistrySection/g).length, 1);
  assert.match(registry, /^function registryOpen\(\) as object\n    return CreateObject\("roRegistrySection", registrySection\(\)\)\nend function$/m);
});

test("the section defaults to RabbitEars and follows the manifest's registry_section", () => {
  const text = readFileSync(join(root, "source/registry.brs"), "utf8");
  assert.match(text, /GetValue\("registry_section"\)/);
  assert.match(text, /return "RabbitEars"/);
});
