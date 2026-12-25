// A name's possessive is formed only by possessive(), in
// components/lib/possessive.brs; possessive_test.brs pins it to the server's
// cases.
import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync, readdirSync } from "node:fs";
import { join } from "node:path";

const root = new URL("..", import.meta.url).pathname;

test("no source appends an apostrophe to a value itself", () => {
  const sources = ["components", "source"].flatMap((dir) =>
    readdirSync(join(root, dir), { recursive: true })
      .filter((f) => f.endsWith(".brs"))
      .map((f) => join(dir, f)),
  );
  assert.ok(sources.includes("components/lib/possessive.brs"), "the scan found no sources");
  const naive = sources
    .filter((f) => f !== "components/lib/possessive.brs")
    .flatMap((f) =>
      readFileSync(join(root, f), "utf8")
        .split("\n")
        .map((line, i) => [`${f}:${i + 1}`, line])
        .filter(([, line]) => /\+\s*"['’]/.test(line)),
    );
  assert.deepEqual(naive, [], "use possessive(name)");
});
