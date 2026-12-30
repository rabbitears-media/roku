// Each detail page offers its controls, and every one of them draws. What
// the controls and menus hold is tested in brs (controls_test, library_test,
// quality_test, together_test); these check that the pages wire them in.
import { test } from "node:test";
import assert from "node:assert/strict";
import { readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";

const root = new URL("..", import.meta.url).pathname;
const read = (file) => readFileSync(join(root, file), "utf8");
const body = (source, name) => new RegExp(`^(?:sub|function) ${name}\\(.*?^end (?:sub|function)`, "ms").exec(source)?.[0] ?? "";
const tasks = readdirSync(join(root, "components/tasks"))
  .filter((f) => f.endsWith(".brs"))
  .map((f) => read(`components/tasks/${f}`))
  .join("\n");

const details = read("components/views/DetailsView.brs");
const channel = read("components/views/ChannelView.brs");
const video = read("components/views/VideoView.brs");
const together = read("components/common/together.brs");
const menu = read("components/common/menu.brs");
const pages = {
  movie: body(details, "drawMovie"),
  episode: body(details, "drawEpisode"),
  show: body(details, "drawShow"),
  season: read("components/views/SeasonView.brs"),
  video,
};

// A field notifies only when its value changes unless alwaysNotify is
// set, so a button whose text stays "" would never draw.
test("an icon-only button draws: Button's text notifies on every set", () => {
  const field = /<field id="text"[^>]*>/.exec(read("components/widgets/Button.xml"))?.[0] ?? "";
  assert.match(field, /onChange="draw"/);
  assert.match(field, /alwaysNotify="true"/);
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
  assert.match(read("components/common/details.brs"), /\.audioTrackId = m\.audioTrackId/);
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
  const cards = body(read("components/common/neighbors.brs"), "neighborCards");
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
  assert.match(read("components/views/ChannelView.xml"), /common\/favorite\.brs/);
});

test("no More menu offers Audio; it is a row of the facts, for a file of several tracks", () => {
  for (const file of ["components/common/together.brs", "components/common/menu.brs", "components/lib/controls.brs", "components/lib/together.brs", "components/lib/favorite.brs"])
    assert.doesNotMatch(read(file), /label: "Audio"/, file);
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
  const view = read("components/views/NowPlayingView.brs");
  for (const id of ["shuffle", "repeat", "stop"]) {
    const calls = [...view.matchAll(new RegExp(`uiButton\\([^,]+, "${id}", ([^,]+),`, "g"))].map((m) => m[1]);
    assert.ok(calls.length > 0, id);
    for (const text of calls) assert.equal(text, '""', id);
  }
});

test("Home darkens the top of its hero art under the tab bar", () => {
  assert.match(read("components/views/HomeView.brs"), /(\w+) = uiImage\([^,]+, "fade\.png"[^\n]*\n[\s\S]*?\1\.rotation = 3\.14/);
});

// A channel runs to thousands of videos; its pages are never read for two.
test("a video's neighbors are the server's, read in one request on every load", () => {
  const load = body(read("components/tasks/ApiTask.brs"), "loadVideo");
  assert.match(load, /related = send\("getYouTubeVideoRelated", \{ videoId: a\.videoId \}\)\n\s+if related\.ok then d\.related = related\.data/);
  assert.doesNotMatch(load, /sendAll\(/);
});

test("a details answer like the one drawn redraws nothing", () => {
  const on = body(read("components/common/details.brs"), "onDetails");
  assert.match(on, /answer = FormatJson\(r\.data\)\s+if answer <> "" and answer = m\.answer then return\s+m\.answer = answer\s+m\.d = r\.data\s+redraw\(\)/);
  assert.match(on, /if not r\.ok\s+m\.answer = invalid/, "a failure clears the page, so the next answer draws");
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
