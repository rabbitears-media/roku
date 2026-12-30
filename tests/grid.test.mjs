// What a library grid lists, filtered and sorted, is library_test's; these
// check how the grid's tiles follow it.
import { test } from "node:test";
import assert from "node:assert/strict";
import { mkdirSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { brsValues } from "./brs-eval.mjs";

const root = new URL("..", import.meta.url).pathname;

test("a reload of watch states makes again only the tiles whose mark moved", () => {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  // GridView's state, three movies listed by title, then states read again.
  writeFileSync(
    join(root, "build/tests/grid-stub.brs"),
    `function restated(states as object) as object
    m.global = { server: "https://media.example" }
    m.top = { params: { kind: "movie" } }
    m.view = "library"
    m.all = [{ id: "m1", kind: "movie", parsedTitle: "A" }, { id: "m2", kind: "movie", parsedTitle: "B" }, { id: "m3", kind: "movie", parsedTitle: "C" }]
    m.on = {}
    m.pick = invalid
    m.sort = "title"
    m.reversed = false
    m.width = 200
    m.artHeight = 300
    m.data = { states: {}, progress: {}, favorites: {}, genres: [] }
    m.items = titles()
    content = CreateObject("roSGNode", "ContentNode")
    for each item in m.items
        content.appendChild(titleTile(item))
    end for
    before = []
    for i = 0 to 2
        before.Push(content.getChild(i))
    end for
    m.grid = { content: content }
    m.data.Append({ states: states, progress: {}, favorites: {} })
    restate()
    out = []
    for i = 0 to 2
        c = content.getChild(i)
        out.Push({ id: c.itemId, kept: c.isSameNode(before[i]), watchStep: c.watchStep })
    end for
    return out
end function
`,
  );
  const v = brsValues(
    {
      none: "restated({})",
      one: 'restated({ m2: { watched: true, positionMs: 0, watchStep: 100 } })',
    },
    ["components/common/ui.brs", "components/views/GridView.brs", "build/tests/grid-stub.brs"],
  );
  assert.deepEqual(
    v.none.map((t) => t.kept),
    [true, true, true],
    "nothing moved, nothing made",
  );
  assert.deepEqual(
    v.one.map((t) => [t.id, t.kept, t.watchStep]),
    [
      ["m1", true, 0],
      ["m2", false, 100],
      ["m3", true, 0],
    ],
  );
});

test("a listing that answers after the viewer moved on keeps its rows and draws nothing", () => {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  // The Library view shows; a Playlists reply asked before lands.
  writeFileSync(
    join(root, "build/tests/grid-late-stub.brs"),
    `function late(view as string) as object
    m.view = view
    m.totals = {}
    m.playlists = []
    m.batch = invalid
    onPlaylists({ getData: stubReply })
    return { totals: m.totals, rows: m.playlists.Count(), batching: m.batch <> invalid }
end function

function stubReply() as object
    return { ok: true, data: [{ id: "p1", name: "Mine" }], total: 1, rest: invalid }
end function
`,
  );
  const v = brsValues({ library: 'late("library")', stations: 'late("stations")' }, [
    "components/common/ui.brs",
    "components/common/batch.brs",
    "components/views/GridView.brs",
    "build/tests/grid-late-stub.brs",
  ]);
  for (const k of ["library", "stations"]) assert.deepEqual(v[k], { totals: { playlists: 1 }, rows: 1, batching: false }, k);
});

// libraryGenres and libraryOfGenre are library_test's.
test("a grid's Genre menu and filter read the genres its titles carry, with no request of their own", async () => {
  const { readFileSync } = await import("node:fs");
  const read = (p) => readFileSync(join(root, p), "utf8");
  const body = (source, name) => new RegExp(`^(?:sub|function) ${name}\\(.*?^end (?:sub|function)`, "ms").exec(source)?.[0] ?? "";
  const task = read("components/tasks/ApiTask.brs");
  const load = body(task, "loadGrid");
  assert.match(load, /data\.genres = libraryGenres\(items\.data\)/);
  assert.doesNotMatch(load, /genresOf|listGenres|genreId/);
  assert.doesNotMatch(task, /r\.load = "genre"/);
  const grid = read("components/views/GridView.brs");
  assert.match(body(grid, "titles"), /libraryOfGenre\(list, m\.pick\.id\)/);
  assert.doesNotMatch(grid, /netDraw\("genre"|genreId/);
});

test("a failed Music or YouTube reload leaves no tiles of the last listing", () => {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  // MediaView's state with a listing drawn; drawBar is bar.brs's.
  writeFileSync(
    join(root, "build/tests/media-failed-stub.brs"),
    `function mediaFailed() as object
    m.items = [{ id: "v1" }]
    m.grid = { content: CreateObject("roSGNode", "ContentNode") }
    m.empty = { text: "No videos" }
    m.note = "1 video"
    onMedia({ getData: failedReply })
    return { items: m.items.Count(), tiles: m.grid.content <> invalid, empty: m.empty.text, note: m.note }
end function

function failedReply() as object
    return { ok: false, message: "timed out" }
end function

sub drawBar()
end sub
`,
  );
  const v = brsValues({ r: "mediaFailed()" }, ["components/common/ui.brs", "components/views/MediaView.brs", "build/tests/media-failed-stub.brs"]);
  assert.deepEqual(v.r, { items: 0, tiles: false, empty: "", note: "Couldn't load: timed out" });
});
