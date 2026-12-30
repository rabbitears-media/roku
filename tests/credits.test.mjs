// credits_test checks the rows and what creditsPackages accepts; these check
// the list the build writes is the one the app reads, and the view's wiring.
import { test } from "node:test";
import assert from "node:assert/strict";
import { mkdtempSync, readFileSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { execFileSync } from "node:child_process";
import { brsValues } from "./brs-eval.mjs";

const root = new URL("..", import.meta.url).pathname;
const readSource = (p) => readFileSync(new URL(p, import.meta.url), "utf8");
const body = (source, name) => new RegExp(`^(?:sub|function) ${name}\\(.*?^end (?:sub|function)`, "ms").exec(source)?.[0] ?? "";

test("the app reads every package the build writes, with its license text whole", () => {
  const dir = mkdtempSync(join(tmpdir(), "credits-"));
  try {
    execFileSync(process.execPath, [join(root, "scripts/open-source.mjs"), dir], { cwd: root });
    const text = readFileSync(join(dir, "open-source.json"), "utf8");
    const written = JSON.parse(text);
    assert.ok(written.length > 0 && written.some((p) => p.name === "Lucide"));
    // brs's FormatJson leaves a text's newlines unescaped, so each package comes back by its parts.
    const call = `creditsPackages("${text.replaceAll('"', '""')}")`;
    const exprs = { count: `${call}.Count()` };
    written.forEach((_, i) => {
      for (const key of ["name", "version", "license"]) exprs[`${key}${i}`] = `${call}[${i}].${key}`;
      exprs[`length${i}`] = `${call}[${i}].text.Len()`;
    });
    const got = brsValues(exprs);
    assert.equal(got.count, written.length);
    written.forEach((p, i) => assert.deepEqual([got[`name${i}`], got[`version${i}`], got[`license${i}`], got[`length${i}`]], [p.name, p.version, p.license, p.text.length]));
  } finally {
    rmSync(dir, { recursive: true, force: true });
  }
});

test("Credits loads the server's sources, shows the packages the package carries, and opens a license in place", () => {
  const view = readSource("../components/views/CreditsView.brs");
  assert.match(body(view, "init"), /m\.packages = creditsRead\(\)[\s\S]*?netDrawCall\("getCredits", \{\}, \{\}, "onCredits"\)/);
  assert.match(body(view, "onCredits"), /m\.sources = r\.data\.sources/);
  assert.match(body(view, "onChosen"), /row\.key = "package"[\s\S]*?showLicense\(m\.packages\[row\.index\]\)/);
  assert.match(body(view, "onKeyEvent"), /key = "back"[\s\S]*?hideLicense\(\)/);
  assert.match(readSource("../components/lib/credits.brs"), /ReadAsciiFile\("pkg:\/open-source\.json"\)/);
});

test("a late answer leaves an open license and the row focused in the list", () => {
  const view = readSource("../components/views/CreditsView.brs");
  assert.match(body(view, "onCredits"), /if m\.package <> invalid then return\n\s+draw\(\)/, "hideLicense draws the list with it");
  assert.match(body(view, "draw"), /m\.menu\.start = m\.menu\.focused\n\s+m\.menu\.options = m\.rows/);
});
