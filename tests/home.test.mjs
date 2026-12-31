// Home's model and what it says in place of rows are library_test's.
import { test } from "node:test";
import assert from "node:assert/strict";
import { mkdirSync, readdirSync, writeFileSync } from "node:fs";
import { brsValues } from "./brs-eval.mjs";
import { body, read } from "./helpers.mjs";

const view = read("../components/views/HomeView.brs");

test("Home is one getHome request with the device's date", () => {
  assert.match(body(view, "load"), /query = \{ date: formatToday\(\) \}\n\s+if kinds <> invalid then query\.rows = kinds\n\s+netCall\("getHome", \{ profileId: m\.global\.profileId \}, query, invalid, "onHome"\)/);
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
  assert.match(home, /if r\.ok then drawn = FormatJson\(data\)\s+if drawn <> "" and drawn = m\.drawn then return/);
  assert.match(home, /if m\.rows = invalid\s+m\.rows = m\.top\.CreateChild\("RowList"\)/);
  assert.equal(view.match(/CreateChild\("RowList"\)/g).length, 1);
  assert.match(home, /m\.rows\.content = rows/);
});

// libraryHomeStaleRows names the rows an answer changed (library_test); when
// it names none to patch, every row's content is built again.
test("Home replaces only the rows an answer changed, else builds every row", () => {
  const home = body(view, "onHome");
  assert.match(home, /m\.rows\.visible and m\.rows\.content <> invalid and m\.rows\.content\.getChildCount\(\) = sigs\.Count\(\) then stale = libraryHomeStaleRows\(m\.rowSigs, sigs\)/);
  assert.match(home, /if stale = invalid\s+rows = CreateObject\("roSGNode", "ContentNode"\)[\s\S]*m\.rows\.content = rows[\s\S]*else\s+for each i in stale\s+row = homeRowNode\(m\.model\.rows\[i\]\)\s+m\.rows\.content\.replaceChild\(row, i\)/);
  assert.match(home, /jumpToRowItem = \[i, was\.index\][\s\S]*jumpToRowItem = \[i, was\.index\]/, "the focus returns in either");
});

// As Apple: a watch change reads the watch rows alone, a station's On now,
// and an answer of some rows takes their places in the one drawn.
test("Home reads again only the rows a change moves", () => {
  mkdirSync(new URL("../build/tests", import.meta.url), { recursive: true });
  writeFileSync(
    new URL("../build/tests/home-read-stub.brs", import.meta.url),
    `' flight: "" for no read in flight, "all" for one of every row, else the one kind it reads.
function homeRead(drawn as boolean, flight as string, kinds as dynamic) as dynamic
    m.global = { profileId: "p1" }
    m.home = invalid
    if drawn then m.home = { rows: [] }
    m.netTasks = {}
    m.homeKinds = invalid
    if flight <> "" then m.netTasks.onHome = {}
    if flight <> "" and flight <> "all" then m.homeKinds = [flight]
    load(kinds)
    return m.top.query.rows
end function

' What a watch change naming id owes, on a Home of a hero, a Next up row and a Recently added row.
function homeWatch(id as string) as string
    m.global = {}
    m.owed = "none"
    m.changed = id
    m.model = { hero: { item: { id: "h1" }, video: false }, rows: [{ tiles: "next", entries: [{ item: { id: "n1" }, video: false }] }, { tiles: "title", entries: [{ id: "r1" }] }] }
    onWatch({ getData: function() : return { ids: [GetGlobalAA().changed] } : end function })
    return m.owed
end function

sub netCall(op as string, params as object, query as object, body as dynamic, handler as string)
    m.top = { query: query }
end sub

function uiDropped(node as object, name as string) as boolean
    return false
end function

sub owe(what as string)
    m.owed = what
end sub

sub watchedList(depends as boolean)
    m.owed = "list"
end sub
`,
  );
  const v = brsValues(
    {
      first: 'homeRead(false, "", ["on_now"])',
      some: 'homeRead(true, "", ["on_now"])',
      both: 'homeRead(true, "next_up", ["on_now"])',
      all: 'homeRead(true, "all", ["on_now"])',
      hero: 'homeWatch("h1")',
      nextUp: 'homeWatch("n1")',
      recent: 'homeWatch("r1")',
      elsewhere: 'homeWatch("x1")',
    },
    ["components/views/HomeView.brs", "build/tests/home-read-stub.brs"],
  );
  assert.deepEqual([v.first, v.some, v.both, v.all], [null, ["on_now"], ["next_up", "on_now"], null], "every row until one is drawn, and the rows of the read it drops");
  assert.deepEqual([v.hero, v.nextUp, v.recent, v.elsewhere], ["watch", "watch", "marks", "list"], "a mark outside the watch rows reads every row");
  assert.match(body(view, "onOwed"), /load\(libraryHomeKinds\(owed\)\)/);
  assert.match(body(view, "onWatchRead"), /load\(libraryHomeKinds\(\{ watch: true \}\)\)/);
  assert.match(body(view, "onHome"), /if r\.ok and m\.homeKinds <> invalid then data = libraryHomePatched\(m\.home, r\.data, m\.homeKinds, /);
});

// The show of an episode tile is held in its entry, so the menu's For reads
// no item for it; an entry without one still reads it.
test("an episode tile's menu takes its For from the show the entry holds", () => {
  mkdirSync(new URL("../build/tests", import.meta.url), { recursive: true });
  writeFileSync(
    new URL("../build/tests/home-menu-stub.brs", import.meta.url),
    `function homeTarget(held as boolean, adult as boolean) as object
    kind = enumAccounts().kid
    if adult then kind = enumAccounts().adult
    m.global = { profileId: "p1", me: { profiles: [{ id: "p1", kind: kind }] } }
    m.model = { progress: {} }
    e = { item: { id: "e1", kind: enumKinds().episode, showId: "s1", parentId: "se1" }, video: false }
    if held then e.show = { id: "s1", kind: enumKinds().show, audience: "kids" }
    t = entryTarget(e, false)
    return { holderLoad: t.holderLoad, forKind: t.forKind, mark: t.mark, markId: t.markId }
end function
`,
  );
  const v = brsValues(
    { held: "homeTarget(true, true)", read: "homeTarget(false, true)", kid: "homeTarget(true, false)" },
    ["components/views/HomeView.brs", "components/common/menu.brs", "build/tests/home-menu-stub.brs"],
  );
  assert.deepEqual(v.held, { holderLoad: null, forKind: "title", mark: "kids", markId: "s1" });
  assert.deepEqual(v.read, { holderLoad: { op: "getItem", params: { itemId: "s1" } }, forKind: "title", mark: null, markId: null });
  assert.deepEqual(v.kid, { holderLoad: null, forKind: null, mark: null, markId: null }, "a kid has no For");
});
