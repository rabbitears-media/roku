import { test } from "node:test";
import assert from "node:assert/strict";
import { mkdirSync, readdirSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { brsValues } from "./brs-eval.mjs";
import { body, readRoot } from "./helpers.mjs";

const root = new URL("..", import.meta.url).pathname;
const views = readdirSync(join(root, "components/views"))
  .filter((f) => f.endsWith(".brs"))
  .map((f) => readRoot(`components/views/${f}`));

// The server lists a collection's movies in release order.
test("the collection view keeps the movies in the order they arrive", () => {
  assert.doesNotMatch(readRoot("components/views/CollectionView.brs"), /\.sort(by)?\(/i);
});

// Which mark a step draws is formatWatchMark's, in format_test.
test("collection tiles and the movie's collection buttons draw the watched mark", () => {
  assert.ok(views.some((v) => /watchStep: libraryCollectionStep\(/.test(v)), "a collection tile");
  assert.match(readRoot("components/views/DetailsView.brs"), /formatWatchMark\(libraryCollectionStep\(/);
});

const handler = (text, name) => text.match(new RegExp(`^sub ${name}\\([\\s\\S]*?^end sub$`, "m"))[0];

test("a failed reload of a drawn playlist or collection leaves the page as it is", () => {
  for (const view of ["PlaylistView", "CollectionView"]) {
    const on = handler(readRoot(`components/views/${view}.brs`), "onContainer");
    assert.match(on, /drawn = m\.\w+ <> invalid\n\s+if not r\.ok\n\s+if not drawn then uiLoadFailed\(m\.top, r\)\n\s+return/, view);
  }
});

test("a playlist builds its rows once per draw, and reads its entries on every load", () => {
  const view = readRoot("components/views/PlaylistView.brs");
  assert.doesNotMatch(handler(view, "draw"), /\.content = /, "refresh builds them");
  assert.match(handler(view, "loadAt"), /netDraw\("container", \{[^\n]*entries: true, keep: keep \}, "onContainer"\)/);
  assert.match(handler(view, "load"), /^\s+loadAt\(invalid\)$/m);
  assert.match(handler(view, "onWatchRead"), /^\s+loadAt\(keep\)$/m);
});

test("a container load reads a playlist's entries when asked, and no watch states for music", () => {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  // The loader runs alone over a fake server: brs cannot parse the task's try.
  writeFileSync(
    join(root, "build/tests/container-stub.brs"),
    `${readRoot("components/tasks/ApiTask.brs").match(/^function loadContainer\([\s\S]*?^end function$/m)[0]}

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
    assert.match(handler(readRoot(`components/views/${view}.brs`), "refresh"), /^\s+favoriteRefresh\(\)$/m, view);
  }
});

test("a star answer turns the Favorite button where it stands, keeping the node and its focus", () => {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  // The button is a Group with the Button's fields; uiButton stands in for
  // the node a rebuild would put in its place.
  writeFileSync(
    join(root, "build/tests/starred-stub.brs"),
    `function uiButton(parent as object, id as string, text as string, kind as string, x as integer, y as integer, small as boolean, icon as string) as object
    b = parent.CreateChild("Group")
    b.addFields({ text: text, kind: kind, icon: icon, small: small })
    return b
end function

sub netWrote(event as object)
    m.wrote = m.wrote + 1
end sub

function answerOk() as object
    return { ok: true }
end function

function answerFailed() as object
    return { ok: false }
end function

function starredGone() as object
    m.favorite = false
    m.wrote = 0
    m.controls = {}
    onFavorited({ getData: answerOk })
    return { favorite: m.favorite, wrote: m.wrote }
end function

function starred(ok as boolean) as object
    m.favorite = false
    m.wrote = 0
    parent = CreateObject("roSGNode", "Group")
    m.controls = {}
    b = uiButton(parent, "favorite", "", "s", 0, 0, true, "lucide-star.png")
    b.addFields({ original: true })
    m.controls.favorite = b
    if ok then onFavorited({ getData: answerOk }) else onFavorited({ getData: answerFailed })
    kept = parent.getChildCount() = 1 and parent.getChild(0).hasField("original") and m.controls.favorite.hasField("original")
    return { favorite: m.favorite, kind: b.kind, icon: b.icon, kept: kept, wrote: m.wrote }
end function
`,
  );
  const v = brsValues({ ok: "starred(true)", failed: "starred(false)", gone: "starredGone()" }, ["components/common/favorite.brs", "build/tests/starred-stub.brs"]);
  assert.deepEqual(v.ok, { favorite: true, kind: "p", icon: "lucide-star-filled.png", kept: true, wrote: 1 });
  assert.deepEqual(v.failed, { favorite: false, kind: "s", icon: "lucide-star.png", kept: true, wrote: 0 });
  assert.deepEqual(v.gone, { favorite: true, wrote: 1 }, "no button, as on a page a failed reload replaced");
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
    assert.match(handler(readRoot(`components/views/${view}.brs`), "refresh"), /^\s+watchedRefresh\(controlsRowsStep\(m\.holder, m\.(rows|movies), m\.states\)\)$/m, view);
  }
});

test("a collection page draws again when its movies come or go, and reads for changes while empty", () => {
  const source = readRoot("components/views/CollectionView.brs");
  assert.match(handler(source, "onContainer"), /if not drawn or \(m\.controls\.movies <> invalid\) <> \(m\.movies\.Count\(\) > 0\)\n\s+draw\(\)\n\s+else if m\.controls\.movies <> invalid\n\s+refresh\(\)/);
  const draw = handler(source, "draw");
  assert.match(draw, /focused = m\.top\.isInFocusChain\(\)\n\s+uiClear\(m\.top\)\n\s+m\.controls = \{\}/, "it starts from a clean page");
  assert.match(draw, /m\.current = invalid\n/, "an empty page names no control to focus");
  assert.match(handler(source, "onOwed"), /m\.movies <> invalid/);
  assert.match(handler(source, "onWatch"), /m\.movies <> invalid and liveTouches/);
});

test("a playlist page drawn empty names no control to focus", () => {
  const draw = handler(readRoot("components/views/PlaylistView.brs"), "draw");
  assert.match(draw, /Nothing in this playlist yet\."[^\n]*\n\s+m\.current = invalid\n/);
});

test("a playlist's reload reads the entries that reach the one in focus and pages on from there", () => {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  writeFileSync(
    join(root, "build/tests/playlist-keep-stub.brs"),
    `function reloadAsk(focused as dynamic) as object
    m.global = { profileId: "p1" }
    m.top = { params: { list: { id: "pl1", kind: "movies" } } }
    m.list = invalid
    if focused <> invalid then m.list = { itemFocused: focused }
    m.asked = invalid
    onWatchRead()
    return m.asked
end function

sub netDraw(name as string, args as object, handler as string)
    m.asked = args
end sub
`,
  );
  const v = brsValues({ focused: "reloadAsk(2500)", none: "reloadAsk(invalid)" }, ["components/common/ui.brs", "components/views/PlaylistView.brs", "build/tests/playlist-keep-stub.brs"]);
  assert.equal(v.focused.keep, 2500, "the entry in focus is read to");
  assert.equal(v.none.keep, null, "a page not drawn keeps none");
  assert.match(readRoot("components/tasks/ApiTask.brs"), /sendAll\("listPlaylistEntries", params, \{\}, limitRowsTo\(2000, a\.keep\)\)/);
  const view = readRoot("components/views/PlaylistView.brs");
  assert.match(handler(view, "onContainer"), /batchStart\(m\.list, r\.data\.rest\)\n\s+refresh\(\)/, "the continuation is the fresh one");
});

test("a reload of a playlist's rows makes again only those whose mark, bar or place moved", () => {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  // PlaylistView's state with two movies drawn as rows, then read again.
  writeFileSync(
    join(root, "build/tests/playlist-rows-stub.brs"),
    `function movieEntry(id as string, title as string) as object
    return { id: "e" + id, kind: "movie", itemId: id, item: { id: id, kind: "movie", parsedTitle: title, metadata: { runtimeMinutes: 60 } } }
end function

function restated(change as string) as object
    m.global = { server: "https://media.example" }
    m.states = {}
    m.progress = invalid
    m.entries = [movieEntry("m1", "A"), movieEntry("m2", "B")]
    content = CreateObject("roSGNode", "ContentNode")
    addRows(content, m.entries)
    m.list = { content: content }
    before = [content.getChild(0), content.getChild(1)]
    if change = "mark" then m.states = { m2: { watched: true, positionMs: 0 } }
    if change = "bar" then m.states = { m1: { watched: false, positionMs: 1800000 } }
    if change = "place" then m.progress = { status: "open", entryId: "em2" }
    if change = "order" then m.entries = [movieEntry("m2", "B"), movieEntry("m1", "A")]
    if change = "title" then m.entries = [movieEntry("m1", "A"), movieEntry("m2", "C")]
    if change = "more" then m.entries.Push(movieEntry("m3", "C"))
    patched = rowsRestate()
    out = []
    for i = 0 to 1
        c = content.getChild(i)
        out.Push({ id: c.entryId, kept: c.isSameNode(before[i]), watchStep: c.watchStep, progress: c.progress, current: c.current })
    end for
    return { patched: patched, rows: out, count: content.getChildCount() }
end function
`,
  );
  const v = brsValues(
    { none: 'restated("none")', mark: 'restated("mark")', bar: 'restated("bar")', place: 'restated("place")', title: 'restated("title")', order: 'restated("order")', more: 'restated("more")' },
    ["components/common/ui.brs", "components/views/PlaylistView.brs", "build/tests/playlist-rows-stub.brs"],
  );
  const kept = (r) => r.rows.map((x) => x.kept);
  assert.deepEqual([v.none.patched, kept(v.none)], [true, [true, true]], "nothing moved, nothing made");
  assert.deepEqual([v.mark.patched, kept(v.mark), v.mark.rows[1].watchStep], [true, [true, false], 100], "a mark");
  assert.deepEqual([v.bar.patched, kept(v.bar), v.bar.rows[0].progress], [true, [false, true], 0.5], "a resume bar");
  assert.deepEqual([v.place.patched, kept(v.place), v.place.rows.map((x) => x.current)], [true, [true, false], [false, true]], "the row Play starts");
  assert.deepEqual([v.title.patched, kept(v.title)], [true, [true, false]], "a title the server changed");
  assert.deepEqual([v.order.patched, kept(v.order)], [false, [true, true]], "other entries in another order: every row is made again");
  assert.deepEqual([v.more.patched, v.more.count], [false, 2], "another count: every row is made again");
});

test("a channel's full reload reads to the video in focus", () => {
  assert.match(body(readRoot("components/tasks/ApiTask.brs"), "loadChannel"), /sendAll\("listYouTubeVideos", \{\}, q, limitRowsTo\(400, a\.keep\)\)/);
  assert.match(body(readRoot("components/views/ChannelView.brs"), "load"), /keep = m\.controls\.grid\.itemFocused[\s\S]*keep: keep/);
});
