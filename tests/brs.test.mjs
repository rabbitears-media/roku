// Runs every tests/*_test.brs under the brs interpreter with the pure
// libraries in components/lib and source/registry.brs. brs exits 0 even on a runtime error and only
// abandons the sub that raised it, so a run passes only when it reaches the
// RAN line with no FAIL line and no located error on stderr.
import { describe, test } from "node:test";
import assert from "node:assert/strict";
import { execFile } from "node:child_process";
import { copyFileSync, cpSync, mkdirSync, readdirSync, readFileSync, writeFileSync } from "node:fs";
import { availableParallelism } from "node:os";
import { join } from "node:path";
import { promisify } from "node:util";

const run = promisify(execFile);

const root = new URL("..", import.meta.url).pathname;
const lib = [...readdirSync(join(root, "components/lib")).map((f) => join(root, "components/lib", f)), join(root, "source/registry.brs")];
const out = join(root, "build/tests");
mkdirSync(out, { recursive: true });
// pkg:/ is the working directory, which holds the changelog as the package does,
// the server's possessive cases and its recorded answers.
copyFileSync(join(root, "changelog-roku.json"), join(out, "changelog-roku.json"));
copyFileSync(join(root, "tests/possessive.json"), join(out, "possessive.json"));
cpSync(join(root, "tests/fixtures"), join(out, "fixtures"), { recursive: true });

// Each run writes only its own <file>_main.brs under build/tests.
describe("brs", { concurrency: availableParallelism() }, () => {
  for (const file of readdirSync(join(root, "tests")).filter((f) => f.endsWith("_test.brs"))) {
    test(file, async () => {
      const source = join(root, "tests", file);
      const names = [...readFileSync(source, "utf8").matchAll(/^sub (test\w+)\(\)/gim)].map((m) => m[1]);
      assert.ok(names.length, "no test subs");
      const main = join(out, file.replace(/\.brs$/, "_main.brs"));
      writeFileSync(
        main,
        "sub Main()\n" +
          names.map((n) => `    GetGlobalAA().test = "${n}"\n    ${n}()\n`).join("") +
          `    print "RAN ${names.length}"\nend sub\n`,
      );
      // brs exits 0 on a runtime error; a nonzero exit still has its output read below.
      const done = await run(join(root, "node_modules/.bin/brs"), [...lib, join(root, "tests/assert.brs"), source, main], {
        maxBuffer: 64 * 1024 * 1024,
        // brs loads every component under its working directory; this one has none.
        cwd: out,
        // Local times in the tests are New York's, whatever the machine's zone.
        env: { ...process.env, TZ: "America/New_York" },
      }).catch((e) => e);
      const text = done.stdout;
      const failures = text.split("\n").filter((l) => l.startsWith("FAIL"));
      assert.deepEqual(failures, [], text);
      // A runtime error names its file and position, as bif.brs(12,4-10).
      const errors = done.stderr.split("\n").filter((l) => /\.brs\(\d+,\d+/.test(l));
      assert.deepEqual(errors, [], done.stderr);
      assert.match(text, new RegExp(`^RAN ${names.length}$`, "m"), text);
    });
  }
});
