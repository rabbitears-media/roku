import { test } from "node:test";
import assert from "node:assert/strict";
import { mkdirSync, readdirSync, readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { brsValues } from "./brs-eval.mjs";

const root = new URL("..", import.meta.url).pathname;
const read = (f) => readFileSync(join(root, f), "utf8");
const views = readdirSync(join(root, "components/views"))
  .filter((f) => f.endsWith(".brs"))
  .map((f) => read(`components/views/${f}`));

// The server lists a collection's movies in release order.
test("the collection view keeps the movies in the order they arrive", () => {
  assert.doesNotMatch(read("components/views/CollectionView.brs"), /\.sort(by)?\(/i);
});

// Which mark a step draws is formatWatchMark's, in format_test.
test("collection tiles and the movie's collection buttons draw the watched mark", () => {
  assert.ok(views.some((v) => /watchStep: libraryCollectionStep\(/.test(v)), "a collection tile");
  assert.match(read("components/views/DetailsView.brs"), /formatWatchMark\(libraryCollectionStep\(/);
});

const handler = (text, name) => text.match(new RegExp(`^sub ${name}\\([\\s\\S]*?^end sub$`, "m"))[0];

test("a failed reload of a drawn playlist or collection leaves the page as it is", () => {
  for (const view of ["PlaylistView", "CollectionView"]) {
    const on = handler(read(`components/views/${view}.brs`), "onContainer");
    assert.match(on, /drawn = m\.\w+ <> invalid\n\s+if not r\.ok\n\s+if not drawn then uiLoadFailed\(m\.top, r\)\n\s+return/, view);
  }
});

test("a playlist builds its rows once per draw, and reads its entries on every load", () => {
  const view = read("components/views/PlaylistView.brs");
  assert.doesNotMatch(handler(view, "draw"), /\.content = /, "refresh builds them");
  assert.match(handler(view, "load"), /netDraw\("container", \{[^\n]*entries: true \}, "onContainer"\)/);
  assert.match(handler(view, "onWatchRead"), /^\s+load\(\)$/m);
});

test("a container load reads a playlist's entries when asked, and no watch states for music", () => {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  // The loader runs alone over a fake server: brs cannot parse the task's try.
  writeFileSync(
    join(root, "build/tests/container-stub.brs"),
    `${read("components/tasks/ApiTask.brs").match(/^function loadContainer\([\s\S]*?^end function$/m)[0]}

function send(op as string, params = {} as object, query = {} as object, body = invalid as dynamic) as object
    GetGlobalAA().calls.Push(op)
    return { ok: true, data: {} }
end function

function sendAll(op as string, params as object, query as object, max = 0 as integer, offset = 0 as dynamic) as object
    GetGlobalAA().calls.Push(op)
    return { ok: true, data: [{ id: op }], nextOffset: 2000 }
end function

function decorStates(profileId as string) as object
    GetGlobalAA().calls.Push("listWatchStates")
    return { m1: {} }
end function

function favoriteOf(profileId as string, itemId as string) as boolean
    return true
end function

function done(data as object) as object
    return { ok: true, data: data }
end function

function containerLoad(music as boolean, entries as boolean) as object
    GetGlobalAA().calls = []
    r = loadContainer({ kind: "playlist", id: "l1", profileId: "p1", music: music, entries: entries })
    return { data: r.data, calls: GetGlobalAA().calls }
end function
`,
  );
  const v = brsValues({ music: "containerLoad(true, true)", movies: "containerLoad(false, false)" }, ["build/tests/container-stub.brs"]);
  assert.deepEqual(v.music.calls, ["listPlaylistEntries"], "a music playlist reads its entries and star alone");
  assert.deepEqual(v.music.data.entries, [{ id: "listPlaylistEntries" }]);
  assert.deepEqual(v.music.data.rest, { op: "listPlaylistEntries", params: { profileId: "p1", playlistId: "l1" }, query: {}, offset: 2000 });
  assert.deepEqual(v.music.data.states, {});
  assert.ok(v.movies.calls.includes("listWatchStates") && !v.movies.calls.includes("listPlaylistEntries"));
});

test("a reload of a playlist or collection turns the Favorite button to the star it read", () => {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  writeFileSync(
    join(root, "build/tests/favorite-stub.brs"),
    `function starShown(on as boolean) as object
    m.favorite = on
    m.controls = { favorite: { text: "", kind: "s", icon: "lucide-star.png" } }
    favoriteRefresh()
    return m.controls.favorite
end function
`,
  );
  const v = brsValues({ on: "starShown(true)", off: "starShown(false)" }, ["components/common/favorite.brs", "build/tests/favorite-stub.brs"]);
  assert.deepEqual(v.on, { text: "", kind: "p", icon: "lucide-star-filled.png" });
  assert.deepEqual(v.off, { text: "", kind: "s", icon: "lucide-star.png" });
  for (const view of ["PlaylistView", "CollectionView"]) {
    assert.match(handler(read(`components/views/${view}.brs`), "refresh"), /^\s+favoriteRefresh\(\)$/m, view);
  }
});

test("a reload of a playlist or collection turns the watched button to the step it read", () => {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  writeFileSync(
    join(root, "build/tests/watched-stub.brs"),
    `function markShown(at as integer, drawn as boolean) as object
    m.controls = {}
    if drawn then m.controls.watched = { text: "", kind: "x", icon: "" }
    watchedRefresh(at)
    return m.controls.watched
end function
`,
  );
  const v = brsValues({ all: "markShown(100, true)", none: "markShown(0, true)", absent: "markShown(100, false)" }, ["components/common/watched.brs", "build/tests/watched-stub.brs"]);
  assert.equal(v.all.kind, "s", "a watched holder shows the plain ring");
  assert.equal(v.none.kind, "a", "an unwatched one the amber");
  assert.notEqual(v.all.icon, v.none.icon);
  assert.equal(v.absent, null, "a page with no watched button has none made");
  for (const view of ["PlaylistView", "CollectionView"]) {
    assert.match(handler(read(`components/views/${view}.brs`), "refresh"), /^\s+watchedRefresh\(controlsRowsStep\(m\.holder, m\.(rows|movies), m\.states\)\)$/m, view);
  }
});

test("a collection page draws again when its movies come or go, and reads for changes while empty", () => {
  const source = read("components/views/CollectionView.brs");
  assert.match(handler(source, "onContainer"), /if not drawn or \(m\.controls\.movies <> invalid\) <> \(m\.movies\.Count\(\) > 0\)\n\s+draw\(\)\n\s+else if m\.controls\.movies <> invalid\n\s+refresh\(\)/);
  const draw = handler(source, "draw");
  assert.match(draw, /focused = m\.top\.isInFocusChain\(\)\n\s+uiClear\(m\.top\)\n\s+m\.controls = \{\}/, "it starts from a clean page");
  assert.match(draw, /m\.current = invalid\n/, "an empty page names no control to focus");
  assert.match(handler(source, "onOwed"), /m\.movies <> invalid/);
  assert.match(handler(source, "onWatch"), /m\.movies <> invalid and liveTouches/);
});

test("a playlist page drawn empty names no control to focus", () => {
  const draw = handler(read("components/views/PlaylistView.brs"), "draw");
  assert.match(draw, /Nothing in this playlist yet\."[^\n]*\n\s+m\.current = invalid\n/);
});
