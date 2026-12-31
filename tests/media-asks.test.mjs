// What a Music or YouTube tab asks the server for, by what its Health lists.
import { test } from "node:test";
import assert from "node:assert/strict";
import { mkdirSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { brsValues } from "./brs-eval.mjs";
import { body, readRoot } from "./helpers.mjs";

const root = new URL("..", import.meta.url).pathname;
const tasks = readRoot("components/tasks/ApiTask.brs");

// loadMedia over a fake server that answers every listing with rows 1 to 3,
// 100 of them in all, and the profile's favorite as row 2.
function stub() {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  const file = "build/tests/media-asks-stub.brs";
  writeFileSync(
    join(root, file),
    `${["loadMedia", "mediaServes", "favoritesOnly"].map((n) => body(tasks, n)).join("\n\n")}

function sendAll(op as string, params as object, query as object, max = 0 as integer, offset = 0 as dynamic) as object
    GetGlobalAA().calls.Push({ op: op, query: query, max: max })
    if op = "listFavorites" then return { ok: true, data: [{ itemId: 2 }] }
    return { ok: true, data: [{ id: 1, title: "a" }, { id: 2, title: "b" }, { id: 3, title: "c" }], total: 3, nextOffset: 3 }
end function

function send(op as string, params = {} as object, query = {} as object, body = invalid as dynamic) as object
    GetGlobalAA().calls.Push({ op: op, query: query })
    return { ok: true, data: { total: 100 } }
end function

function done(data as object) as object
    return { ok: true, data: data }
end function

function media(features as object, chip as string, reversed as boolean, favorites as boolean) as object
    GetGlobalAA().calls = []
    m.global = { health: { features: features } }
    kind = "music"
    if chip = "videos" or chip = "channels" then kind = "youtube"
    on = {}
    if favorites then on.favorites = true
    r = loadMedia({ kind: kind, chip: chip, sort: "title", reversed: reversed, profileId: "p1", on: on, genres: false, channels: false })
    ids = []
    for each x in r.data.items
        ids.Push(x.id)
    end for
    return { calls: GetGlobalAA().calls, ids: ids, total: r.data.total, all: r.data.all, paged: r.data.list <> invalid }
end function
`,
  );
  return file;
}

const both = '["list-order", "favorites-filter"]';

test("a server that lists list-order and favorites-filter sorts a reversed list and keeps the favorites itself, and the list pages", () => {
  const v = brsValues({ songs: `media(${both}, "songs", true, true)`, videos: `media(${both}, "videos", true, true)` }, [stub()]);
  assert.deepEqual(v.songs.calls, [
    { op: "listMusicSongs", query: { sort: "title", order: "desc", favorite: true }, max: 400 },
    { op: "listMusicSongs", query: { limit: 1 } },
  ]);
  assert.deepEqual([v.songs.ids, v.songs.total, v.songs.all, v.songs.paged], [[1, 2, 3], 3, 100, true], "rows as the server gave them, the favorites counted by the server, the library's own count beside");
  assert.deepEqual(v.videos.calls, [{ op: "listYouTubeVideos", query: { sort: "title", order: "desc", favorite: true }, max: 400 }]);
  assert.equal(v.videos.total, 3);
});

test("a server without them loads every row, keeps the favorites and reverses here", () => {
  const v = brsValues({ songs: 'media([], "songs", true, true)', videos: 'media([], "videos", true, true)' }, [stub()]);
  assert.deepEqual(v.songs.calls, [
    { op: "listMusicSongs", query: { sort: "title" }, max: 0 },
    { op: "listFavorites", query: { kind: "song" }, max: 0 },
  ]);
  assert.deepEqual([v.songs.ids, v.songs.total, v.songs.paged], [[2], 1, false]);
  assert.deepEqual(v.videos.calls[0], { op: "listYouTubeVideos", query: { sort: "title" }, max: 0 });
});

test("artists and channels have no parameter for favorites, and artists none for a direction", () => {
  const v = brsValues(
    { artists: `media(${both}, "artists", true, false)`, channels: `media(${both}, "channels", true, true)` },
    [stub()],
  );
  assert.deepEqual(v.artists.calls, [{ op: "listMusicArtists", query: { sort: "title" }, max: 0 }]);
  assert.deepEqual(v.artists.ids, [3, 2, 1], "reversed here");
  assert.deepEqual(v.channels.calls, [
    { op: "listYouTubeChannels", query: { sort: "title", order: "desc" }, max: 0 },
    { op: "listFavorites", query: { kind: "channel" }, max: 0 },
  ]);
  assert.deepEqual(v.channels.ids, [2], "favorites kept here, in the server's order");
});
