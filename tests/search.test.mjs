// Search's Options key opens the menu Music's Songs view opens on a song;
// OK and Play on a result play it alone, never the results after it.
import { test } from "node:test";
import assert from "node:assert/strict";
import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { brsValues } from "./brs-eval.mjs";

const root = new URL("..", import.meta.url).pathname;

test("the options key on a song in Search opens that song's menu", () => {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  // SearchView's state with one Songs row focused; netLoad records the
  // menu's first request, the song's star, instead of sending it.
  writeFileSync(
    join(root, "build/tests/search-stub.brs"),
    `function searchOptions(kind as string, item as object) as object
    m.global = { me: { profiles: [{ id: "p1", kid: false }] }, profileId: "p1" }
    m.current = "results"
    m.sections = [{ kind: kind, items: [item] }]
    m.results = { rowItemFocused: [0, 0] }
    m.states = {}
    m.progress = {}
    m.menuNode = invalid
    m.menuTarget = invalid
    m.loaded = invalid
    taken = sectionsMenuKey("options")
    return { taken: taken, target: m.menuTarget, loaded: m.loaded }
end function

sub netLoad(name as string, args as object, callback as string)
    m.loaded = { name: name, args: args, callback: callback }
end sub
`,
  );
  const song = '{ id: "s1", title: "Song", artistId: "a1", artistName: "Artist", albumId: "b1", albumTitle: "Album", albumArtistId: "a2" }';
  const v = brsValues({ r: `searchOptions("songs", ${song})`, songs: `itemMenuOf("songs", ${song})` }, [
    "components/common/ui.brs",
    "components/common/menu.brs",
    "components/common/sections.brs",
    "build/tests/search-stub.brs",
  ]);
  assert.equal(v.r.taken, true);
  assert.equal(v.r.target.kind, "song");
  assert.equal(v.r.target.item.id, "s1");
  assert.deepEqual(v.r.target.artist, v.songs.artist);
  assert.deepEqual(v.r.target.album, v.songs.album);
  assert.deepEqual(v.r.loaded, { name: "favorite", args: { profileId: "p1", itemId: "s1" }, callback: "onItemMenuFavorite" });
});

test("a search result plays alone: OK plays a song and opens the rest, Play plays the one focused, a channel as its page does", () => {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  // SearchView's state with one row of two results, the second focused.
  writeFileSync(
    join(root, "build/tests/search-pick-stub.brs"),
    `function searchKey(kind as string, items as object, key as string) as object
    m.global = { me: { profiles: [{ id: "p1", kid: false }] }, profileId: "p1", music: {} }
    m.top = {}
    m.from = "Search"
    m.current = "results"
    m.sections = [{ kind: kind, items: items }]
    m.results = { rowItemFocused: [0, 1] }
    m.states = {}
    m.progress = {}
    m.menuNode = invalid
    if key = "OK"
        onPick({ getData: secondResult })
        taken = true
    else
        taken = sectionsMenuKey(key)
    end if
    return { taken: taken, navigate: m.top.navigate, music: m.global.music.command, loaded: m.top.loaded }
end function

function secondResult() as object
    return [0, 1]
end function

sub netLoad(name as string, args as object, callback as string)
    m.top.loaded = { name: name, args: args, callback: callback }
end sub

sub netCall(op as string, params as object, query as object, body as dynamic, callback as string)
end sub
`,
  );
  const song = (id) => `{ id: "${id}", title: "Song", artistId: "a1", artistName: "Artist", albumId: "b1", albumTitle: "Album", albumArtistId: "a1" }`;
  const songs = `[${song("s1")}, ${song("s2")}]`;
  const movie = '{ id: "m2", kind: "movie", title: "Film" }';
  const episode = '{ id: "e2", kind: "episode", title: "Pilot", parentId: "se1", showId: "sh1" }';
  const video = '{ id: "v2", title: "Clip", channelId: "ch1", channelTitle: "Chan", positionMs: 0, watched: false }';
  const two = (x) => `[{ id: "x1" }, ${x}]`;
  const v = brsValues(
    {
      okSong: `searchKey("songs", ${songs}, "OK")`,
      okMovie: `searchKey("movies", ${two(movie)}, "OK")`,
      okEpisode: `searchKey("shows", ${two(episode)}, "OK")`,
      okVideo: `searchKey("videos", ${two(video)}, "OK")`,
      playSong: `searchKey("songs", ${songs}, "play")`,
      playMovie: `searchKey("movies", ${two(movie)}, "play")`,
      playEpisode: `searchKey("shows", ${two(episode)}, "play")`,
      playVideo: `searchKey("videos", ${two(video)}, "play")`,
      playChannel: `searchKey("channels", ${two('{ id: "ch2", title: "Chan", unwatchedCount: 0 }')}, "play")`,
    },
    ["components/common/ui.brs", "components/common/menu.brs", "components/common/sections.brs", "build/tests/search-pick-stub.brs"],
  );
  assert.equal(v.okSong.navigate, null, "a song has no page");
  assert.deepEqual(
    v.okSong.music.songs.map((s) => s.id),
    ["s2"],
    "the song alone, never the other results",
  );
  assert.equal(v.okSong.music.index, 0);
  assert.deepEqual(v.okMovie.navigate, { to: "details", item: { id: "m2", kind: "movie", title: "Film" } });
  assert.deepEqual(v.okEpisode.navigate.item.id, "e2");
  assert.equal(v.okEpisode.navigate.to, "details");
  assert.deepEqual(v.okVideo.navigate.view, "VideoView");
  for (const k of ["okMovie", "okEpisode", "okVideo"]) assert.equal(v[k].music, null, k);
  assert.deepEqual(
    v.playSong.music.songs.map((s) => s.id),
    ["s2"],
  );
  assert.equal(v.okSong.music.from, "Search");
  assert.equal(v.playSong.music.from, "Search", "from Search, as OK plays it, never from its album");
  assert.deepEqual(v.playMovie.navigate, { to: "player", item: { id: "m2", kind: "movie", title: "Film" }, alone: true }, "no queue of the other results, and nothing after it");
  assert.deepEqual(Object.keys(v.playEpisode.navigate).sort(), ["alone", "item", "to"]);
  assert.equal(v.playEpisode.navigate.alone, true, "never on to the next episode");
  assert.equal(v.playEpisode.navigate.item.id, "e2");
  assert.deepEqual(Object.keys(v.playVideo.navigate).sort(), ["alone", "item", "to"]);
  assert.equal(v.playVideo.navigate.item.id, "v2");
  assert.equal(v.playChannel.taken, true, "a channel's page Play, never the music's toggle");
  assert.deepEqual(v.playChannel.loaded, { name: "channelPlay", args: { channelId: "ch2" }, callback: "onItemMenuChannel" });
});

test("a show, season or channel played from Search plays one episode or video and stops", () => {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  writeFileSync(
    join(root, "build/tests/search-alone-stub.brs"),
    `' Play on the only result, then the load answered with data.
function searchPlayAnswer(kind as string, x as object, data as object) as object
    m.global = { me: { profiles: [{ id: "p1", kid: false }] }, profileId: "p1", music: {} }
    m.top = {}
    m.current = "results"
    m.sections = [{ kind: kind, items: [x] }]
    m.results = { rowItemFocused: [0, 0] }
    m.states = {}
    m.progress = {}
    m.menuNode = invalid
    sectionsMenuKey("play")
    GetGlobalAA().answerData = data
    callback = m.top.loaded.callback
    if callback = "onItemMenuEpisodes" then onItemMenuEpisodes({ getData: answered })
    if callback = "onItemMenuChannel" then onItemMenuChannel({ getData: answered })
    return m.top.navigate
end function

' The same target played from a tile outside Search.
function tilePlayAnswer(t as object, data as object) as object
    m.global = { me: { profiles: [{ id: "p1", kid: false }] }, profileId: "p1", music: {} }
    m.top = {}
    itemMenuPlay(t)
    GetGlobalAA().answerData = data
    callback = m.top.loaded.callback
    if callback = "onItemMenuEpisodes" then onItemMenuEpisodes({ getData: answered })
    if callback = "onItemMenuChannel" then onItemMenuChannel({ getData: answered })
    return m.top.navigate
end function

function answered() as object
    return { ok: true, data: GetGlobalAA().answerData }
end function

sub netLoad(name as string, args as object, callback as string)
    m.top.loaded = { name: name, args: args, callback: callback }
end sub

sub netCall(op as string, params as object, query as object, body as dynamic, callback as string)
end sub
`,
  );
  const episodes = '{ episode: { id: "e1", seasonNumber: 1 } }';
  const channel = '{ channel: { id: "c1" }, videos: [{ id: "v1" }], resume: invalid }';
  const v = brsValues(
    {
      show: `searchPlayAnswer("shows", { id: "sh1", kind: "show", title: "Show" }, ${episodes})`,
      season: `searchPlayAnswer("shows", { id: "se1", kind: "season", title: "Season 1", showId: "sh1" }, ${episodes})`,
      channel: `searchPlayAnswer("channels", { id: "c1", title: "Chan", unwatchedCount: 0 }, ${channel})`,
      tileShow: `tilePlayAnswer(itemMenuTitle({ id: "sh1", kind: "show", title: "Show" }, {}, {}), ${episodes})`,
      tileChannel: `tilePlayAnswer(itemMenuContainer({ id: "c1", title: "Chan", unwatchedCount: 0 }, "channel"), ${channel})`,
    },
    ["components/common/ui.brs", "components/common/menu.brs", "components/common/sections.brs", "build/tests/search-alone-stub.brs"],
  );
  assert.deepEqual(v.show, { to: "player", item: { id: "e1", seasonNumber: 1 }, alone: true }, "one episode, never the next");
  assert.deepEqual(v.season, { to: "player", item: { id: "e1", seasonNumber: 1 }, alone: true });
  assert.deepEqual(v.channel, { to: "player", item: { id: "v1" }, alone: true }, "one video");
  assert.deepEqual(v.tileShow, { to: "player", item: { id: "e1", seasonNumber: 1 } }, "outside Search a show goes on as usual");
  assert.deepEqual(v.tileChannel, { to: "player", item: { id: "v1" } });
});

test("a failed search clears the last query's results and says it failed", () => {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  // SearchView's state showing one result for an earlier query.
  writeFileSync(
    join(root, "build/tests/search-failed-stub.brs"),
    `function searchFailed() as object
    m.states = {}
    m.progress = {}
    m.none = { text: "" }
    m.results = {}
    m.query = "dune"
    show([{ title: "Movies", kind: "movies", items: [{ id: "m1", kind: "movie", parsedTitle: "Dune" }] }])
    onFound({ getData: failedReply })
    return { rows: m.results.content.getChildCount(), sections: m.sections.Count(), none: m.none.text }
end function

function failedReply() as object
    return { ok: false, message: "timed out" }
end function
`,
  );
  const v = brsValues({ r: "searchFailed()" }, ["components/common/ui.brs", "components/common/tiles.brs", "components/common/sections.brs", "components/views/SearchView.brs", "build/tests/search-failed-stub.brs"]);
  assert.deepEqual(v.r, { rows: 0, sections: 0, none: "Couldn't load: timed out" });
});

test("Search tests a watch change against the titles it shows, not its songs or videos", () => {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  writeFileSync(
    join(root, "build/tests/search-titles-stub.brs"),
    `function searchTitles() as object
    m.states = {}
    m.progress = {}
    m.none = { text: "" }
    m.results = {}
    show([
        { title: "Movies", kind: "movies", items: [{ id: "m1", kind: "movie", parsedTitle: "Dune" }] },
        { title: "TV", kind: "shows", items: [{ id: "e1", kind: "episode", showId: "s1", parsedTitle: "Pilot" }, { id: "s1", kind: "show", parsedTitle: "Show" }] },
        { title: "Songs", kind: "songs", items: [{ id: "x1", title: "Song", artistName: "A" }] },
        { title: "Videos", kind: "videos", items: [{ id: "v1", title: "Clip", positionMs: 0, watched: false }] }
    ])
    ids = []
    for each t in m.titles
        ids.Push(t.id)
    end for
    return { titles: ids, ids: m.ids }
end function
`,
  );
  const v = brsValues({ r: "searchTitles()" }, ["components/common/ui.brs", "components/common/tiles.brs", "components/common/sections.brs", "build/tests/search-titles-stub.brs"]);
  assert.deepEqual(v.r.titles, ["m1", "e1", "s1"]);
  assert.deepEqual(Object.keys(v.r.ids).sort(), ["e1", "m1", "s1"], "the show of an episode is shown by its own tile");
});

test("a watch change to a result reads only the titles it touched, as Person does", () => {
  const source = readFileSync(join(root, "components/views/SearchView.brs"), "utf8");
  const handler = (name) => source.match(new RegExp(`^sub ${name}\\([\\s\\S]*?^end sub$`, "m"))[0];
  assert.match(readFileSync(join(root, "components/views/SearchView.xml"), "utf8"), /common\/decor\.brs/);
  assert.match(handler("onWatch"), /decorWatched\(event\.getData\(\)\)/);
  assert.match(handler("onOwed"), /decorRead\(owed\)/);
  assert.match(handler("decorDrawn"), /show\(m\.sections\)/);
  assert.match(handler("init"), /netDraw\("decor", \{ profileId: m\.global\.profileId \}, "decorOnRead"\)/, "the first open reads every state");
  assert.doesNotMatch(source, /onStates/);
});
