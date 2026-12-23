// The Credits page's open-source list is generated at build from
// third-party.json, which names every third-party component the zip ships.
import { test } from "node:test";
import assert from "node:assert/strict";
import { mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { openSource, unlisted } from "../scripts/open-source.mjs";

const root = new URL("..", import.meta.url).pathname;
const readJson = (f) => JSON.parse(readFileSync(join(root, f), "utf8"));

// A project of files, each a path and its text, in a temp directory.
function project(files, run) {
  const dir = mkdtempSync(join(tmpdir(), "open-source-"));
  try {
    for (const [path, text] of Object.entries(files)) {
      mkdirSync(dirname(join(dir, path)), { recursive: true });
      writeFileSync(join(dir, path), text);
    }
    return run(dir);
  } finally {
    rmSync(dir, { recursive: true, force: true });
  }
}
const entry = (name, extra = {}) => ({ name, version: "1.0.0", license: "MIT", licenseFile: `licenses/${name}.txt`, ...extra });

test("the list is each component's name, version, SPDX license and license text, alphabetical ignoring case", () => {
  const files = { "licenses/zlib.txt": "zlib text", "licenses/Bravo.txt": "bravo text", "licenses/alpha.txt": "alpha text" };
  const list = project(files, (dir) => openSource(dir, [entry("zlib", { license: "Zlib" }), entry("Bravo", { license: "Apache-2.0 OR MIT" }), entry("alpha", { version: "2.1.0" })]));
  assert.deepEqual(list, [
    { name: "alpha", version: "2.1.0", license: "MIT", text: "alpha text" },
    { name: "Bravo", version: "1.0.0", license: "Apache-2.0 OR MIT", text: "bravo text" },
    { name: "zlib", version: "1.0.0", license: "Zlib", text: "zlib text" },
  ]);
});

test("a component without its license text, an SPDX id, a version or a unique name fails the build", () => {
  const ok = { "licenses/a.txt": "text", "licenses/b.txt": "text" };
  const fails = (list, files = ok) => assert.throws(() => project(files, (dir) => openSource(dir, list)));
  fails([entry("a"), entry("missing")], ok);
  fails([entry("a")], { "licenses/a.txt": "  \n" });
  fails([entry("a")], { "licenses/a.txt": "\u00a9 text" });
  fails([entry("a", { license: "Totally Custom" })]);
  fails([entry("a", { license: "" })]);
  fails([entry("a", { version: "" })]);
  fails([entry("a"), entry("a", { licenseFile: "licenses/b.txt" })]);
});

test("a component built from an npm package must be at the version installed", () => {
  const files = { "licenses/a.txt": "text", "node_modules/pkg/package.json": JSON.stringify({ version: "3.2.1" }) };
  assert.equal(project(files, (dir) => openSource(dir, [entry("a", { package: "pkg", version: "3.2.1" })])).length, 1);
  assert.throws(() => project(files, (dir) => openSource(dir, [entry("a", { package: "pkg", version: "3.2.0" })])), /3\.2\.1/);
});

const shipped = { "Makefile": "\tzip -qr build/rabbit-ears.zip source components -x '*.DS_Store'\n", "package.json": "{}", "licenses/a.txt": "text" };

test("a shipped dependency, vendor directory or licensed file the list lacks is reported", () => {
  const found = (files, list = []) => project({ ...shipped, ...files }, (dir) => unlisted(dir, list));
  assert.deepEqual(found({}), []);
  assert.deepEqual(found({ "source/main.brs": "sub Main()\nend sub\n" }), []);
  assert.deepEqual(found({ "package.json": JSON.stringify({ dependencies: { "left-pad": "1.0.0" }, devDependencies: { tool: "1.0.0" } }) }), ["package.json: dependency left-pad"]);
  assert.deepEqual(found({ "components/vendor/lib.brs": "sub x()\nend sub\n" }), ["components/vendor/lib.brs: a vendored file"]);
  assert.deepEqual(found({ "source/util.brs": "' Copyright (c) 2020 Someone\nsub x()\nend sub\n" }), ["source/util.brs: a licensed file"]);
  assert.deepEqual(found({ "source/util.brs": "' Permission is hereby granted, free of charge\n" }), ["source/util.brs: a licensed file"]);
});

test("a component's package and paths account for what it ships", () => {
  const files = {
    ...shipped,
    "package.json": JSON.stringify({ dependencies: { "left-pad": "1.0.0" } }),
    "components/vendor/lib.brs": "sub x()\nend sub\n",
    "source/util.brs": "' SPDX-License-Identifier: MIT\n",
  };
  const list = [entry("a", { package: "left-pad", paths: ["components/vendor/", "source/util.brs"] })];
  assert.deepEqual(project(files, (dir) => unlisted(dir, list)), []);
});

test("the build's zip is scanned from the Makefile's own zip command", () => {
  const files = { ...shipped, Makefile: "\tzip -qr build/rabbit-ears.zip source components extras changelog-roku.json -x '*.DS_Store'\n", "extras/vendor/x.txt": "x" };
  assert.deepEqual(project(files, (dir) => unlisted(dir, [])), ["extras/vendor/x.txt: a vendored file"]);
});

test("this app ships no third-party component its list lacks", () => {
  assert.deepEqual(unlisted(root, readJson("third-party.json")), []);
});

test("Lucide's version is lucide-static's, as pinned, as listed and as installed", () => {
  const lucide = readJson("third-party.json").find((c) => c.name === "Lucide");
  assert.ok(lucide, "Lucide is not listed");
  const pinned = readJson("package.json").devDependencies["lucide-static"];
  const installed = readJson("node_modules/lucide-static/package.json").version;
  assert.deepEqual([lucide.package, lucide.license, lucide.version, readJson("scripts/lucide-icons.json").version, installed], ["lucide-static", "ISC", pinned, pinned, pinned]);
});

test("this app's list holds Lucide with its license text, and the package carries it as open-source.json", () => {
  const list = openSource(root, readJson("third-party.json"));
  const lucide = list.find((c) => c.name === "Lucide");
  assert.match(lucide.text, /^ISC License/);
  assert.match(readFileSync(join(root, "Makefile"), "utf8"), /^\tcd build && zip -qr rabbit-ears\.zip [^\n]*\bopen-source\.json\b/m);
  assert.match(readFileSync(join(root, "Makefile"), "utf8"), /^build:[^\n]*\bopen-source\b/m);
});
