// assertEqual prints a FAIL line, which tests/brs.test.mjs reports, instead of
// passing two values that brs cannot serialize.
import { test } from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { mkdtempSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";

const root = new URL("..", import.meta.url).pathname;

function failures(body) {
  const dir = mkdtempSync(join(tmpdir(), "roku-assert-"));
  try {
    const main = join(dir, "main.brs");
    writeFileSync(main, `sub Main()\n    GetGlobalAA().test = "t"\n${body}\nend sub\n`);
    const run = spawnSync(join(root, "node_modules/.bin/brs"), [join(root, "tests/assert.brs"), main], { cwd: dir, encoding: "utf8", timeout: 60000 });
    return run.stdout.split("\n").filter((l) => l.startsWith("FAIL"));
  } finally {
    rmSync(dir, { recursive: true, force: true });
  }
}

const date = (s) => `d${s} = CreateObject("roDateTime")\n    d${s}.FromSeconds(${s})`;

test("assertEqual fails on values it cannot serialize, equal or not", () => {
  assert.equal(failures(`${date(100)}\n    ${date(999999)}\n    assertEqual(d100, d999999, "dates")`).length, 1);
  assert.equal(failures(`${date(100)}\n    assertEqual({ a: d100 }, { a: d100 }, "nested")`).length, 1);
});

test("assertEqual passes serializable values and fails unequal ones", () => {
  assert.deepEqual(failures(`assertEqual({ a: [1, "x", invalid] }, { a: [1, "x", invalid] })\n    assertEqual("", "")`), []);
  assert.equal(failures(`assertEqual(1, 2)`).length, 1);
});
