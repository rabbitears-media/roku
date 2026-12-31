// Home's model and what it says in place of rows are library_test's.
import { test } from "node:test";
import assert from "node:assert/strict";
import { readdirSync, readFileSync } from "node:fs";

const read = (p) => readFileSync(new URL(p, import.meta.url), "utf8");
const body = (source, name) => new RegExp(`^(?:sub|function) ${name}\\(.*?^end (?:sub|function)`, "ms").exec(source)?.[0] ?? "";
const view = read("../components/views/HomeView.brs");

test("Home is one getHome request with the device's date", () => {
  assert.match(body(view, "load"), /netCall\("getHome", \{ profileId: m\.global\.profileId \}, \{ date: formatToday\(\) \}/);
  for (const f of readdirSync(new URL("../components/tasks/", import.meta.url)).filter((f) => f.endsWith(".brs")))
    assert.doesNotMatch(read(`../components/tasks/${f}`), /loadHome/, f);
});

test("the hero's Details sits beside Resume and opens the entry's own page", () => {
  assert.match(body(view, "onHome"), /m\.layout = \[\["resume", "details"\]\]/);
  assert.match(body(view, "onKeyEvent"), /m\.current = "details"\s+m\.top\.navigate = libraryDetailsRoute\(m\.model\.hero\)/);
});

test("a failed getHome or Home with no row says so in place of the rows", () => {
  assert.match(body(view, "onHome"), /libraryHomeNotice\(r, m\.model\)/);
});

test("a failed reload keeps the Home drawn; only a first load says it failed", () => {
  const home = body(view, "onHome");
  const keep = /m\.global\.homeLoaded = true\n(?:\s+'[^\n]*\n)*\s+if not r\.ok and m\.model <> invalid then return\n/.exec(home);
  assert.ok(keep, "kept");
  assert.ok(keep.index < home.indexOf("m.drawn = drawn") && keep.index < home.indexOf("uiClear(m.page)"), "before it forgets or clears what it drew");
});

// A reload redraws the hero and swaps the rows' content; the RowList and the
// tiles it made stay.
test("Home draws an answer again only when it differs, and keeps its RowList", () => {
  const home = body(view, "onHome");
  assert.match(home, /if r\.ok then drawn = FormatJson\(r\.data\)\s+if drawn <> "" and drawn = m\.drawn then return/);
  assert.match(home, /if m\.rows = invalid\s+m\.rows = m\.top\.CreateChild\("RowList"\)/);
  assert.equal(view.match(/CreateChild\("RowList"\)/g).length, 1);
  assert.match(home, /m\.rows\.content = rows/);
});
