// A name's possessive is formed only by possessive(), in
// components/lib/possessive.brs; possessive_test.brs pins it to the server's
// cases.
import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { brsFiles } from "./helpers.mjs";

const root = new URL("..", import.meta.url).pathname;

test("no source appends 's to a value itself", () => {
  const sources = brsFiles("components", "source");
  assert.ok(sources.includes("components/lib/possessive.brs"), "the scan found no sources");
  const naive = sources
    .filter((f) => f !== "components/lib/possessive.brs")
    .flatMap((f) =>
      readFileSync(join(root, f), "utf8")
        .split("\n")
        .map((line, i) => [`${f}:${i + 1}`, line])
        .filter(([, line]) => /\+\s*"['’]s\b/.test(line)),
    );
  assert.deepEqual(naive, [], "use possessive(name)");
});
