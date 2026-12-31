// What a library grid lists, filtered and sorted, is library_test's; these
// check how the grid's tiles follow it.
import { test } from "node:test";
import assert from "node:assert/strict";
import { mkdirSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { brsValues } from "./brs-eval.mjs";
import { body, readRoot } from "./helpers.mjs";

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
    m.items = keptTitles()
    content = CreateObject("roSGNode", "ContentNode")
    for each item in m.items
        content.appendChild(titleTile(item, m.data.states, m.data.progress, m.width, m.artHeight))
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
    ["components/common/ui.brs", "components/common/tiles.brs", "components/views/GridView.brs", "build/tests/grid-stub.brs"],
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

test("a library's later answer remakes only the tiles that moved, and counts again when the filters hid a title", () => {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  // The kids' filter on; the first answer draws the grid, the second follows it.
  writeFileSync(
    join(root, "build/tests/grid-answer-stub.brs"),
    `function movie(id as string, name as string, audience as string) as object
    return { id: id, kind: "movie", parsedTitle: name, shownAudience: audience }
end function

function reply(items as object, states as object) as object
    return { items: items, states: states, getData: function() as object
            return { ok: true, data: { items: m.items, states: m.states, progress: {}, favorites: {}, genres: [] } }
        end function }
end function

function answered(first as object, second as object, states as object) as object
    m.global = { server: "https://media.example" }
    m.top = { params: { kind: "movie" } }
    m.view = "library"
    m.wide = false
    m.on = { audience: "kids" }
    m.pick = invalid
    m.sort = "title"
    m.reversed = false
    m.width = 200
    m.artHeight = 300
    m.asked = false
    m.items = []
    m.grid = { content: invalid, itemFocused: -1 }
    m.empty = { text: "" }
    m.bars = 0
    onGrid(reply(first, {}))
    content = m.grid.content
    before = []
    for i = 0 to content.getChildCount() - 1
        before.Push(content.getChild(i))
    end for
    bars = m.bars
    onGrid(reply(second, states))
    out = { sameContent: content.isSameNode(m.grid.content), tiles: [], redrawn: m.bars - bars, note: m.note, ids: m.ids.Count(), items: m.items.Count() }
    for i = 0 to m.grid.content.getChildCount() - 1
        c = m.grid.content.getChild(i)
        out.tiles.Push({ id: c.itemId, title: c.title, kept: i < before.Count() and c.isSameNode(before[i]), watchStep: c.watchStep })
    end for
    return out
end function

function barOn() as boolean
    return true
end function

sub drawBar()
    m.bars = m.bars + 1
end sub
`,
  );
  const abc = 'movie("m1", "A", "kids"), movie("m2", "B", "kids"), movie("m3", "C", "kids")';
  const v = brsValues(
    {
      states: `answered([${abc}], [${abc}], { m2: { watched: true, positionMs: 0, watchStep: 100 } })`,
      hidden: `answered([${abc}], [${abc}, movie("h1", "H", "adults")], {})`,
      renamed: `answered([${abc}], [movie("m1", "A", "kids"), movie("m2", "B2", "kids"), movie("m3", "C", "kids")], {})`,
      added: `answered([movie("m1", "A", "kids"), movie("m3", "C", "kids")], [${abc}], {})`,
    },
    ["components/common/ui.brs", "components/common/tiles.brs", "components/views/GridView.brs", "build/tests/grid-answer-stub.brs"],
  );
  assert.deepEqual(
    v.states.tiles.map((t) => [t.id, t.kept, t.watchStep]),
    [
      ["m1", true, 0],
      ["m2", false, 100],
      ["m3", true, 0],
    ],
    "only the tile whose mark moved is made again",
  );
  assert.equal(v.states.redrawn, 0, "the bar stands");
  assert.deepEqual(v.hidden.tiles.map((t) => t.kept), [true, true, true], "a title the filters hide leaves the tiles");
  assert.equal(v.hidden.redrawn, 1, "the bar counts it");
  assert.match(v.hidden.note, /of 4 movies$/);
  assert.equal(v.hidden.ids, 4, "the view shows the titles of the second answer");
  assert.deepEqual(v.renamed.tiles.map((t) => [t.title, t.kept]), [["A", true], ["B2", false], ["C", true]], "a title's new name is drawn");
  assert.equal(v.added.sameContent, false, "titles listed anew fill the grid anew");
  assert.deepEqual(v.added.tiles.map((t) => t.kept), [false, false, false]);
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
  const task = readRoot("components/tasks/ApiTask.brs");
  const load = body(task, "loadGrid");
  assert.match(load, /data\.genres = libraryGenres\(items\.data\)/);
  assert.doesNotMatch(load, /genresOf|listGenres|genreId/);
  assert.doesNotMatch(task, /r\.load = "genre"/);
  const grid = readRoot("components/views/GridView.brs");
  assert.match(body(grid, "keptTitles"), /libraryOfGenre\(list, m\.pick\.id\)/);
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

// MediaView.onWatch reads m.ids only for YouTube; GridView always keeps one.
test("a Music list gathers no ids from its rows, a YouTube or Grid list from each batch", () => {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  writeFileSync(
    join(root, "build/tests/batch-ids-stub.brs"),
    `function batched(ids as dynamic) as dynamic
    m.ids = ids
    m.items = []
    m.grid = { content: invalid }
    batchRows([{ id: "v2" }])
    return m.ids
end function

sub addTiles(root as dynamic, rows as object)
end sub

sub countNote()
end sub
`,
  );
  const v = brsValues({ kept: "batched({ v1: true })", none: "batched(invalid)" }, ["components/common/listing.brs", "build/tests/batch-ids-stub.brs"]);
  assert.deepEqual(v.kept, { v1: true, v2: true });
  assert.equal(v.none, null);
  const on = body(readRoot("components/views/MediaView.brs"), "onMedia");
  assert.match(on, /m\.ids = invalid\n\s+if not m\.music then m\.ids = liveIds\(\[m\.items\]\)/);
});

test("YouTube lists its channels once a view, not again for each Videos load", async () => {
  const { readFileSync } = await import("node:fs");
  mkdirSync(join(root, "build/tests"), { recursive: true });
  // transport.brs's send and sendAll, recording the operations sent.
  writeFileSync(
    join(root, "build/tests/media-read-stub.brs"),
    `function mediaRead(chip as string, sort as string, channels as boolean) as object
    m.sent = []
    r = loadMedia({ kind: "youtube", chip: chip, sort: sort, reversed: false, profileId: "p1", genres: false, channels: channels, on: {} })
    return { sent: m.sent, channels: r.data.channels.Count(), items: r.data.items.Count() }
end function

function sendAll(op as string, params as object, query as object, max = 0 as integer, offset = 0 as dynamic) as object
    m.sent.Push(op + " " + query.sort)
    if op = "listYouTubeChannels" then return { ok: true, data: [{ id: "c1", videoCount: 2, unwatchedCount: 0 }], nextOffset: invalid, total: 1 }
    return { ok: true, data: [{ id: "v1" }, { id: "v2" }], nextOffset: invalid, total: 2 }
end function

function send(op as string, params = {} as object, query = {} as object, body = invalid as dynamic) as object
    return { ok: false }
end function
`,
  );
  // brs cannot parse work's try, which only the task thread runs.
  const task = readFileSync(join(root, "components/tasks/ApiTask.brs"), "utf8").replace(/^sub work\(\)[\s\S]*?^end sub$/m, "");
  writeFileSync(join(root, "build/tests/media-task.brs"), task);
  const v = brsValues(
    {
      first: 'mediaRead("videos", "newest", true)',
      again: 'mediaRead("videos", "newest", false)',
      latest: 'mediaRead("channels", "latest", false)',
    },
    ["build/tests/media-task.brs", "build/tests/media-read-stub.brs"],
  );
  assert.deepEqual(v.first.sent, ["listYouTubeChannels title", "listYouTubeVideos newest"]);
  assert.equal(v.first.channels, 1);
  assert.deepEqual(v.again.sent, ["listYouTubeVideos newest"], "the view keeps the channels it has");
  assert.equal(v.again.channels, 0);
  assert.deepEqual(v.latest.sent, ["listYouTubeChannels latest"], "the Channels view lists them once, in its sort");
  assert.equal(v.latest.items, 1);
});

test("a scan makes a Music view read its Genre menu again", () => {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  writeFileSync(
    join(root, "build/tests/media-scan-stub.brs"),
    `function scanArgs() as object
    m.top = { params: { kind: "music" } }
    m.global = { profileId: "p1" }
    m.view = "albums"
    m.sorts = { albums: "added" }
    m.reversed = {}
    m.genres = [{ id: "g1", name: "Rock" }]
    m.channels = []
    m.on = {}
    m.pick = invalid
    m.grid = invalid
    onOwed({ libraryVersion: true })
    return m.asked
end function

sub netDraw(name as string, args as object, handler as string)
    m.asked = args
end sub

sub watchedNow()
end sub

sub batchStop()
end sub
`,
  );
  const v = brsValues({ r: "scanArgs().genres" }, ["components/common/ui.brs", "components/views/MediaView.brs", "build/tests/media-scan-stub.brs"]);
  assert.equal(v.r, true);
});

test("MediaView asks for the channels only while it has none, and counts every video from them", async () => {
  const { readFileSync } = await import("node:fs");
  mkdirSync(join(root, "build/tests"), { recursive: true });
  writeFileSync(
    join(root, "build/tests/media-channels-stub.brs"),
    `function mediaArgs(had as object) as object
    m.top = { params: { kind: "youtube" } }
    m.global = { profileId: "p1" }
    m.view = "videos"
    m.sorts = { videos: "newest" }
    m.reversed = {}
    m.channels = had
    m.genres = []
    m.on = {}
    m.pick = invalid
    load()
    return m.asked
end function

sub netDraw(name as string, args as object, handler as string)
    m.asked = args
end sub

sub watchedNow()
end sub

sub batchStop()
end sub
`,
  );
  const v = brsValues({ none: "mediaArgs([]).channels", some: 'mediaArgs([{ id: "c1" }]).channels' }, [
    "components/common/ui.brs",
    "components/views/MediaView.brs",
    "build/tests/media-channels-stub.brs",
  ]);
  assert.equal(v.none, true);
  assert.equal(v.some, false);
  const view = readFileSync(join(root, "components/views/MediaView.brs"), "utf8");
  const on = /^sub onMedia\(.*?^end sub/ms.exec(view)[0];
  assert.match(on, /if r\.data\.channels\.Count\(\) > 0 then m\.channels = r\.data\.channels/);
  assert.match(on, /m\.all = r\.data\.all\s+(?:'[^\n]*\s+)*if m\.view = "videos" then m\.all = libraryVideoCount\(m\.channels\)/);
  const owed = /^sub onOwed\(.*?^end sub/ms.exec(view)[0];
  assert.match(owed, /if owed\.libraryVersion = true\s+m\.channels = \[\]\s+m\.genres = \[\]\s+end if/, "a scan lists them again");
});

test("a watch change naming a title a Grid or YouTube list holds reads it at once, any other under the minute rule", () => {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  writeFileSync(
    join(root, "build/tests/watch-names-stub.brs"),
    `function uiDropped(node as object, name as string) as boolean
    return false
end function

sub owe(what as string)
    GetGlobalAA().owed.Push(what)
end sub

sub watchedList(depends as boolean)
    GetGlobalAA().owed.Push("minute " + depends.ToStr())
end sub

sub watchedNow()
    GetGlobalAA().owed.Push("now")
end sub

sub batchStop()
end sub

sub loadShared()
    GetGlobalAA().owed.Push("shared")
end sub

sub netDraw(name as string, args as object, handler as string)
    GetGlobalAA().owed.Push("read " + name)
    GetGlobalAA().asked = args
end sub

function changeOf() as object
    return { getData: function() as object
            return { ids: { m1: true } }
        end function }
end function

function otherChange() as object
    return { getData: function() as object
            return { ids: { elsewhere: true } }
        end function }
end function

function gridWatch(view as string, change as object) as object
    m.owed = []
    m.view = view
    m.sort = "title"
    m.ids = { m1: true }
    onWatch(change)
    return m.owed
end function

function gridOwed(owed as object, view as string) as object
    m.owed = []
    m.view = view
    m.top = { params: { kind: "movie" } }
    m.global = { profileId: "p1" }
    onOwed(owed)
    return m.owed
end function

function mediaWatch(music as boolean, view as string, change as object) as object
    m.owed = []
    m.music = music
    m.view = view
    m.sorts = { videos: "newest", songs: "popular" }
    m.ids = { m1: true }
    onWatch(change)
    return m.owed
end function

function mediaOwed(owed as object) as object
    m.owed = []
    m.top = { params: { kind: "youtube" } }
    m.global = { profileId: "p1" }
    m.music = false
    m.view = "videos"
    m.sorts = { videos: "newest" }
    m.reversed = {}
    m.genres = []
    m.channels = []
    m.on = {}
    m.pick = invalid
    m.grid = { itemFocused: 3 }
    onOwed(owed)
    return { owed: m.owed, keep: m.asked.keep }
end function
`,
  );
  const grid = ["components/views/GridView.brs", "build/tests/watch-names-stub.brs"];
  const g = brsValues(
    {
      named: 'gridWatch("library", changeOf())',
      other: 'gridWatch("library", otherChange())',
      listing: 'gridWatch("playlists", changeOf())',
      owed: 'gridOwed({ watch: true }, "library")',
      playlistsOwed: 'gridOwed({ watch: true }, "playlists")',
      collectionsOwed: 'gridOwed({ watch: true }, "collections")',
      starred: 'gridOwed({ stateVersion: true }, "collections")',
    },
    grid,
  );
  assert.deepEqual(g.named, ["watch"], "a title the list holds is read at once");
  assert.deepEqual(g.other, ["minute true"], "another may move what the list follows");
  assert.deepEqual(g.listing, ["watch"], "a playlist or collection the listing holds is read at once");
  assert.deepEqual(g.owed, ["now", "read gridStates"], "the states are read, which serves the minute rule");
  assert.deepEqual(g.playlistsOwed, ["now", "read list", "shared"], "the playlists are listed again");
  assert.deepEqual(g.collectionsOwed, ["now", "read list"], "the collections are listed again");
  assert.deepEqual(g.starred, ["now", "read gridStates"], "a star reads the states, whatever the view");
  // A listing drawn, then a watch change naming an item deep inside one of its rows.
  writeFileSync(
    join(root, "build/tests/listed-watch-stub.brs"),
    `function listedWatch(view as string, change as object) as object
    m.owed = []
    m.view = view
    m.sort = "title"
    m.wide = view = "stations"
    m.width = 200
    m.artHeight = 300
    m.totals = {}
    m.empty = { text: "" }
    m.top = { params: { kind: "movie" } }
    m.grid = { content: invalid, itemFocused: -1 }
    fillListing([{ id: "s1", onAir: { now: { item: { id: "m1" } } } }])
    onWatch(change)
    return m.owed
end function

function batchMore() as boolean
    return false
end function

sub drawBar()
end sub

function uiPick(condition as boolean, yes as string, no as string) as string
    if condition then return yes
    return no
end function

function stationTile(x as object, width as integer, height as integer) as object
    return CreateObject("roSGNode", "ContentNode")
end function

sub listingPlaylistTile(root as object, x as object)
    root.CreateChild("ContentNode")
end sub
`,
  );
  const listed = brsValues(
    { stations: 'listedWatch("stations", changeOf())', playlists: 'listedWatch("playlists", changeOf())' },
    [...grid, "build/tests/listed-watch-stub.brs"],
  );
  assert.deepEqual(listed.stations, ["minute false"], "a station tile has no mark: what its programs do reads nothing at once");
  assert.deepEqual(listed.playlists, ["watch"], "a playlist tile has one");

  const view = readRoot("components/views/GridView.brs");
  assert.match(body(view, "fillListing"), /if m\.view <> "stations" then m\.ids = liveIds\(\[m\.items\]\)/, "a listing's ids are its own, a station's none");
  assert.match(body(view, "fill"), /m\.ids = m\.titleIds/, "the library's are its titles'");
  const media = ["components/views/MediaView.brs", "build/tests/watch-names-stub.brs"];
  const v = brsValues(
    {
      named: 'mediaWatch(false, "videos", changeOf())',
      other: 'mediaWatch(false, "videos", otherChange())',
      music: 'mediaWatch(true, "songs", changeOf())',
      owed: "mediaOwed({ watch: true })",
      starred: "mediaOwed({ stateVersion: true })",
      scanned: "mediaOwed({ libraryVersion: true })",
    },
    media,
  );
  assert.deepEqual(v.named, ["watch"]);
  assert.deepEqual(v.other, ["minute true"]);
  assert.deepEqual(v.music, ["minute true"], "a song's play is no mark on a tile");
  assert.deepEqual(v.owed.owed, ["now", "read media"]);
  assert.equal(v.owed.keep, 3, "the tile in focus stays");
  assert.deepEqual(v.starred, { owed: ["now", "read media"], keep: 3 }, "a star toggled keeps it too");
  assert.deepEqual(v.scanned, { owed: ["now", "read media"], keep: 3 }, "as a scan does");
  // A reload asks for the rows that reach the tile it keeps.
  assert.match(body(readRoot("components/tasks/ApiTask.brs"), "loadMedia"), /libraryMediaQuery\(a\.sort, a\.reversed = true, on, a\.keep, served\)/);
});

test("a grid lists its collections from one loader, as it lists playlists and stations", () => {
  const view = readRoot("components/views/GridView.brs");
  assert.equal(view.match(/listCollections/g).length, 1);
  assert.match(body(view, "loadCollections"), /netDraw\("list", \{ op: "listCollections"/);
});
