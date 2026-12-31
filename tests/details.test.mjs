// Each detail page offers its controls, and every one of them draws. What
// the controls and menus hold is tested in brs (controls_test, library_test,
// quality_test, together_test); these check that the pages wire them in.
import { test } from "node:test";
import assert from "node:assert/strict";
import { mkdirSync, readdirSync, readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { brsValues } from "./brs-eval.mjs";
import { body, readRoot } from "./helpers.mjs";

const root = new URL("..", import.meta.url).pathname;
const tasks = readdirSync(join(root, "components/tasks"))
  .filter((f) => f.endsWith(".brs"))
  .map((f) => readRoot(`components/tasks/${f}`))
  .join("\n");

const details = readRoot("components/views/DetailsView.brs");
const channel = readRoot("components/views/ChannelView.brs");
const video = readRoot("components/views/VideoView.brs");
const together = readRoot("components/common/together.brs");
const menu = readRoot("components/common/menu.brs");
const pages = {
  movie: body(details, "drawMovie"),
  episode: body(details, "drawEpisode"),
  show: body(details, "drawShow"),
  season: readRoot("components/views/SeasonView.brs"),
  video,
};

// A field notifies only when its value changes unless alwaysNotify is
// set, so a button whose text stays "" would never draw.
test("an icon-only button draws: Button's text notifies on every set", () => {
  const field = /<field id="text"[^>]*>/.exec(readRoot("components/widgets/Button.xml"))?.[0] ?? "";
  assert.match(field, /onChange="draw"/);
  assert.match(field, /alwaysNotify="true"/);
});

test("a movie's Add to playlist takes the edition chosen on its page", () => {
  assert.match(pages.movie, /if m\.edition <> invalid then more\.editionId = m\.edition\.id/);
});

test("every detail page has Play, Watched and Favorite", () => {
  for (const [page, source] of Object.entries(pages)) {
    assert.match(source, /uiButton\([^,]+, "play"/, page);
    assert.match(source, /watchedControl\(/, page);
    assert.match(source, /favoriteControl\(/, page);
  }
});

// A season's Play is on a line of its own, from the same ids.
test("a show, a season and a channel order their row by controlsButtonIds, with an icon-only Shuffle", () => {
  for (const [page, source] of [["show", pages.show], ["season", pages.season], ["channel", channel]]) {
    assert.match(source, page === "season" ? /controlsPlayRows\(/ : /controlsButtonIds\(/, page);
    assert.match(source, /uiButton\([^,]+, "shuffle", ""/, page);
  }
});

test("a movie, an episode and a video have More, whose menu the page composes from its target", () => {
  for (const [page, kind] of [["movie", "movie"], ["episode", "episode"], ["video", "video"]]) {
    assert.match(pages[page], /togetherRow\(/, page);
    assert.match(pages[page], new RegExp(`itemMenuPage\\([^,]+, enumKinds\\(\\)\\.${kind}\\b`), page);
  }
  // The page keeps Start over, Dismiss and Watch together's rows.
  assert.match(together, /\.act = togetherMore\b/);
  const more = body(together, "togetherMore");
  for (const call of ["togetherPlay(0)", "dismiss(m.tgItem)", "togetherSelect(id)"]) assert.ok(more.includes(call), call);
});

test("a movie offers its editions and audio tracks, an episode its audio tracks", () => {
  assert.match(pages.movie, /"Edition"/);
  for (const page of ["movie", "episode"]) assert.match(pages[page], /mediaRows\(\)/, page);
  for (const call of ["libraryAudioTracks(", "qualityMediaRows(", "libraryFactMenu(", "libraryAudioOptions("]) assert.ok(details.includes(call), call);
  const select = body(details, "onSelect");
  assert.match(select, /id = "audio"/);
  assert.match(select, /openAudio\(\)/);
  assert.match(body(details, "onAudioChosen"), /m\.audioTrackId = m\.audio\[/);
  assert.match(body(details, "onEditionChosen"), /m\.audioTrackId = invalid/, "another edition's file has its own tracks");
});

test("the chosen audio track is the one the player plays", () => {
  assert.match(readRoot("components/common/details.brs"), /\.audioTrackId = m\.audioTrackId/);
  assert.match(together, /\.audioTrackId = m\.audioTrackId/);
});

test("a video's channel opens its page", () => {
  assert.match(video, /uiPanel\([^,]+, "channel"/);
});

// Next and Previous are cards at the foot of the page, not buttons under Play.
test("a movie, an episode and a video show neighbor cards, with no Previous or Next buttons", () => {
  for (const page of ["movie", "episode", "video"]) assert.match(pages[page], /neighborCards\(/, page);
  for (const [name, source] of [["DetailsView", details], ["VideoView", video]]) {
    assert.doesNotMatch(source, /neighborRow\(|upNext/, name);
    assert.match(source, /m\.top\.navigate = m\.neighbors\[/, name);
  }
  const cards = body(readRoot("components/common/neighbors.brs"), "neighborCards");
  assert.match(cards, /uiPanel\([^,]+, n\.id/);
  assert.match(cards, /m\.layout\.Push\(ids\)/, "the remote reaches the cards");
  assert.match(body(video, "onKeyEvent"), /lift\(m\.current\)/, "a card or tile below the screen comes into view");
});

test("a movie, a show, a channel, an episode and a video have For in More, from the menu's one composer", () => {
  assert.match(body(menu, "itemMenuFor"), /controlsForOf\([^\n]*profileIsAdult\(m\.global\.me\.profiles, m\.global\.profileId\)\)/);
  assert.match(body(menu, "menuAct"), /controlsAudienceCall\(id, t\.markId\)/);
  assert.match(body(details, "onSelect"), /itemMenuPage\(item, enumKinds\(\)\.show\b/);
  assert.match(body(channel, "onKeyEvent"), /itemMenuFor\(t, m\.channel\)/);
  const load = body(tasks, "loadVideo");
  assert.match(load, /"getYouTubeChannel", \{ channelId: r\.data\.channelId \}/);
  assert.match(load, /d\.channel = /);
});

test("a season's menu, a neighbor episode's and a season page's episode's end with their show's For", () => {
  const onKey = body(details, "onKeyEvent");
  assert.match(onKey, /itemMenuSeason\(/);
  assert.match(onKey, /itemMenuFor\(t, m\.d\.item\)/, "a season tile on its show's page");
  assert.match(onKey, /itemMenuFor\(t, m\.d\.show\)/, "a neighbor episode");
  assert.match(body(pages.season, "onKeyEvent"), /itemMenuFor\(t, m\.d\.show\)/);
});

test("a channel's Favorite toggles the channel's star, which the channel's load reads", () => {
  assert.match(body(channel, "onChannel"), /m\.favorite = r\.data\.favorite/);
  assert.match(body(channel, "onKeyEvent"), /favoriteToggle\(enumKinds\(\)\.channel, m\.channel\.id\)/);
  assert.match(body(tasks, "loadChannel"), /favorite: favoriteOf\(a\.profileId, a\.channelId\)/);
  assert.match(readRoot("components/views/ChannelView.xml"), /common\/favorite\.brs/);
});

test("no More menu offers Audio; it is a row of the facts, for a file of several tracks", () => {
  for (const file of ["components/common/together.brs", "components/common/menu.brs", "components/lib/controls.brs", "components/lib/together.brs", "components/lib/favorite.brs"])
    assert.doesNotMatch(readRoot(file), /label: "Audio"/, file);
});

// A redraw clears the page and the menu with it; the page must not wait on
// a menu that is gone, or every key, Back too, goes to it.
test("a More menu a redraw removed no longer takes the keys", () => {
  const key = body(menu, "itemMenuKey");
  assert.match(key, /m\.menuNode\.getParent\(\) = invalid then m\.menuNode = invalid/);
  assert.match(key, /if m\.menuNode = invalid then return false/);
});

// OptionMenu reads start as its options are set, so start goes first.
test("a More or tile menu opens on its first row, not the For row in force", () => {
  assert.match(body(menu, "itemMenuShow"), /m\.menuNode\.start = 0[\s\S]*m\.menuNode\.options = /);
});

test("shuffle, repeat and stop are icon-only on Now playing", () => {
  const view = readRoot("components/views/NowPlayingView.brs");
  for (const id of ["shuffle", "repeat", "stop"]) {
    const calls = [...view.matchAll(new RegExp(`uiButton\\([^,]+, "${id}", ([^,]+),`, "g"))].map((m) => m[1]);
    assert.ok(calls.length > 0, id);
    for (const text of calls) assert.equal(text, '""', id);
  }
});

test("Home darkens the top of its hero art under the tab bar", () => {
  assert.match(readRoot("components/views/HomeView.brs"), /(\w+) = uiImage\([^,]+, "fade\.png"[^\n]*\n[\s\S]*?\1\.rotation = 3\.14/);
});

// A channel runs to thousands of videos; its pages are never read for two.
test("a video's neighbors are the server's, read in one request on every load", () => {
  const load = body(readRoot("components/tasks/ApiTask.brs"), "loadVideo");
  assert.match(load, /related = send\("getYouTubeVideoRelated", \{ videoId: a\.videoId \}\)\n\s+if related\.ok then d\.related = related\.data/);
  assert.doesNotMatch(load, /sendAll\(/);
});

test("a details answer like the one drawn redraws nothing", () => {
  const on = body(readRoot("components/common/details.brs"), "onDetails");
  assert.match(on, /answer = FormatJson\(d\)\s+if answer <> "" and answer = m\.answer then return\s+m\.answer = answer\s+m\.d = d\s+redraw\(\)/);
  assert.match(on, /if not r\.ok\s+'[^\n]*\n\s+if m\.d <> invalid then return/, "a failure leaves a drawn page, with its answer");
});

test("a redraw keeps each list's place, over the place the draw jumps to", async () => {
  const { mkdirSync, writeFileSync } = await import("node:fs");
  const { brsValues } = await import("./brs-eval.mjs");
  mkdirSync(join(root, "build/tests"), { recursive: true });
  // As SeasonView's draw: a list of six that jumps to its Play target, 4,
  // and a related shelf of three. brs has no MarkupList or RowList.
  writeFileSync(
    join(root, "build/tests/details-stub.brs"),
    `sub draw()
    list = CreateObject("roSGNode", "Node")
    list.addFields({ itemFocused: 0, jumpToItem: -1, content: shelf(6) })
    list.jumpToItem = 4
    m.controls.list = list
    rows = CreateObject("roSGNode", "Node")
    content = CreateObject("roSGNode", "ContentNode")
    content.appendChild(shelf(3))
    rows.addFields({ rowItemFocused: [0, 0], jumpToRowItem: [], content: content })
    m.controls.related0 = rows
    m.current = "list"
end sub

function shelf(n as integer) as object
    c = CreateObject("roSGNode", "ContentNode")
    for i = 1 to n
        c.CreateChild("ContentNode")
    end for
    return c
end function

function redrawnAt(item as integer, row as object) as object
    m.top = CreateObject("roSGNode", "Group")
    m.controls = invalid
    redraw()
    m.controls.list.itemFocused = item
    m.controls.related0.rowItemFocused = row
    redraw()
    return { item: m.controls.list.jumpToItem, row: m.controls.related0.jumpToRowItem }
end function
`,
  );
  const v = brsValues({ moved: "redrawnAt(1, [0, 2])", top: "redrawnAt(0, [0, 0])", gone: "redrawnAt(9, [0, 5])" }, [
    "components/common/ui.brs",
    "components/common/details.brs",
    "build/tests/details-stub.brs",
  ]);
  assert.deepEqual(v.moved, { item: 1, row: [0, 2] });
  assert.deepEqual(v.top.item, 0, "the top of the list is a place too");
  assert.deepEqual(v.gone, { item: 4, row: [] }, "a place the new list lacks leaves the draw's");
});

test("a page's shelf shows are read for their watch marks, which remake only the show tiles in place", async () => {
  const { mkdirSync, writeFileSync } = await import("node:fs");
  const { brsValues } = await import("./brs-eval.mjs");
  mkdirSync(join(root, "build/tests"), { recursive: true });
  // netDraw and netDrop record what the page asks; a shelf is a RowList's
  // content, which brs lacks.
  writeFileSync(
    join(root, "build/tests/details-marks-stub.brs"),
    `sub netDraw(name as string, args as object, handler as string)
    m.asked.Push({ name: name, args: args, handler: handler })
end sub

sub netDrop(handler as string)
    m.dropped.Push(handler)
end sub

function shows(shelves as dynamic) as object
    m.global = { profileId: "p1" }
    m.asked = []
    m.dropped = []
    m.related = shelves
    shelfMarks()
    return { asked: m.asked, dropped: m.dropped }
end function

function movie() as object
    return { id: "m1", kind: "movie", parsedTitle: "Movie" }
end function

function show(id as string) as object
    return { id: id, kind: "show", parsedTitle: id }
end function

function answered(ok as boolean) as object
    m.d = { states: {} }
    m.shelfProgress = {}
    m.related = [{ items: [show("sh1"), movie(), show("sh2")] }]
    row = CreateObject("roSGNode", "ContentNode")
    for each item in m.related[0].items
        row.appendChild(shelfTile(item))
    end for
    content = CreateObject("roSGNode", "ContentNode")
    content.appendChild(row)
    rows = CreateObject("roSGNode", "Node")
    rows.addFields({ content: content })
    m.controls = { related0: rows }
    drawn = [row.getChild(0), row.getChild(1), row.getChild(2)]
    m.answer = { ok: ok, data: { progress: { sh1: { showId: "sh1", seasons: 1, episodes: 5, unwatched: 0, inProgress: false } } } }
    onShelfMarks({ getData: answerData })
    tiles = []
    for i = 0 to 2
        t = row.getChild(i)
        tiles.Push({ remade: not t.isSameNode(drawn[i]), step: t.watchStep })
    end for
    return { tiles: tiles, count: row.getChildCount(), kept: m.shelfProgress }
end function

function answerData() as object
    return GetGlobalAA().answer
end function

' A redraw of the same answer, as a choice of track or edition makes, reads nothing again.
function redrawn(again as string) as object
    m.answer = "drawn"
    shows([{ items: [show("sh1")] }])
    m.answer = again
    return shows([{ items: [show("sh1")] }])
end function
`,
  );
  const two = "[{ items: [show(\"sh1\"), movie(), show(\"sh2\"), show(\"sh1\")] }, { items: [show(\"sh3\")] }]";
  const v = brsValues(
    {
      shows: `shows(${two})`,
      movies: "shows([{ items: [movie()] }])",
      none: "shows(invalid)",
      read: "answered(true)",
      failed: "answered(false)",
      same: 'redrawn("drawn")',
      fresh: 'redrawn("new")',
    },
    ["components/common/ui.brs", "components/common/tiles.brs", "components/views/DetailsView.brs", "build/tests/details-marks-stub.brs"],
  );
  assert.deepEqual(v.shows.asked, [{ name: "decor", args: { profileId: "p1", items: [], shows: ["sh1", "sh2", "sh3"] }, handler: "onShelfMarks" }], "one read of each shelf show, once");
  assert.deepEqual(v.same.asked, [], "a redraw of the answer read for asks nothing");
  assert.equal(v.fresh.asked.length, 1, "a new answer reads its shelf shows again");
  for (const none of [v.movies, v.none]) {
    assert.deepEqual(none.asked, [], "no read without a show on a shelf");
    assert.deepEqual(none.dropped, ["onShelfMarks"], "and the one in flight from the last draw is dropped");
  }
  const [read, kept, tail] = v.read.tiles;
  assert.equal(read.remade, true, "a show with its progress is remade");
  assert.equal(read.step, 100, "with its watch mark");
  assert.equal(kept.remade, false, "a movie's tile stays");
  assert.equal(tail.remade, false, "so does a show the read had no progress for");
  assert.equal(v.read.count, 3);
  assert.deepEqual(Object.keys(v.read.kept), ["sh1"]);
  assert.ok(v.failed.tiles.every((t) => !t.remade), "a failed read leaves the shelf as it was");
  const draw = body(details, "draw");
  assert.match(draw, /lift\(m\.liftFor\)\n\s+shelfMarks\(\)\nend sub/, "asked once the page has drawn");
  assert.match(body(details, "relatedRows"), /shelfTile\(item\)/, "a redraw draws the marks already read");
});

test("a details read for watch changes alone reads only states; a full read lists the episodes and asks for the verdict", async () => {
  const { mkdirSync, writeFileSync } = await import("node:fs");
  const { brsValues } = await import("./brs-eval.mjs");
  mkdirSync(join(root, "build/tests"), { recursive: true });
  // transport.brs's send and sendAll, recording the operations sent.
  writeFileSync(
    join(root, "build/tests/details-read-stub.brs"),
    `function detailsRead(itemId as string, kept as boolean) as object
    m.sent = []
    r = loadDetails({ itemId: itemId, profileId: "p1", kept: kept })
    keys = r.data.Keys()
    keys.Sort()
    return { sent: m.sent, keys: keys }
end function

function send(op as string, params = {} as object, query = {} as object, body = invalid as dynamic) as object
    m.sent.Push(op)
    if op = "getItem" then return { ok: true, data: stubItems()[params.itemId] }
    return { ok: true, data: { items: [] } }
end function

function sendAll(op as string, params as object, query as object, max = 0 as integer, offset = 0 as dynamic) as object
    m.sent.Push(op)
    if op = "listItems" and query.parentId = "sh1" then return { ok: true, data: [stubItems().se1] }
    if op = "listItems" then return { ok: true, data: [stubItems().e1] }
    return { ok: true, data: [] }
end function

function checkedSnapshot(options as object) as object
    return {}
end function

function stubItems() as object
    return { m1: { id: "m1", kind: "movie" }, sh1: { id: "sh1", kind: "show" }, se1: { id: "se1", kind: "season", parentId: "sh1", seasonNumber: 1 }, e1: { id: "e1", kind: "episode", parentId: "se1" } }
end function
`,
  );
  const ids = ["m1", "e1", "se1", "sh1"];
  const exprs = {};
  for (const id of ids) {
    exprs[`${id}Kept`] = `detailsRead("${id}", true)`;
    exprs[`${id}Full`] = `detailsRead("${id}", false)`;
  }
  // brs cannot parse work's try, which only the task thread runs.
  const task = readFileSync(join(root, "components/tasks/ApiTask.brs"), "utf8").replace(/^sub work\(\)[\s\S]*?^end sub$/m, "");
  writeFileSync(join(root, "build/tests/details-task.brs"), task);
  const v = brsValues(exprs, ["build/tests/details-task.brs", "build/tests/details-read-stub.brs"]);
  const statesOnly = new Set(["getItem", "listWatchStates", "getWatchState", "getShowProgress"]);
  for (const id of ids) {
    const kept = v[`${id}Kept`];
    assert.deepEqual(
      kept.sent.filter((op) => !statesOnly.has(op)),
      [],
      id,
    );
    assert.ok(kept.keys.includes("kept") && kept.keys.includes("states"), id);
    for (const key of ["seasons", "episodes", "playability", "credits", "related", "files"]) assert.ok(!kept.keys.includes(key), `${id} ${key}`);
    const full = v[`${id}Full`];
    assert.ok(!full.keys.includes("kept") && !full.keys.includes("next"), id);
  }
  for (const id of ["m1", "e1"]) assert.ok(v[`${id}Full`].sent.includes("checkPlayability"), id);
  for (const id of ["se1", "sh1"]) assert.ok(v[`${id}Full`].sent.includes("listItems"), id);
});

test("a page reads only states for watch changes alone, and draws them over the rest it holds", async () => {
  const { mkdirSync, writeFileSync } = await import("node:fs");
  const { brsValues } = await import("./brs-eval.mjs");
  mkdirSync(join(root, "build/tests"), { recursive: true });
  // A season page drawn from a full read; netDraw records the read asked.
  writeFileSync(
    join(root, "build/tests/details-kept-stub.brs"),
    `function asked(owed as object, answered as boolean, inFlight as boolean) as object
    m.top = CreateObject("roSGNode", "Group")
    m.top.addFields({ params: { item: { id: "se1" } } })
    m.global = { profileId: "p1" }
    m.netTasks = {}
    if inFlight then m.netTasks.onDetails = {}
    m.answer = invalid
    if answered then m.answer = "{}"
    onOwed(owed)
    return m.asked
end function

function merged() as object
    m.top = CreateObject("roSGNode", "Group")
    m.d = { item: { id: "se1", name: "old" }, seasons: [{ id: "se1" }], episodes: { se1: [{ id: "e1" }] }, states: {}, favorite: true }
    m.answer = FormatJson(m.d)
    m.drawn = 0
    onDetails({ getData: keptAnswer })
    return { d: m.d, drawn: m.drawn }
end function

function failedReload(drawn as boolean) as object
    m.top = CreateObject("roSGNode", "Group")
    m.top.CreateChild("Group")
    m.d = invalid
    m.answer = invalid
    if drawn
        m.d = { item: { id: "se1" } }
        m.answer = FormatJson(m.d)
    end if
    onDetails({ getData: failedAnswer })
    return { drawn: m.d <> invalid, answer: m.answer <> invalid, children: m.top.getChildCount() }
end function

function failedAnswer() as object
    return { ok: false, message: "down" }
end function

function keptAnswer() as object
    return { ok: true, data: { kept: true, item: { id: "se1", name: "new" }, states: { e1: { watched: true } }, progress: invalid } }
end function

sub netDraw(name as string, args as object, handler as string)
    m.asked = args
end sub

sub draw()
    m.drawn = m.drawn + 1
end sub
`,
  );
  const v = brsValues(
    {
      watch: "asked({ watch: true }, true, false)",
      version: "asked({ watch: true, stateVersion: true }, true, false)",
      first: "asked({ watch: true }, false, false)",
      flight: "asked({ watch: true }, true, true)",
      merged: "merged()",
      failedDrawn: "failedReload(true)",
      failedFirst: "failedReload(false)",
    },
    ["components/common/ui.brs", "components/common/details.brs", "build/tests/details-kept-stub.brs"],
  );
  assert.deepEqual(v.watch, { itemId: "se1", profileId: "p1", kept: true });
  assert.equal(v.version.kept, undefined, "a counter can stand for a resync");
  assert.equal(v.first.kept, undefined, "no full read drawn");
  assert.equal(v.flight.kept, undefined, "a full read in flight would be dropped");
  assert.equal(v.merged.drawn, 1);
  assert.deepEqual(v.merged.d.seasons, [{ id: "se1" }]);
  assert.deepEqual(v.merged.d.episodes, { se1: [{ id: "e1" }] });
  assert.equal(v.merged.d.item.name, "new");
  assert.deepEqual(v.merged.d.states, { e1: { watched: true } });
  assert.equal(v.merged.d.favorite, true);
  assert.equal(v.merged.d.kept, undefined);
  assert.deepEqual(v.failedDrawn, { drawn: true, answer: true, children: 1 }, "a failed reload leaves the drawn page, and what answers it");
  assert.deepEqual(v.failedFirst, { drawn: false, answer: false, children: 1 }, "a failed first read draws the error alone");
});

test("Cast and Crew list every person in a row that scrolls, each opening their page", async () => {
  const { mkdirSync, writeFileSync } = await import("node:fs");
  const { brsValues } = await import("./brs-eval.mjs");
  const row = body(details, "peopleRow");
  assert.match(row, /CreateChild\("RowList"\)/);
  assert.match(row, /\.itemComponentName = "PersonItem"/);
  assert.match(row, /observeFieldScoped\("rowItemSelected", "onPerson"\)/);
  assert.match(body(details, "onPerson"), /m\.top\.navigate = \{ to: "details", view: "PersonView", person: \{ id: c\.personId, name: c\.name \} \}/);
  mkdirSync(join(root, "build/tests"), { recursive: true });
  writeFileSync(
    join(root, "build/tests/people-stub.brs"),
    `function people(n as integer) as object
    m.global = { server: "https://media.example" }
    list = []
    for i = 1 to n
        ' Ids end in hex, as the server's do.
        list.Push({ personId: "a" + i.ToStr(), name: "Person " + i.ToStr(), character: "Role " + i.ToStr() })
    end for
    row = peopleContent(list, "character").getChild(0)
    last = row.getChild(row.getChildCount() - 1)
    return { count: row.getChildCount(), title: last.title, field: last.shortDescriptionLine1, id: last.itemId }
end function
`,
  );
  const v = brsValues({ twelve: "people(12)" }, ["components/common/ui.brs", "components/views/DetailsView.brs", "build/tests/people-stub.brs"]);
  assert.deepEqual(v.twelve, { count: 12, title: "Person 12", field: "Role 12", id: "a12" });
});

test("the page's bottom is measured once a draw, not on every arrow", () => {
  const neighbors = readRoot("components/common/neighbors.brs");
  assert.doesNotMatch(body(neighbors, "lift"), /localBoundingRect/);
  assert.match(body(neighbors, "liftPageBottom"), /if m\.liftPage = invalid or not m\.liftPage\.first\.isSameNode\(first\)\n\s+page = m\.top\.localBoundingRect\(\)/);
});

test("Add to station asks only the stations of the item's kind", () => {
  assert.match(body(readRoot("components/common/adding.brs"), "addOpen"), /netLoad\("list", \{ op: "listStations", params: \{\}, query: \{ kind: kind \} \}, "onAddLists"\)/);
});

test("a menu that loaded opens only while focus is still in its view", () => {
  assert.match(body(menu, "itemMenuShow"), /^sub itemMenuShow\(\)\n(?:\s+'[^\n]*\n)*\s+if not m\.top\.isInFocusChain\(\)\n\s+m\.menuTarget = invalid\n\s+return\n\s+end if/);
  assert.match(body(readRoot("components/common/adding.brs"), "onAddLists"), /^sub onAddLists\(event as object\)\n(?:\s+'[^\n]*\n)*\s+if not m\.top\.isInFocusChain\(\)\n\s+m\.addTarget = invalid\n\s+return\n\s+end if/);
});

test("an adult's playlist More adds its items to a playlist or a station, as tvOS does", () => {
  const more = body(readRoot("components/views/PlaylistView.brs"), "moreTarget");
  assert.match(more, /t\.addIds = playlistAddIds\(m\.entries, m\.rows, m\.music\)\n(?:.*\n)?\s+t\.addable = itemMenuAdds\(\) and t\.addIds\.Count\(\) > 0/);
  assert.match(more, /if m\.music and batchMore\(\) then t\.addRest = m\.batch\.rest/, "a music playlist's entries not yet loaded are read for the add");
});

// The server takes at most 2000 entries a call; Apple sends the rest in
// consecutive calls, as here.
test("a playlist's items go in batches of 2000, its unloaded entries read first", async () => {
  const { mkdirSync, writeFileSync } = await import("node:fs");
  const { brsValues } = await import("./brs-eval.mjs");
  mkdirSync(join(root, "build/tests"), { recursive: true });
  writeFileSync(
    join(root, "build/tests/adding-stub.brs"),
    `sub netCall(op as string, params as object, query as object, body as dynamic, handler as string)
    m.sent.Push({ op: op, playlistId: params.playlistId, count: body.entries.Count(), first: body.entries[0].itemId, handler: handler })
end sub

sub netLoad(name as string, args as object, handler as string)
    m.loads.Push({ name: name, args: args, handler: handler })
end sub

sub netWrote(event as object)
end sub

function okAnswer() as object
    return { ok: true, data: {} }
end function

function restAnswer() as object
    return { ok: true, data: [{ song: { id: "b" } }, { video: { id: "v" } }] }
end function

function begun(t as object) as object
    m.global = { profileId: "p1" }
    m.sent = []
    m.loads = []
    m.addTarget = t
    addEntry("p9", "Mix")
    return { sent: m.sent, loads: m.loads }
end function

function many() as object
    ids = []
    for i = 0 to 2000
        ids.Push("i" + i.ToStr())
    end for
    begun({ addIds: ids })
    before = m.sent.Count()
    ' The notice once all are added is a dialog, which brs cannot make.
    onAdded({ getData: okAnswer })
    return { before: before, sent: m.sent, left: m.addFrom >= m.addIds.Count() }
end function

function rest() as object
    begun({ addIds: ["a"], addRest: { op: "listPlaylistEntries", params: {}, query: {}, offset: 1 } })
    before = m.sent.Count()
    onAddRest({ getData: restAnswer })
    return { before: before, loads: m.loads, sent: m.sent }
end function
`,
  );
  const v = brsValues({ many: "many()", rest: "rest()" }, ["components/common/adding.brs", "build/tests/adding-stub.brs"]);
  const call = (count, first) => ({ op: "addPlaylistEntries", playlistId: "p9", count, first, handler: "onAdded" });
  assert.equal(v.many.before, 1, "one call before it answers");
  assert.deepEqual(v.many.sent, [call(2000, "i0"), call(1, "i2000")], "the first 2000, the rest once those are added");
  assert.equal(v.many.left, true, "nothing after them");
  assert.equal(v.rest.before, 0, "nothing added before the rest is read");
  assert.deepEqual(v.rest.loads, [{ name: "rest", args: { op: "listPlaylistEntries", params: {}, query: {}, offset: 1 }, handler: "onAddRest" }]);
  assert.deepEqual(v.rest.sent, [{ op: "addPlaylistEntries", playlistId: "p9", count: 2, first: "a", handler: "onAdded" }], "the songs loaded and those read");
});

// As tvOS: Watch Together opens from a details page's More, never a tile's
// menu, where a show with no next episode would open one on the show.
test("a tile's menu offers no Watch Together; a season page's More does", () => {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  writeFileSync(
    join(root, "build/tests/tile-together-stub.brs"),
    `function tileReady() as boolean
    m.global = { me: { profiles: [{ id: "p1", kind: "adult" }] }, profileId: "p1" }
    return true
end function

function rowIds(t as object) as object
    ids = []
    for each r in controlsMenu(t)
        ids.Push(r.id)
    end for
    return ids
end function
`,
  );
  const v = brsValues(
    {
      ready: "tileReady()",
      movie: 'rowIds(itemMenuTitle({ id: "m1", kind: "movie", title: "Film" }, {}, {}))',
      show: 'rowIds(itemMenuTitle({ id: "sh1", kind: "show", title: "Show" }, {}, { sh1: { inProgress: false, unwatched: 0, episodes: 5 } }))',
      season: 'rowIds(itemMenuSeason({ id: "s1", kind: "season", title: "Season 1" }, [{ id: "e1" }], {}))',
      video: 'rowIds(itemMenuVideo({ id: "v1", title: "Clip", channelId: "c1", channelTitle: "Chan", positionMs: 0, watched: false }))',
    },
    ["components/common/menu.brs", "build/tests/tile-together-stub.brs"],
  );
  for (const kind of ["movie", "show", "season", "video"]) {
    assert.ok(v[kind].includes("play"), kind);
    assert.ok(!v[kind].includes("together"), kind);
  }
  assert.match(body(pages.season, "onKeyEvent"), /m\.current = "more"\n\s+t = itemMenuSeason\(m\.d\.item, m\.episodes, m\.d\.states\)\n\s+t\.top = false\n\s+t\.together = true\n/);
});
