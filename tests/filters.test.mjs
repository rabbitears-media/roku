// The queries, sorts and Favorites kinds themselves are tested in brs
// (library_test); these check the spec names them and the screens use them.
import { test } from "node:test";
import assert from "node:assert/strict";
import { existsSync, readdirSync, readFileSync } from "node:fs";

const read = (p) => readFileSync(new URL(p, import.meta.url), "utf8");
const body = (source, name) => new RegExp(`^(?:sub|function) ${name}\\(.*?^end (?:sub|function)`, "ms").exec(source)?.[0] ?? "";
const tasks = readdirSync(new URL("../components/tasks/", import.meta.url))
  .filter((f) => f.endsWith(".brs"))
  .map((f) => read(`../components/tasks/${f}`))
  .join("\n");
// The views that keep a sort, as bar.brs asks of them.
const sorted = readdirSync(new URL("../components/views/", import.meta.url))
  .filter((f) => f.endsWith(".brs"))
  .map((f) => [f, read(`../components/views/${f}`)])
  .filter(([, source]) => /^sub barSort\(/m.test(source));

// The query names an operation takes, from its block of the spec.
function specParams(yaml, op) {
  const start = yaml.indexOf(`operationId: ${op}\n`);
  assert.ok(start >= 0, op);
  const block = yaml.slice(start, yaml.indexOf("responses:", start));
  return new Set([...block.matchAll(/- name: (\w+)/g)].map((m) => m[1]));
}

test("YouTube's filters ask listYouTubeVideos by the spec's names", () => {
  const params = specParams(read("../openapi.yaml"), "listYouTubeVideos");
  // The names libraryVideoQuery sends, as library_test asserts them.
  for (const name of ["channelId", "unwatched"]) assert.ok(params.has(name), name);
  assert.match(body(tasks, "loadMedia"), /libraryVideoQuery\(/);
});

test("Favorites keeps only the list's own kind, from every page", () => {
  const media = body(tasks, "loadMedia");
  assert.match(media, /libraryMediaQuery\(/);
  const calls = [...media.matchAll(/favoritesOnly\([^\n]*\)/g)].map((m) => m[0]);
  assert.ok(calls.length > 0);
  for (const call of calls) assert.match(call, /libraryFavoriteKind\(a\.chip\)/);
  assert.match(body(tasks, "favoritesOnly"), /sendAll\("listFavorites", \{ profileId: profileId \}, \{ kind: kind \}\)/);
});

test("each list's sort is kept per profile, and no filter is kept", () => {
  assert.ok(sorted.length > 0);
  for (const [view, source] of sorted) {
    assert.match(source, /registrySortKey\(m\.top\.params\.kind, m\.global\.profileId, /, view);
    assert.doesNotMatch(source, /Write\([^)]*(m\.on|m\.pick)/, view);
  }
  assert.doesNotMatch(read("../components/views/GridView.brs"), /\.Write\(chip/);
});

test("Favorites is a filter, not a tab", () => {
  assert.ok(!existsSync(new URL("../components/views/FavoritesView.xml", import.meta.url)));
  const tabs = read("../components/views/TabsView.brs");
  assert.match(tabs, /m\.tabs = libraryTabs\(/);
  assert.doesNotMatch(tabs, /Favorites/);
});

// The Filter menu stays open for several toggles; the list filters once,
// as it closes, and not at all when nothing was toggled.
test("Filter toggles apply once, when the menu closes", async () => {
  const { mkdirSync, writeFileSync } = await import("node:fs");
  const { brsValues } = await import("./brs-eval.mjs");
  const root = new URL("..", import.meta.url).pathname;
  mkdirSync(`${root}build/tests`, { recursive: true });
  writeFileSync(
    `${root}build/tests/filter-stub.brs`,
    `' Opens Filter, chooses rows of it by index, then leaves it with Back.
function filtered(rows as object) as object
    m.top = { CreateChild: stubMenu, removeChild: stubRemove }
    m.controls = { filter: { translation: [1200, 0], GetChild: stubShape } }
    m.current = "filter"
    m.x = 96
    m.on = {}
    m.pick = invalid
    m.menu = invalid
    m.applied = 0
    openFilter(0)
    for each i in rows
        onBarChosen({ getData: stubChoice(i) })
    end for
    during = m.applied
    onBarBack()
    return { during: during, after: m.applied, on: m.on, open: m.menu <> invalid }
end function

function stubChoice(i as integer) as function
    GetGlobalAA().choice = i
    return stubChosen
end function

function stubChosen() as integer
    return GetGlobalAA().choice
end function

function stubMenu(kind as string) as object
    return { observeFieldScoped: stubNothing, setFocus: stubNothing }
end function

function stubShape(i as integer) as object
    return { width: 300 }
end function

sub stubRemove(n as object)
end sub

sub stubNothing(a = invalid as dynamic, b = invalid as dynamic)
end sub

function barTabs() as object
    return { views: [{ id: "library", text: "Movies" }], view: "library", filters: [{ id: "unwatched", text: "Unwatched" }, { id: "favorites", text: "Favorites" }], audience: false, pick: "genre" }
end function

function barPicks() as object
    return []
end function

sub barFiltered()
    m.applied = m.applied + 1
end sub

sub uiFocus(id as string)
end sub
`,
  );
  const v = brsValues({ two: "filtered([0, 1])", none: "filtered([])" }, ["build/tests/filter-stub.brs", "components/common/bar.brs"]);
  // The bar draws itself again with the list, so a toggle draws nothing.
  assert.deepEqual(v.two, { during: 0, after: 1, on: { unwatched: true, favorites: true }, open: false });
  assert.deepEqual(v.none, { during: 0, after: 0, on: {}, open: false });
});
