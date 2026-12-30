import { after, test } from "node:test";
import assert from "node:assert/strict";
import { execFileSync, spawnSync } from "node:child_process";
import { mkdtempSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";

const script = new URL("../scripts/release-notes.sh", import.meta.url).pathname;
const dirs = [];
after(() => dirs.forEach((d) => rmSync(d, { recursive: true, force: true })));
const repo = () => dirs[dirs.push(mkdtempSync(join(tmpdir(), "roku-notes-"))) - 1];

test("release-notes.sh lists the changes changelog-roku.json gained since the last tag", () => {
  const dir = repo();
  const git = (...args) => execFileSync("git", ["-c", "user.name=t", "-c", "user.email=t@t", "-c", "commit.gpgsign=false", ...args], { cwd: dir });
  const notes = (tag) => spawnSync("bash", [script, tag], { cwd: dir, encoding: "utf8", timeout: 30000 });
  const changelog = (entries) => writeFileSync(join(dir, "changelog-roku.json"), JSON.stringify(entries));
  git("init", "--quiet");

  writeFileSync(join(dir, "README.md"), "x");
  git("add", ".");
  git("commit", "--quiet", "-m", "0");
  git("tag", "v1.0.0");
  const none = notes("v1.0.0");
  assert.notEqual(none.status, 0);
  assert.match(none.stderr, /v1\.0\.0 has no changelog-roku\.json/);

  changelog([{ date: "2026-01-01", changes: ["a"] }]);
  writeFileSync(join(dir, "changelog-ios.json"), JSON.stringify([{ date: "2026-01-01", changes: ["other"] }]));
  git("add", ".");
  git("commit", "--quiet", "-m", "1");
  git("tag", "v1.0.1");
  assert.equal(notes("v1.0.1").stdout, "- a\n\nSince v1.0.0.\n", "another platform's changelog is not this app's");

  changelog([{ date: "2026-01-02", changes: ["b", "c"] }, { date: "2026-01-01", changes: ["a"] }]);
  git("commit", "--quiet", "-am", "2");
  git("tag", "v1.0.2");
  assert.equal(notes("v1.0.2").stdout, "- b\n- c\n\nSince v1.0.1.\n");

  git("commit", "--quiet", "--allow-empty", "-m", "3");
  git("tag", "v1.0.3");
  assert.equal(notes("v1.0.3").stdout, "No user-facing changes.\n\nSince v1.0.2.\n");

  changelog([{ date: "2026-01-03", changes: ["d"] }, { date: "2026-01-02", changes: ["e", "B", "C"] }, { date: "2026-01-01", changes: ["A"] }]);
  git("commit", "--quiet", "-am", "4");
  git("tag", "v1.0.4");
  assert.equal(notes("v1.0.4").stdout, "- d\n- e\n\nSince v1.0.3.\n", "a reworded change is not listed again");
});

test("release-notes.sh lists every change at the first tag", () => {
  const dir = repo();
  const git = (...args) => execFileSync("git", ["-c", "user.name=t", "-c", "user.email=t@t", "-c", "commit.gpgsign=false", ...args], { cwd: dir });
  git("init", "--quiet");
  writeFileSync(join(dir, "changelog-roku.json"), JSON.stringify([{ date: "2026-01-01", changes: ["a", "b"] }]));
  git("add", ".");
  git("commit", "--quiet", "-m", "1");
  git("tag", "v1.0.1");
  const r = spawnSync("bash", [script, "v1.0.1"], { cwd: dir, encoding: "utf8", timeout: 30000 });
  assert.equal(r.stdout, "- a\n- b\n");
});
