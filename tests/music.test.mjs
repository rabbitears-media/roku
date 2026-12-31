// The music player's wiring that only a SceneGraph runtime could show; its
// rules are tested in tests/music_test.brs.
import { test } from "node:test";
import assert from "node:assert/strict";
import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { brsValues } from "./brs-eval.mjs";

const root = new URL("..", import.meta.url).pathname;
const read = (p) => readFileSync(new URL(p, import.meta.url), "utf8");
const body = (text, name) => text.match(new RegExp(`^sub ${name}\\([\\s\\S]*?^end sub`, "m"))?.[0] ?? "";
const music = read("../components/MusicPlayer.brs");

// Every set of now redraws the chip, the track lists and Now playing.
test("now is set only when what it carries changed", () => {
  assert.equal(music.match(/m\.top\.now = /g).length, 1);
  assert.match(body(music, "publish"), /json = FormatJson\(now\)\s+if json = m\.published then return\s+m\.published = json\s+m\.top\.now = now/);
});

test("the chip draws again only for another song", () => {
  const draw = body(read("../components/widgets/NowChip.brs"), "draw");
  const at = draw.indexOf("if shown = m.shown then return");
  assert.ok(at >= 0 && at < draw.indexOf("uiClear(m.top)"));
});

test("no position report is due while a song is paused", () => {
  const state = body(music, "onState");
  assert.ok(state.includes('if state = "paused" then m.report.control = "stop"'));
  assert.ok(state.includes('if state = "playing" and m.pausedAt <> invalid then m.report.control = "start"'));
});

test("a track list draws its rows again only for another song", () => {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  // A page's m with the music node's now, a pause and a resume between songs.
  writeFileSync(
    join(root, "build/tests/songs-stub.brs"),
    `function moves() as object
    m.listWidth = 1100
    m.global = { music: { now: { song: { id: 7 }, playing: true } } }
    songRows([{ id: 7, title: "One" }], false)
    out = []
    for each now in [{ song: { id: 7 }, playing: false }, { song: { id: 7 }, playing: true }, { song: { id: 8 }, playing: true }, {}]
        m.global.music.now = now
        out.Push(songMoved())
    end for
    return out
end function
`,
  );
  const v = brsValues({ moves: "moves()" }, ["components/common/songs.brs", "build/tests/songs-stub.brs"]);
  assert.deepEqual(v.moves, [false, false, true, true], "a pause and a resume are not another song; nothing playing is");
  for (const view of ["AlbumView", "ArtistView"]) {
    assert.match(body(read(`../components/views/${view}.brs`), "onNow"), /if m\.list <> invalid and songMoved\(\) then drawSongs\(\)/, view);
  }
});

// Which change moves what is musicNowMoved's, in music_test.
test("Now playing draws again only for what it shows, the file details alone for the audio", () => {
  const now = body(read("../components/views/NowPlayingView.brs"), "onNow");
  assert.match(now, /moved = musicNowMoved\(m\.shown, now\)\s+if moved = "all"\s+draw\(\)\s+else if moved = "audio"[^\n]*\n\s+m\.shown = now\s+drawArt\(now\)/);
  assert.match(body(read("../components/views/NowPlayingView.brs"), "draw"), /m\.shown = now/);
});

// The command copies its songs twice and numbers each; a paged list's queue
// starts from its part around the song played.
test("a queue started from a list carries the part musicWindow takes", () => {
  const play = body(read("../components/common/music.brs"), "playSongs");
  assert.match(play, /w = musicWindow\(songs, index, more\)\s+m\.global\.music\.command = \{ op: "play", songs: w\.songs, index: w\.index, .*more: w\.more \}/);
});

// Cutting the queue to a window needs the args of the rows after it, whether
// or not any remain to load.
test("a Songs listing answers its args for the queue, except where it loads whole or reversed", () => {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  writeFileSync(
    join(root, "build/tests/media-list-stub.brs"),
    `function songsList(chip as string, reversed as boolean, on as object) as dynamic
    r = loadMedia({ kind: "music", chip: chip, sort: "title", reversed: reversed, profileId: "p1", genres: false, channels: false, on: on, filterId: "g1" })
    return r.data.list
end function

function sendAll(op as string, params as object, query as object, max = 0 as integer, offset = 0 as dynamic) as object
    return { ok: true, data: [{ id: "s1" }, { id: "s2" }], nextOffset: invalid, total: 2 }
end function

function send(op as string, params = {} as object, query = {} as object, body = invalid as dynamic) as object
    return { ok: true, data: { total: 2 } }
end function
`,
  );
  // brs cannot parse work's try, which only the task thread runs.
  writeFileSync(join(root, "build/tests/media-list-task.brs"), read("../components/tasks/ApiTask.brs").replace(/^sub work\(\)[\s\S]*?^end sub$/m, ""));
  const v = brsValues(
    {
      whole: 'songsList("songs", false, {})',
      reversed: 'songsList("songs", true, {})',
      favorites: 'songsList("songs", false, { favorites: true })',
      albums: 'songsList("albums", false, {})',
    },
    ["build/tests/media-list-task.brs", "build/tests/media-list-stub.brs"],
  );
  assert.deepEqual(v.whole, { op: "listMusicSongs", params: {}, query: { sort: "title", genreId: "g1" } }, "a whole list too, with its sort and genre");
  assert.equal(v.reversed, null, "a reversed list loads whole and cannot page");
  assert.equal(v.favorites, null, "so does Favorites");
  assert.equal(v.albums, null);
});

test("a list load of a play order answers the playables its rows stand for", () => {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  writeFileSync(
    join(root, "build/tests/order-list-stub.brs"),
    `function orderList() as object
    r = loadList({ op: "listPlaylistPlayOrder", params: {}, query: {}, offset: 2 })
    return { ids: [r.data[0].id, r.data[1].id], rest: r.rest }
end function

function sendAll(op as string, params as object, query as object, max = 0 as integer, offset = 0 as dynamic) as object
    return { ok: true, data: [{ kind: "song", entryId: "e1", song: { id: "s1" } }, { kind: "song", entryId: "e2", song: { id: "s2" } }], nextOffset: 4, total: 9 }
end function
`,
  );
  writeFileSync(join(root, "build/tests/order-list-task.brs"), read("../components/tasks/ApiTask.brs").replace(/^sub work\(\)[\s\S]*?^end sub$/m, ""));
  const v = brsValues({ r: "orderList()" }, ["build/tests/order-list-task.brs", "build/tests/order-list-stub.brs"]);
  assert.deepEqual(v.r.ids, ["s1", "s2"]);
  assert.deepEqual(v.r.rest, { op: "listPlaylistPlayOrder", params: {}, query: {}, offset: 4 }, "the next batch of rows");
});

test("Play in the Songs list pages the queue from the rows loaded", () => {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  writeFileSync(
    join(root, "build/tests/media-play-stub.brs"),
    `function played(list as dynamic) as object
    m.items = [{ id: "s1" }, { id: "s2" }, { id: "s3" }]
    m.total = 5
    m.list = list
    playFrom(1)
    return m.played
end function

sub playSongs(songs as object, index as integer, from as string, shuffle = false as boolean, playlistId = invalid as dynamic, more = invalid as dynamic)
    m.played = { count: songs.Count(), index: index, more: more }
end sub
`,
  );
  const args = '{ op: "listMusicSongs", params: {}, query: { sort: "title" } }';
  const v = brsValues({ listed: `played(${args})`, none: "played(invalid)" }, ["components/common/ui.brs", "components/views/MediaView.brs", "build/tests/media-play-stub.brs"]);
  assert.deepEqual(v.listed, { count: 3, index: 1, more: { op: "listMusicSongs", params: {}, query: { sort: "title" }, offset: 3, total: 5 } });
  assert.equal(v.none.more, null, "a list that cannot page goes whole");
  assert.match(body(read("../components/views/MediaView.brs"), "onMedia"), /m\.list = r\.data\.list/);
});

test("a music playlist plays from a queue the player pages", () => {
  const order = body(read("../components/views/PlaylistView.brs"), "onOrder");
  assert.match(order, /playSongs\(order\.playables, at, list\.name, m\.shuffle, list\.id, playOrderMore\(m\.global\.profileId, list\.id, r\.data, order\.playables\)\)/);
  const menu = body(read("../components/common/menu.brs"), "onItemMenuOrder");
  assert.match(menu, /w = musicWindow\(songs, 0, playOrderMore\(m\.global\.profileId, m\.menuPlaylistId, r\.data, songs\)\)\s+m\.global\.music\.command = \{ op: "play", songs: w\.songs, index: 0, .*more: w\.more \}/);
});
