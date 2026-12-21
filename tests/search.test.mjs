// Search's Options key opens the menu Music's Songs view opens on a song;
// OK and Play on a result play it alone, never the results after it.
import { test } from "node:test";
import assert from "node:assert/strict";
import { mkdirSync, writeFileSync } from "node:fs";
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
  assert.deepEqual(v.r.loaded, { name: "favorite", args: { profileId: "p1", kind: "song", itemId: "s1" }, callback: "onItemMenuFavorite" });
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
  assert.deepEqual(v.playMovie.navigate, { to: "player", item: { id: "m2", kind: "movie", title: "Film" }, alone: true }, "no queue of the other results, and nothing after it");
  assert.deepEqual(Object.keys(v.playEpisode.navigate).sort(), ["alone", "item", "to"]);
  assert.equal(v.playEpisode.navigate.alone, true, "never on to the next episode");
  assert.equal(v.playEpisode.navigate.item.id, "e2");
  assert.deepEqual(Object.keys(v.playVideo.navigate).sort(), ["alone", "item", "to"]);
  assert.equal(v.playVideo.navigate.item.id, "v2");
  assert.equal(v.playChannel.taken, true, "a channel's page Play, never the music's toggle");
  assert.deepEqual(v.playChannel.loaded, { name: "channel", args: { channelId: "ch2", profileId: "p1" }, callback: "onItemMenuChannel" });
});
