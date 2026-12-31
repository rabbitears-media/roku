// Which songs of an album or an artist the profile starred, and what asks.
import { test } from "node:test";
import assert from "node:assert/strict";
import { mkdirSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { brsValues } from "./brs-eval.mjs";
import { body, readRoot } from "./helpers.mjs";

const root = new URL("..", import.meta.url).pathname;
const tasks = readRoot("components/tasks/ApiTask.brs");

// The task's album and artist loads over a fake server whose songs 2 and 5
// are the profile's starred ones, and whose album's are songs 1 to 3.
function stub() {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  const file = "build/tests/song-favorites-stub.brs";
  writeFileSync(
    join(root, file),
    `${["loadAlbum", "loadArtist", "songFavoriteIds"].map((n) => body(tasks, n)).join("\n\n")}

function sendAll(op as string, params as object, query as object, max = 0 as integer, offset = 0 as dynamic) as object
    GetGlobalAA().calls.Push({ op: op, query: query })
    if op = "listFavorites" then return { ok: true, data: [{ itemId: 2 }, { itemId: 5 }] }
    if query.favorite = true then return { ok: true, data: [{ id: 2 }] }
    return { ok: true, data: [{ id: 1 }, { id: 2 }, { id: 3 }] }
end function

function send(op as string, params = {} as object, query = {} as object, body = invalid as dynamic) as object
    GetGlobalAA().calls.Push({ op: op, query: query })
    return { ok: true, data: { items: [] } }
end function

function favoriteOf(profileId as string, itemId as string) as boolean
    return false
end function

function done(data as object) as object
    return { ok: true, data: data }
end function

function starred(features as object, load as string) as object
    GetGlobalAA().calls = []
    m.global = { health: { features: features } }
    if load = "album" then r = loadAlbum({ profileId: "p1", albumId: "al1" }) else r = loadArtist({ profileId: "p1", artistId: "ar1" })
    keys = r.data.songFavorites.Keys()
    keys.Sort()
    calls = []
    for each c in GetGlobalAA().calls
        if c.op = "listFavorites" or c.query.favorite = true then calls.Push(c)
    end for
    return { keys: keys, calls: calls }
end function
`,
  );
  return file;
}

test("a server that lists favorites-filter names an album's or an artist's starred songs in one query", () => {
  const v = brsValues(
    { album: 'starred(["favorites-filter"], "album")', artist: 'starred(["favorites-filter"], "artist")' },
    [stub()],
  );
  assert.deepEqual(v.album, { keys: ["2"], calls: [{ op: "listMusicSongs", query: { favorite: true, albumId: "al1" } }] });
  assert.deepEqual(v.artist, { keys: ["2"], calls: [{ op: "listMusicSongs", query: { favorite: true, artistId: "ar1" } }] });
});

test("any other server has every starred song paged in", () => {
  const v = brsValues({ album: 'starred([], "album")', artist: 'starred([], "artist")' }, [stub()]);
  for (const r of [v.album, v.artist]) assert.deepEqual(r, { keys: ["2", "5"], calls: [{ op: "listFavorites", query: { kind: "song" } }] });
});
