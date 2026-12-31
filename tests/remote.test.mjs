// The remote's Play key: OK on a focused play control, a tile or row played
// as its page's Play would, and the music's toggle everywhere else. OK on a
// tile or row opens it.
import { test } from "node:test";
import assert from "node:assert/strict";
import { mkdirSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { brsValues } from "./brs-eval.mjs";
import { body, readRoot } from "./helpers.mjs";

const root = new URL("..", import.meta.url).pathname;

test("Play is OK on Play, Resume, Play together and Play now, and Play elsewhere", () => {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  writeFileSync(
    join(root, "build/tests/remote-key-stub.brs"),
    `function playKeyOn(current as dynamic, key as string) as string
    m.current = current
    return uiPlayKey(key)
end function
`,
  );
  const cases = {
    play: 'playKeyOn("play", "play")',
    resume: 'playKeyOn("resume", "play")',
    upPlay: 'playKeyOn("upPlay", "play")',
    shuffle: 'playKeyOn("shuffle", "play")',
    upCancel: 'playKeyOn("upCancel", "play")',
    rows: 'playKeyOn("rows", "play")',
    none: 'playKeyOn(invalid, "play")',
    ok: 'playKeyOn("more", "OK")',
    right: 'playKeyOn("play", "right")',
    rewind: 'playKeyOn("play", "rewind")',
  };
  const v = brsValues(cases, ["components/common/view.brs", "build/tests/remote-key-stub.brs"]);
  assert.deepEqual(v, {
    play: "OK",
    resume: "OK",
    upPlay: "OK",
    shuffle: "play",
    upCancel: "play",
    rows: "play",
    none: "play",
    ok: "OK",
    right: "right",
    rewind: "rewind",
  });
});

test("every view with a Play button reads Play through uiPlayKey before its OK", () => {
  for (const name of ["AlbumView", "ArtistView", "ChannelView", "CollectionView", "DetailsView", "HomeView", "PlaylistView", "SeasonView", "VideoView"]) {
    const handler = body(readRoot(`components/views/${name}.brs`), "onKeyEvent");
    const at = handler.indexOf("key = uiPlayKey(key)");
    assert.ok(at > 0, `${name} maps Play`);
    assert.ok(at < handler.indexOf('key = "OK"') || !handler.includes('key = "OK"'), `${name} maps Play before its first OK`);
    assert.ok(at < handler.indexOf("itemMenuKey(key)") || !handler.includes("itemMenuKey(key)"), `${name} maps Play before an open menu takes it`);
  }
});

test("the player maps Play only on its Up next card, so Play and Pause toggle once", () => {
  const handler = body(readRoot("components/views/PlayerView.brs"), "onKeyEvent");
  assert.match(handler, /if m\.upNext <> invalid\n\s+key = uiPlayKey\(key\)\n\s+if key = "OK" and m\.current = "upPlay" then leave\("next"\)/);
  assert.equal(handler.match(/uiPlayKey/g).length, 1);
  assert.equal(handler.match(/toggle\(playerPaused/g).length, 2, "Play's toggle and OK on the seek bar's");
  assert.match(handler, /else if key = "play"\n\s+toggle\(playerPaused\(m\.video\.state, m\.hold\)\)/);
});

test("Play no view takes still toggles the music", () => {
  assert.match(body(readRoot("components/MainScene.brs"), "onKeyEvent"), /op = \{ play: "toggle"/);
});

test("Play on Home does what each tile's menu Play does, tunes a station in, and leaves See all to the music; OK opens a tile", () => {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  // Home's state with one row of tiles, focused on its first; netCall and
  // netLoad record instead of sending.
  writeFileSync(
    join(root, "build/tests/remote-home-stub.brs"),
    `function homePlay(tiles as string, current as string, key as string, column = 0 as integer, listed = "" as string) as object
    m.global = { me: { profiles: [{ id: "p1", kid: false }] }, profileId: "p1", music: {} }
    m.top = {}
    m.menuNode = invalid
    m.current = current
    e = { item: { id: "e1", kind: "episode", title: "Pilot", parentId: "s1", showId: "sh1" }, state: { editionId: "ed1", positionMs: 60000, watched: false }, show: invalid, video: false }
    ' A YouTube video that is its playlist's current row, or a movie in
    ' progress that is its collection's.
    if listed = "video"
        v = { id: "v1", kind: "video", title: "Clip", channelId: "c1", channelTitle: "Chan", positionMs: 0, watched: false }
        e = { item: v, state: v, show: invalid, video: true, playlist: { id: "pl1", name: "Mix" }, playlistProgress: { index: 3, count: 9 } }
    else if listed = "movie"
        e = { item: { id: "m1", kind: "movie", title: "Film" }, state: { editionId: "ed2", positionMs: 9000, watched: false }, show: invalid, video: false, collection: { id: "c1", name: "Saga" }, collectionProgress: { index: 1, count: 3 } }
    end if
    ' Title, video and station rows hold the items themselves.
    entry = e
    if tiles = "title" then entry = { id: "m1", kind: "movie", title: "Film" }
    if tiles = "video" then entry = { id: "v1", kind: "video", title: "Clip", channelId: "c1", channelTitle: "Chan", positionMs: 0, watched: false }
    if tiles = "station" then entry = { id: "st1", name: "Marvel", kind: "movies" }
    m.model = { hero: e, rows: [{ title: "Row", tiles: tiles, entries: [entry], occasion: {} }], states: {}, progress: {} }
    m.heroItem = e.item
    m.heroEditionId = "ed1"
    m.rows = { rowItemFocused: [0, column] }
    m.layout = [["resume", "details"], ["rows"]]
    m.controls = {}
    m.rings = {}
    taken = onKeyEvent(key, true)
    return { taken: taken, navigate: m.top.navigate }
end function

' OK on the first tile, as the RowList reports it.
function homePick(tiles as string) as object
    homePlay(tiles, "rows", "back")
    m.top = {}
    onPick({ getData: firstTile })
    return m.top.navigate
end function

' Whether the first tile's menu offers Go to details.
function homeGoesToDetails(tiles as string) as boolean
    homePlay(tiles, "rows", "back")
    for each row in controlsMenu(focusedTarget())
        if row.id = "details" then return true
    end for
    return false
end function

function firstTile() as object
    return [0, 0]
end function

sub netCall(op as string, params as object, query as object, body as dynamic, callback as string)
    m.top.called = op
end sub

sub netLoad(name as string, args as object, callback as string)
    m.top.called = name
end sub
`,
  );
  const v = brsValues(
    {
      pickNext: 'homePick("next")',
      nextDetails: 'homeGoesToDetails("next")',
      pickProgress: 'homePick("progress")',
      next: 'homePlay("next", "rows", "play")',
      progress: 'homePlay("progress", "rows", "play")',
      progressOk: 'homePlay("progress", "rows", "OK")',
      title: 'homePlay("title", "rows", "play")',
      seeAll: 'homePlay("title", "rows", "play", 1)',
      video: 'homePlay("video", "rows", "play")',
      listedNext: 'homePlay("next", "rows", "play", 0, "video")',
      listedProgress: 'homePlay("progress", "rows", "play", 0, "video")',
      collected: 'homePlay("progress", "rows", "play", 0, "movie")',
      station: 'homePlay("station", "rows", "play")',
      resume: 'homePlay("next", "resume", "play")',
      details: 'homePlay("next", "details", "play")',
    },
    ["components/common/ui.brs", "components/common/view.brs", "components/common/menu.brs", "components/common/stations.brs", "components/views/HomeView.brs", "build/tests/remote-home-stub.brs"],
  );
  const episode = { id: "e1", kind: "episode", title: "Pilot", parentId: "s1", showId: "sh1" };
  assert.deepEqual(v.pickNext, { to: "details", item: episode }, "OK on Next up opens the episode, never plays");
  assert.deepEqual(v.pickProgress, { to: "details", item: episode });
  assert.equal(v.nextDetails, false, "OK already opens it, so its menu has no Go to details");
  assert.deepEqual(v.next, { taken: true, navigate: { to: "player", item: episode, editionId: "ed1" } }, "Next up's menu Play keeps the edition");
  assert.deepEqual(v.progress, { taken: true, navigate: { to: "player", item: episode } }, "as Also in progress's menu Play, which names none");
  assert.deepEqual(v.progressOk, { taken: false, navigate: null }, "OK on a tile is the RowList's, which opens it");
  assert.deepEqual(v.title, { taken: true, navigate: { to: "player", item: { id: "m1", kind: "movie", title: "Film" } } });
  assert.deepEqual(v.seeAll, { taken: false, navigate: null }, "an occasion's See all has no menu");
  assert.equal(v.video.taken, true);
  assert.equal(v.video.navigate.to, "player");
  assert.equal(v.video.navigate.item.id, "v1");
  const listed = { to: "player", item: { id: "v1", kind: "video", title: "Clip", channelId: "c1", channelTitle: "Chan", positionMs: 0, watched: false }, editionId: null, queue: [], playlistId: "pl1", index: 3, containerName: "Mix", containerCount: 9 };
  assert.deepEqual(v.listedNext, { taken: true, navigate: listed }, "a playlist's video plays in its playlist, as a title does");
  assert.deepEqual(v.listedProgress, { taken: true, navigate: listed });
  assert.deepEqual(v.collected, { taken: true, navigate: { to: "player", item: { id: "m1", kind: "movie", title: "Film" }, editionId: "ed2", collectionId: "c1", index: 1, containerName: "Saga", containerCount: 3 } }, "in the edition its place belongs to, as the hero's Resume");
  assert.deepEqual(v.station, { taken: true, navigate: { to: "player", station: { id: "st1", name: "Marvel", kind: "movies" } } });
  assert.deepEqual(v.resume, { taken: true, navigate: { to: "player", item: episode, editionId: "ed1" } });
  assert.deepEqual(v.details, { taken: false, navigate: null }, "Play on Details is the music's");
});

test("itemMenuPlay runs the menu's Play where the menu offers one, and a channel's page Play", () => {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  writeFileSync(
    join(root, "build/tests/remote-menu-stub.brs"),
    `' The targets are built before menuPlay runs, so the profile comes first.
function menuReady() as boolean
    m.global = { me: { profiles: [{ id: "p1", kid: false }] }, profileId: "p1", music: {} }
    return true
end function

' As the server's released sort lists them: b2's album from before its songs' 2004.
function songsAnswer() as object
    GetGlobalAA().answerData = [{ id: "s2", albumId: "b2", year: 2004 }, { id: "s1", albumId: "b1", year: 1990 }]
    return {}
end function

function orderAnswer() as object
    GetGlobalAA().answerData = [{ kind: "song", entryId: "r1", song: { id: "s1" } }, { kind: "song", entryId: "r2", song: { id: "s2" } }]
    return {}
end function

function menuPlay(t as dynamic) as object
    m.global.music = {}
    m.top = {}
    taken = itemMenuPlay(t)
    return { taken: taken, navigate: m.top.navigate, music: m.global.music.command, loaded: m.top.called, args: m.top.args }
end function

sub netLoad(name as string, args as object, callback as string)
    m.top.called = name
    m.top.args = args
    m.top.callback = callback
end sub

' What the menu's answer handler plays from songs as the server answers them.
function menuAnswer(t as object, data as object) as object
    m.global.music = {}
    m.top = {}
    itemMenuPlay(t)
    handler = m.top.callback
    if handler = "onItemMenuSongs" then onItemMenuSongs({ getData: answer })
    if handler = "onItemMenuOrder" then onItemMenuOrder({ getData: answer })
    if handler = "onItemMenuAlbum" then onItemMenuAlbum({ getData: answer })
    return m.global.music.command
end function

' An album's Shuffle row, then its one song as the server answers it.
function albumShuffle(t as object) as object
    m.global.music = {}
    m.top = {}
    menuAct("shuffle", t)
    args = m.top.args
    GetGlobalAA().answerData = [{ id: "s1" }]
    onItemMenuAlbum({ getData: answer })
    return { args: args, music: m.global.music.command }
end function

function answer() as object
    return { ok: true, data: GetGlobalAA().answerData }
end function

' Where a channel tile's Play goes once the channel's videos are read.
function channelAnswer(t as object, videos as object) as dynamic
    m.top = {}
    itemMenuPlay(t)
    GetGlobalAA().answerData = { channel: t.item, videos: videos, resume: invalid }
    if m.top.callback = "onItemMenuChannel" then onItemMenuChannel({ getData: answer })
    return m.top.navigate
end function

sub containerPlay(c as object, shuffle as boolean)
    m.top.navigate = { to: "container", id: c.id }
end sub
`,
  );
  const v = brsValues(
    {
      ready: "menuReady()",
      started: 'menuPlay(itemMenuTitle({ id: "m1", kind: "movie", title: "Film" }, { m1: { positionMs: 9000, watched: false, durationMs: 90000 } }, {}))',
      edition: 'menuPlay(itemMenuTitle({ id: "m1", kind: "movie", title: "Film" }, { m1: { positionMs: 9000, watched: false, editionId: "ed2" } }, {}))',
      editionDone: 'menuPlay(itemMenuTitle({ id: "m1", kind: "movie", title: "Film" }, { m1: { positionMs: 0, watched: true, editionId: "ed2" } }, {}))',
      show: 'menuPlay(itemMenuTitle({ id: "sh1", kind: "show", title: "Show" }, {}, { sh1: { nextEpisodeId: "e2", inProgress: true, unwatched: 3, episodes: 5 } }))',
      song: 'menuPlay(itemMenuSong({ id: "s1", title: "Song", albumTitle: "Album", artistId: "a1", artistName: "A", albumId: "b1", albumArtistId: "a1" }, invalid))',
      album: 'menuPlay(itemMenuAlbum({ id: "b1", title: "Album", artistId: "a1", artistName: "A" }))',
      collection: 'menuPlay(itemMenuContainer({ id: "c1", name: "Set", unwatchedCount: 2 }, "collection"))',
      artist: 'menuPlay(itemMenuContainer({ id: "a1", name: "A" }, "artist"))',
      musicPlaylist: 'menuPlay(itemMenuContainer({ id: "p1", name: "Mix", kind: "music" }, "playlist"))',
      channel: 'menuPlay(itemMenuContainer({ id: "c1", name: "Chan", unwatchedCount: 0 }, "channel"))',
      channelVideos: 'channelAnswer(itemMenuContainer({ id: "c1", name: "Chan", unwatchedCount: 0 }, "channel"), [{ id: "v1" }, { id: "v2" }])',
      channelEmpty: 'channelAnswer(itemMenuContainer({ id: "c1", name: "Chan", unwatchedCount: 0 }, "channel"), [])',
      none: "menuPlay(invalid)",
      artistSongs: 'menuAnswer(itemMenuContainer({ id: "a1", name: "A" }, "artist"), songsAnswer())',
      mixSongs: 'menuAnswer(itemMenuContainer({ id: "p1", name: "Mix", kind: "music" }, "playlist"), orderAnswer())',
      albumSongs: 'menuAnswer(itemMenuAlbum({ id: "b1", title: "Album", artistId: "a1", artistName: "A" }), songsAnswer())',
      albumShuffle: 'albumShuffle(itemMenuAlbum({ id: "b1", title: "Album", artistId: "a1", artistName: "A" }))',
    },
    ["components/common/ui.brs", "components/common/menu.brs", "build/tests/remote-menu-stub.brs"],
  );
  assert.deepEqual(v.started.navigate, { to: "player", item: { id: "m1", kind: "movie", title: "Film" } }, "Resume: the player picks up the title's place");
  assert.deepEqual(v.edition.navigate, { to: "player", item: { id: "m1", kind: "movie", title: "Film" }, editionId: "ed2" }, "in the edition its place belongs to, as its page preselects");
  assert.deepEqual(v.editionDone.navigate, { to: "player", item: { id: "m1", kind: "movie", title: "Film" } }, "from the start in the default edition");
  assert.deepEqual(v.show.navigate, { to: "player", item: { id: "e2" } }, "a show plays the next episode its progress names");
  assert.equal(v.song.music.op, "play");
  assert.equal(v.song.music.songs[0].id, "s1");
  const albumSongs = { op: "listMusicSongs", params: {}, query: { albumId: "b1" }, offset: 0 };
  assert.equal(v.album.loaded, "rest");
  assert.deepEqual(v.album.args, albumSongs, "its songs alone, in disc then track order, and no favorites");
  assert.deepEqual(v.collection.navigate, { to: "container", id: "c1" });
  assert.equal(v.artist.taken, true, "an artist's menu plays its songs, as Android TV's and tvOS's do");
  assert.deepEqual(v.artist.args, { op: "listMusicSongs", params: {}, query: { artistId: "a1", sort: "released" }, offset: 0, max: 400 }, "the first 400, oldest album first, as the artist's Play plays them");
  assert.equal(v.artist.loaded, "list", "the rest pages in as the queue plays");
  assert.equal(v.musicPlaylist.taken, true, "a music playlist's menu plays it from the top");
  assert.deepEqual(v.musicPlaylist.args, { profileId: "p1", playlistId: "p1" });
  assert.deepEqual(v.channel, { taken: true, navigate: null, music: null, loaded: "channelPlay", args: { channelId: "c1" } }, "its page's Play, though its menu has none");
  assert.deepEqual(v.channelVideos, { to: "player", item: { id: "v1" } }, "the video its page's Play plays");
  assert.equal(v.channelEmpty, null, "a channel with no videos has no Play");
  assert.deepEqual(v.none, { taken: false, navigate: null, music: null, loaded: null, args: null });
  assert.deepEqual(v.artistSongs, { op: "play", songs: [{ id: "s2", albumId: "b2", year: 2004 }, { id: "s1", albumId: "b1", year: 1990 }], index: 0, from: "A", shuffle: false, playlistId: null, more: null }, "in the server's order");
  assert.deepEqual(v.albumSongs, { op: "play", songs: [{ id: "s2", albumId: "b2", year: 2004 }, { id: "s1", albumId: "b1", year: 1990 }], index: 0, from: "Album", shuffle: false, playlistId: null, more: null }, "as the server lists them, from the album");
  assert.deepEqual(v.albumShuffle, { args: albumSongs, music: { op: "play", songs: [{ id: "s1" }], index: 0, from: "Album", shuffle: true, playlistId: null, more: null } });
  assert.deepEqual(v.mixSongs, { op: "play", songs: [{ id: "s1" }, { id: "s2" }], index: 0, from: "Mix", shuffle: false, playlistId: "p1", more: null });
});

test("Play on a library grid or a search result does what its menu's Play does, and tunes a station in", () => {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  writeFileSync(
    join(root, "build/tests/remote-grid-stub.brs"),
    `function gridPlay(view as string, x as object, key as string) as object
    m.global = { me: { profiles: [{ id: "p1", kid: false }] }, profileId: "p1", music: {} }
    m.top = {}
    m.menuNode = invalid
    m.current = "grid"
    m.view = view
    m.items = [x]
    m.grid = { content: {}, itemFocused: 0 }
    m.data = { states: {}, progress: {}, favorites: {} }
    taken = listingMenuKey(key)
    return { taken: taken, navigate: m.top.navigate, menu: m.menuTarget <> invalid }
end function

function searchPlay(kind as string, x as object) as object
    m.global = { me: { profiles: [{ id: "p1", kid: false }] }, profileId: "p1", music: {} }
    m.top = {}
    m.menuNode = invalid
    m.current = "results"
    m.sections = [{ kind: kind, items: [x] }]
    m.results = { rowItemFocused: [0, 0] }
    m.states = {}
    m.progress = {}
    taken = sectionsMenuKey("play")
    return { taken: taken, navigate: m.top.navigate }
end function

sub netLoad(name as string, args as object, callback as string)
    m.top.called = name
end sub

sub netCall(op as string, params as object, query as object, body as dynamic, callback as string)
    m.top.called = op
end sub
`,
  );
  const movie = '{ id: "m1", kind: "movie", title: "Film" }';
  const v = brsValues(
    {
      library: `gridPlay("library", ${movie}, "play")`,
      station: 'gridPlay("stations", { id: "st1", name: "Marvel", kind: "movies" }, "play")',
      artist: 'gridPlay("artists", { id: "a1", name: "A" }, "play")',
      ok: `gridPlay("library", ${movie}, "OK")`,
      search: `searchPlay("movies", ${movie})`,
      searchArtist: 'searchPlay("artists", { id: "a1", name: "A" })',
    },
    ["components/common/ui.brs", "components/common/menu.brs", "components/common/stations.brs", "components/common/listing.brs", "components/common/sections.brs", "build/tests/remote-grid-stub.brs"],
  );
  assert.deepEqual(v.library, { taken: true, navigate: { to: "player", item: { id: "m1", kind: "movie", title: "Film" } }, menu: false });
  assert.deepEqual(v.station, { taken: true, navigate: { to: "player", station: { id: "st1", name: "Marvel", kind: "movies" } }, menu: false });
  assert.deepEqual(v.artist, { taken: true, navigate: null, menu: false }, "an artist's menu Play loads its songs");
  assert.deepEqual(v.ok, { taken: false, navigate: null, menu: false }, "OK is the grid's own");
  assert.deepEqual(v.search, { taken: true, navigate: { to: "player", item: { id: "m1", kind: "movie", title: "Film" }, alone: true } }, "alone, as from Search");
  assert.deepEqual(v.searchArtist, { taken: true, navigate: null });
});

test("every other tile or row with a menu hands Play to itemMenuPlay with the menu's own target", () => {
  const cases = {
    OccasionView: /\(key = "options" or key = "play"\) and m\.current = "titles"\n\s+t = itemMenuTitle\([^\n]+\n\s+if key = "play" then return itemMenuPlay\(t\)/,
    PersonView: /\(key = "options" or key = "play"\) and m\.current = "grid"[^\n]*\n\s+t = itemMenuTitle\([^\n]+\n\s+if key = "play" then return itemMenuPlay\(t\)/,
    SeasonView: /\(key = "options" or key = "play"\) and m\.current = "list"[^\n]*\n\s+t = itemMenuTitle\([^\n]+\n\s+if key = "play" then return itemMenuPlay\(t\)/,
    // A collection's movie plays inside the collection from its menu too.
    CollectionView: /\(key = "options" or key = "play"\) and m\.current = "movies"\n\s+t = itemMenuTitle\([^\n]+\n\s+t\.play = controlsCollectionRoute\(container\(\), m\.movies, [^\n]+\n\s+if key = "play" then return itemMenuPlay\(t\)/,
  };
  for (const [name, re] of Object.entries(cases)) assert.match(body(readRoot(`components/views/${name}.brs`), "onKeyEvent"), re, name);
  const details = body(readRoot("components/views/DetailsView.brs"), "onKeyEvent");
  assert.match(details, /t = itemMenuSeason\([^\n]+\n\s+if key = "play" then return itemMenuPlay\(t\)/, "a season's tile");
  assert.match(details, /t = itemMenuTitle\(m\.neighbors\[m\.current\]\.item[^\n]+\n\s+if key = "play" then return itemMenuPlay\(t\)/, "a next or previous card");
  assert.match(body(readRoot("components/common/songs.brs"), "songMenuOpen"), /itemMenu\(songMenuTarget\(songs, hide\)\)/);
});

test("a video's next and previous cards and More from its channel open their menu on options and play on Play", () => {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  writeFileSync(
    join(root, "build/tests/remote-video-stub.brs"),
    `function videoKey(current as string, key as string) as object
    m.global = { me: { profiles: [{ id: "p1", kind: "adult" }] }, profileId: "p1", music: {} }
    m.top = {}
    m.menuNode = invalid
    m.menuTarget = invalid
    m.current = current
    m.layout = [["play"], ["previous", "next"], ["m0", "m1"]]
    m.d = { video: clip("v0"), more: [clip("v3"), clip("v4")] }
    m.neighbors = { previous: { to: "details", view: "VideoView", video: clip("v1") }, next: { to: "details", view: "VideoView", video: clip("v2") } }
    taken = onKeyEvent(key, true)
    menu = invalid
    if m.menuTarget <> invalid then menu = m.menuTarget.item.id
    return { taken: taken, navigate: m.top.navigate, menu: menu }
end function

function clip(id as string) as object
    return { id: id, title: id, channelId: "c1", channelTitle: "Chan", positionMs: 0, watched: false }
end function

sub netCall(op as string, params as object, query as object, body as dynamic, callback as string)
end sub
`,
  );
  const v = brsValues(
    {
      nextMenu: 'videoKey("next", "options")',
      previousMenu: 'videoKey("previous", "options")',
      moreMenu: 'videoKey("m1", "options")',
      nextPlay: 'videoKey("next", "play")',
      morePlay: 'videoKey("m1", "play")',
    },
    ["components/common/ui.brs", "components/common/view.brs", "components/common/menu.brs", "components/views/VideoView.brs", "build/tests/remote-video-stub.brs"],
  );
  assert.deepEqual(v.nextMenu, { taken: true, navigate: null, menu: "v2" });
  assert.deepEqual(v.previousMenu, { taken: true, navigate: null, menu: "v1" });
  assert.deepEqual(v.moreMenu, { taken: true, navigate: null, menu: "v4" });
  assert.equal(v.nextPlay.navigate.to, "player");
  assert.equal(v.nextPlay.navigate.item.id, "v2");
  assert.equal(v.morePlay.navigate.item.id, "v4");
  // An open menu passes on only options, which closes it, as on every page.
  assert.match(body(readRoot("components/views/VideoView.brs"), "onKeyEvent"), /key = uiPlayKey\(key\)\n\s+if itemMenuKey\(key\) then return true\n/);
});

test("options on a channel's video, a related title and an artist's album opens its menu; Play still plays", () => {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  const common = `
sub netCall(op as string, params as object, query as object, body as dynamic, callback as string)
end sub

sub netLoad(name as string, args as object, callback as string)
    m.loaded = name
end sub

function pressed(key as string) as object
    taken = onKeyEvent(key, true)
    menu = invalid
    if m.menuTarget <> invalid then menu = { id: m.menuTarget.item.id, hasChannel: m.menuTarget.channel <> invalid, hasArtist: m.menuTarget.artist <> invalid, forKind: m.menuTarget.forKind }
    nav = invalid
    if m.top.navigate <> invalid then nav = m.top.navigate.item.id
    return { taken: taken, navigate: nav, menu: menu }
end function
`;
  const setup = {
    channel: `function channelKey(key as string) as object
    m.global = { me: { profiles: [{ id: "p1", kind: "adult" }] }, profileId: "p1", music: {} }
    m.top = {}
    m.menuNode = invalid
    m.menuTarget = invalid
    m.page = {}
    m.layout = [["grid"]]
    m.current = "grid"
    m.channel = { id: "c1", title: "Chan" }
    m.videos = [{ id: "v0", title: "v0", channelId: "c1", channelTitle: "Chan", positionMs: 0, watched: false }, { id: "v1", title: "v1", channelId: "c1", channelTitle: "Chan", positionMs: 0, watched: false }]
    m.controls = { grid: { itemFocused: 1 } }
    return pressed(key)
end function
`,
    details: `function relatedKey(key as string) as object
    m.global = { me: { profiles: [{ id: "p1", kind: "adult" }] }, profileId: "p1", music: {} }
    m.top = {}
    m.menuNode = invalid
    m.menuTarget = invalid
    m.layout = [["related0"]]
    m.current = "related0"
    m.d = { item: { id: "m0", kind: "movie" }, states: {} }
    m.related = [{ items: [{ id: "m1", kind: "movie", title: "m1" }, { id: "m2", kind: "movie", title: "m2" }] }]
    m.controls = { related0: { rowItemFocused: [0, 1] } }
    return pressed(key)
end function
`,
    artist: `function albumKey(key as string) as object
    m.global = { me: { profiles: [{ id: "p1", kind: "adult" }] }, profileId: "p1", music: {} }
    m.top = {}
    m.menuNode = invalid
    m.menuTarget = invalid
    m.artist = { id: "a1", name: "A" }
    m.layout = [["albums"]]
    m.current = "albums"
    m.albums = [{ id: "b0", title: "b0", artistId: "a1", artistName: "A" }, { id: "b1", title: "b1", artistId: "a1", artistName: "A" }]
    m.controls = { albums: { rowItemFocused: [0, 1] } }
    return pressed(key)
end function
`,
  };
  for (const [name, code] of Object.entries(setup)) writeFileSync(join(root, `build/tests/remote-options-${name}-stub.brs`), code + common);
  const load = (view, name) => ["components/common/ui.brs", "components/common/view.brs", "components/common/menu.brs", `components/views/${view}.brs`, `build/tests/remote-options-${name}-stub.brs`];
  const channel = brsValues({ options: 'channelKey("options")', play: 'channelKey("play")' }, load("ChannelView", "channel"));
  assert.equal(channel.options.taken, true);
  assert.equal(channel.options.navigate, null);
  assert.equal(channel.options.menu.id, "v1");
  assert.equal(channel.options.menu.hasChannel, false, "the channel's own page is not a Go to");
  assert.equal(channel.options.menu.forKind, "channel", "For is the channel's, read already");
  assert.equal(channel.play.navigate, "v1");
  const related = brsValues({ options: 'relatedKey("options")', play: 'relatedKey("play")' }, load("DetailsView", "details"));
  assert.equal(related.options.taken, true);
  assert.equal(related.options.navigate, null);
  assert.equal(related.options.menu.id, "m2");
  assert.equal(related.play.navigate, "m2");
  const album = brsValues({ options: 'albumKey("options")', play: 'albumKey("play")' }, load("ArtistView", "artist"));
  assert.equal(album.options.taken, true);
  assert.equal(album.options.menu.id, "b1");
  assert.equal(album.options.menu.hasArtist, false, "the artist's own page is not a Go to");
  assert.equal(album.play.menu, null, "an album's Play is the music's, not a menu");
});

test("a shelf show's menu and Play read its progress as they open, and a failed read offers no mark", () => {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  writeFileSync(
    join(root, "build/tests/remote-shelf-show-stub.brs"),
    `sub shelfSetup()
    m.global = { me: { profiles: [{ id: "p1", kind: "adult" }] }, profileId: "p1", music: {} }
    m.top = {}
    m.menuNode = invalid
    m.menuTarget = invalid
    m.calls = []
    m.layout = [["related0"]]
    m.current = "related0"
    m.d = { item: { id: "m0", kind: "movie" }, states: {} }
    m.related = [{ items: [{ id: "m1", kind: "movie", title: "m1" }, { id: "sh1", kind: "show", title: "Show" }] }]
    m.controls = { related0: { rowItemFocused: [0, 1] } }
end sub

sub netCall(op as string, params as object, query as object, body as dynamic, callback as string)
    m.calls.Push({ op: op, params: params, callback: callback })
end sub

sub netLoad(name as string, args as object, callback as string)
end sub

function answerData() as object
    return GetGlobalAA().answer
end function

function shelfAsk(key as string) as object
    shelfSetup()
    taken = onKeyEvent(key, true)
    return { taken: taken, calls: m.calls, menu: m.menuTarget <> invalid, navigate: m.top.navigate }
end function

function shelfAnswer(key as string, answer as object) as object
    shelfSetup()
    m.answer = answer
    onKeyEvent(key, true)
    onShelfShow({ getData: answerData })
    labels = []
    if m.menuTarget <> invalid
        for each r in controlsMenu(m.menuTarget)
            labels.Push(r.label)
        end for
    end if
    return { labels: labels, navigate: m.top.navigate, calls: m.calls.Count() }
end function
`,
  );
  const progress = (p) => `{ ok: true, data: { showId: "sh1", seasons: 1, episodes: 5, ${p} } }`;
  const v = brsValues(
    {
      ask: 'shelfAsk("options")',
      askPlay: 'shelfAsk("play")',
      done: `shelfAnswer("options", ${progress('unwatched: 0, inProgress: false, nextEpisodeId: invalid')})`,
      going: `shelfAnswer("options", ${progress('unwatched: 3, inProgress: true, nextEpisodeId: "e2"')})`,
      failed: 'shelfAnswer("options", { ok: false, status: 500, data: invalid })',
      play: `shelfAnswer("play", ${progress('unwatched: 3, inProgress: true, nextEpisodeId: "e2"')})`,
    },
    ["components/common/ui.brs", "components/common/view.brs", "components/common/menu.brs", "components/views/DetailsView.brs", "build/tests/remote-shelf-show-stub.brs"],
  );
  for (const k of ["ask", "askPlay"]) {
    assert.deepEqual(v[k].calls, [{ op: "getShowProgress", params: { profileId: "p1", showId: "sh1" }, callback: "onShelfShow" }], "reads the show's progress");
    assert.equal(v[k].taken, true);
    assert.equal(v[k].menu, false, "nothing opens until it answers");
    assert.equal(v[k].navigate, null);
  }
  assert.ok(v.done.labels.includes("Mark all as unwatched") && !v.done.labels.includes("Mark all as watched"), "a fully watched show");
  assert.ok(v.done.labels.includes("Play"));
  assert.ok(v.going.labels.includes("Mark all as watched") && !v.going.labels.includes("Mark all as unwatched"), "a show in progress");
  assert.ok(v.going.labels.includes("Resume"));
  assert.ok(v.failed.labels.includes("Play") && !v.failed.labels.some((l) => l.startsWith("Mark")), "no mark without its progress");
  assert.deepEqual(v.play.navigate, { to: "player", item: { id: "e2" } }, "Play plays the next episode its progress names");
  assert.equal(v.play.calls, 1, "and reads no episodes");
});

test("Play in a station's player shows the overlay, its pause dimmed and never focused, and pauses nothing", () => {
  const player = readRoot("components/views/PlayerView.brs");
  const handler = body(player, "onKeyEvent");
  assert.match(handler, /if m\.station <> invalid and key = "play"\n\s+show\(\)\n\s+return true\n\s+end if\n\s+if m\.station <> invalid and stationIgnores\(key\)/);
  assert.ok(handler.indexOf('m.station <> invalid and key = "play"') < handler.indexOf("toggle(playerPaused"), "before any toggle");
  // tvOS's station player leads its button row with Pause, disabled at 0.4
  // opacity, before the quality pill; Android TV's draws none.
  assert.match(
    player,
    /p\.translation = \[\(uiScreenWidth\(\) - w\) \\ 2, 952\]\n(?:\s+'[^\n]*\n)*\s+if m\.station <> invalid\n\s+m\.pauseOff = uiButton\(m\.overlay, "pauseOff", "", "s", p\.translation\[0\] - 20 - 64, 952, true, "lucide-pause-filled\.png"\)\n\s+m\.pauseOff\.opacity = 0\.4\n\s+end if/,
  );
  assert.doesNotMatch(player, /m\.controls\.pauseOff|m\.controls\["pauseOff"\]|row\.Push\("pauseOff"\)/, "not a control focus can reach");
  assert.equal(player.match(/m\.pauseOff = /g).length, 1, "drawn once, beside the pill");
});

test("a top-level section is built on its first visit and kept for the session", () => {
  const tabs = readRoot("components/views/TabsView.brs");
  assert.match(body(tabs, "show"), /v = m\.views\[key\]\n\s+if v = invalid\n\s+route = libraryTabView\(key\)\n\s+v = CreateObject\("roSGNode", route\.view\)[^]*?m\.views\[key\] = v\n\s+end if\n\s+v\.visible = true/);
  // Only a library list change, Hide kids' content and Preferences' Home rows rebuild one.
  assert.equal(tabs.match(/drop\(/g).length, 4, "close, drop itself, onOwed and preferencesClosed");
  // The player covers the tabs and Back uncovers them: push only hides the view under it.
  const scene = readRoot("components/MainScene.brs");
  const push = body(scene, "push");
  assert.match(push, /if m\.stack\.Count\(\) > 0 then m\.stack\.Peek\(\)\.visible = false/);
  assert.doesNotMatch(push, /drop\(|removeChild|pop\(/);
  assert.match(body(scene, "onNavigate"), /else if n\.to = "details" or n\.to = "player"\n\s+' [^\n]+\n\s+if n\.replace <> invalid and n\.replace then pop\(\)/, "only a replacing view pops the one under it");
});

test("a menu row a page handles itself runs with the page's own m: a song's Favorite, More's Start over and Dismiss", () => {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  // The menu's row 0 chosen, as OptionMenu reports it.
  writeFileSync(
    join(root, "build/tests/remote-act-stub.brs"),
    `function chooseRow(t as object, id as string) as object
    m.menuNode = invalid
    m.current = invalid
    m.menuTarget = t
    m.menuRows = [{ id: id }]
    onItemMenuChosen({ getData: rowZero })
    return { navigate: m.top.navigate, called: m.top.called, favorites: m.songFavorites, redrawn: m.redrawn }
end function

function rowZero() as integer
    return 0
end function

function songRow(id as string) as object
    m.global = { me: { profiles: [{ id: "p1", kid: false }] }, profileId: "p1", music: {} }
    m.top = {}
    m.songFavorites = {}
    m.redrawn = 0
    m.list = { itemFocused: 0 }
    song = { id: "s1", title: "Song", albumTitle: "Album", artistId: "a1", artistName: "A", albumId: "b1", albumArtistId: "a1" }
    return chooseRow(songMenuTarget([song], "album"), id)
end function

function moreRow(id as string) as object
    m.global = { me: { profiles: [{ id: "p1", kid: false }] }, profileId: "p1", music: {} }
    m.top = {}
    m.songFavorites = invalid
    m.redrawn = invalid
    m.tg = invalid
    m.tgItem = { id: "m1", kind: "movie" }
    t = { item: m.tgItem, kind: "movie" }
    t.act = togetherMore
    return chooseRow(t, id)
end function

sub drawSongs()
    m.redrawn = m.redrawn + 1
end sub

sub netCall(op as string, params as object, query as object, body as dynamic, callback as string)
    m.top.called = { op: op, params: params }
end sub

sub netLoad(name as string, args as object, callback as string)
    m.top.called = { op: name, params: args }
end sub
`,
  );
  const v = brsValues(
    { favorite: 'songRow("favorite")', start: 'moreRow("start")', dismiss: 'moreRow("dismiss")' },
    [
      "components/common/ui.brs",
      "components/common/menu.brs",
      "components/common/songs.brs",
      "components/common/together.brs",
      "components/common/dismiss.brs",
      "build/tests/remote-act-stub.brs",
    ],
  );
  assert.deepEqual(v.favorite.favorites, { s1: true }, "the row's star turns on");
  assert.equal(v.favorite.redrawn, 1);
  assert.equal(v.favorite.called.op, "putFavorite");
  // brs keeps a key set with a dot in lower case.
  assert.deepEqual(v.start.navigate, { to: "player", item: { id: "m1", kind: "movie" }, positionms: 0 });
  assert.deepEqual(v.dismiss.called, { op: "dismissWatchState", params: { profileId: "p1", itemId: "m1" } });
});

test("Play on a playlist's row plays the playlist from that row; OK opens the row's page, and plays only a song", () => {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  writeFileSync(
    join(root, "build/tests/remote-playlist-stub.brs"),
    `' A playlist focused on its second row, e: a movie, a song or an album.
function playlistRow(music as boolean, e as object, key as string) as object
    m.global = { me: { profiles: [{ id: "p1", kid: false }] }, profileId: "p1", music: {} }
    m.top = { params: { list: { id: "pl1", name: "Mix" } } }
    m.menuNode = invalid
    m.current = "entries"
    m.music = music
    m.starting = false
    m.notice = {}
    m.entryId = invalid
    m.list = { itemFocused: 1 }
    m.entries = [{ id: "r1" }, e]
    m.rows = [{ entryId: e.id, itemId: "m1", kind: e.kind, item: e.item }]
    m.states = {}
    m.layout = [["play"], ["entries"]]
    m.called = invalid
    if key = "select"
        onEntry({ getData: second })
        taken = true
    else
        taken = onKeyEvent(key, true)
    end if
    return { taken: taken, called: m.called, entryId: m.entryId, navigate: m.top.navigate }
end function

function second() as integer
    return 1
end function

sub netLoad(name as string, args as object, callback as string)
    m.called = { name: name, args: args, callback: callback }
end sub
`,
  );
  const movie = '{ id: "r2", kind: "movie", item: { id: "m1", kind: "movie" } }';
  const song = '{ id: "r2", kind: "song", song: { id: "s1", title: "Song" } }';
  const album = '{ id: "r2", kind: "album", album: { id: "b1", title: "Low Tide" } }';
  const v = brsValues(
    {
      video: `playlistRow(false, ${movie}, "play")`,
      song: `playlistRow(true, ${song}, "play")`,
      album: `playlistRow(true, ${album}, "play")`,
      okVideo: `playlistRow(false, ${movie}, "select")`,
      okSong: `playlistRow(true, ${song}, "select")`,
      okAlbum: `playlistRow(true, ${album}, "select")`,
    },
    ["components/common/ui.brs", "components/common/view.brs", "components/common/menu.brs", "components/views/PlaylistView.brs", "build/tests/remote-playlist-stub.brs"],
  );
  const fromRow = { name: "playOrder", args: { profileId: "p1", playlistId: "pl1" }, callback: "onOrder" };
  for (const k of ["song", "album"]) assert.deepEqual(v[k], { taken: true, called: fromRow, entryId: "r2", navigate: null }, k);
  const fromRows = { to: "player", item: { id: "m1", kind: "movie" }, editionId: null, queue: [], playlistId: "pl1", index: 0, containerName: "Mix", containerCount: 1 };
  assert.deepEqual(v.video, { taken: true, called: null, entryId: "r2", navigate: fromRows }, "a video playlist plays from the rows it holds, with no second read");
  assert.deepEqual(v.okVideo, { taken: true, called: null, entryId: null, navigate: { to: "details", item: { id: "m1", kind: "movie" } } });
  assert.deepEqual(v.okAlbum, { taken: true, called: null, entryId: null, navigate: { to: "details", view: "AlbumView", album: { id: "b1", title: "Low Tide" } } });
  assert.deepEqual(v.okSong, { taken: true, called: fromRow, entryId: "r2", navigate: null }, "a song has no page");
});

test("OK on a collection's movie opens the movie, and Play plays the collection from it", () => {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  writeFileSync(
    join(root, "build/tests/remote-collection-stub.brs"),
    `function collectionRow(key as string) as object
    m.global = { me: { profiles: [{ id: "p1", kid: false }] }, profileId: "p1", music: {} }
    m.top = { params: { collection: { id: "c1", name: "Saga" } } }
    m.menuNode = invalid
    m.current = "movies"
    m.progress = invalid
    m.states = { m2: { positionMs: 5000, watched: false, editionId: "ed2" } }
    m.movies = [{ id: "m1", kind: "movie" }, { id: "m2", kind: "movie" }]
    m.controls = { movies: { itemFocused: 1 } }
    if key = "select"
        onMovie({ getData: second })
        taken = true
    else
        taken = onKeyEvent(key, true)
    end if
    return { taken: taken, navigate: m.top.navigate }
end function

function second() as integer
    return 1
end function
`,
  );
  const v = brsValues(
    { ok: 'collectionRow("select")', play: 'collectionRow("play")' },
    ["components/common/ui.brs", "components/common/view.brs", "components/common/menu.brs", "components/views/CollectionView.brs", "build/tests/remote-collection-stub.brs"],
  );
  assert.deepEqual(v.ok, { taken: true, navigate: { to: "details", item: { id: "m2", kind: "movie" } } });
  const inside = { to: "player", item: { id: "m2", kind: "movie" }, collectionId: "c1", index: 1, containerName: "Saga", containerCount: 2, editionId: "ed2" };
  assert.deepEqual(v.play, { taken: true, navigate: inside }, "inside the collection, as a playlist's row plays");
});

test("Play on a video, album or title tile in a page plays it as its own page's Play does", () => {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  // The view's state merged into m; netLoad records instead of sending.
  writeFileSync(
    join(root, "build/tests/remote-page-stub.brs"),
    `function playOn(state as object) as object
    m.global = { me: { profiles: [{ id: "p1", kid: false }] }, profileId: "p1", music: {} }
    m.top = {}
    m.menuNode = invalid
    m.layout = []
    m.rings = {}
    m.Append(state)
    taken = onKeyEvent("play", true)
    return { taken: taken, navigate: m.top.navigate, called: m.top.called }
end function

sub netLoad(name as string, args as object, callback as string)
    m.top.called = name
end sub

sub netCall(op as string, params as object, query as object, body as dynamic, callback as string)
    m.top.called = op
end sub
`,
  );
  const common = ["components/common/ui.brs", "components/common/view.brs", "components/common/menu.brs", "build/tests/remote-page-stub.brs"];
  const video = (id) => `{ id: "${id}", title: "Clip", channelId: "c1", channelTitle: "Chan", positionMs: 0, watched: false }`;
  const on = (view, cases) => brsValues(cases, [...common.slice(0, 3), `components/views/${view}.brs`, common[3]]);
  const channel = on("ChannelView", { grid: `playOn({ page: {}, current: "grid", videos: [${video("v1")}, ${video("v2")}], controls: { grid: { itemFocused: 1 } } })` });
  assert.equal(channel.grid.taken, true, "a channel's video tile");
  assert.equal(channel.grid.navigate.to, "player");
  assert.equal(channel.grid.navigate.item.id, "v2");
  const page = on("VideoView", {
    more: `playOn({ d: { video: ${video("v1")}, more: [${video("v2")}] }, current: "m0", neighbors: {} })`,
    next: `playOn({ d: { video: ${video("v1")}, more: [] }, current: "next", neighbors: { next: { to: "details", view: "VideoView", video: ${video("v3")}, replace: true } } })`,
  });
  assert.equal(page.more.navigate.item.id, "v2", "More from the channel");
  assert.equal(page.next.navigate.item.id, "v3", "the next video's card");
  const related = on("DetailsView", {
    shelf: 'playOn({ d: { item: { id: "m1", kind: "movie" }, states: {} }, current: "related0", related: [{ items: [{ id: "m2", kind: "movie" }] }], controls: { related0: { rowItemFocused: [0, 0] } } })',
  });
  assert.deepEqual(related.shelf, { taken: true, navigate: { to: "player", item: { id: "m2", kind: "movie" } }, called: null }, "a related shelf's title");
  const artist = on("ArtistView", {
    album: 'playOn({ page: {}, artist: { id: "a1", name: "A" }, current: "albums", albums: [{ id: "b1", title: "Low Tide", artistId: "a1", artistName: "A" }], controls: { albums: { rowItemFocused: [0, 0] } } })',
  });
  assert.deepEqual(artist.album, { taken: true, navigate: null, called: "rest" }, "an artist's album loads its songs to play");
});

test("a channel's Play, on its page or its tile, resumes its video in progress, else plays its newest", () => {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  const tasks = readRoot("components/tasks/ApiTask.brs");
  // The loader runs alone over a fake server: brs cannot parse the task's try.
  writeFileSync(
    join(root, "build/tests/remote-channel-stub.brs"),
    `${body(tasks, "loadChannel")}

${body(tasks, "loadChannelPlay")}

' going is the channel's videos in progress; v9 is its newest.
function send(op as string, params = {} as object, query = {} as object, body = invalid as dynamic) as object
    GetGlobalAA().calls.Push({ op: op, params: params, query: query })
    if op = "getYouTubeChannel" then return { ok: true, data: { id: "c1" } }
    if query.inProgress = true then return { ok: true, data: { items: GetGlobalAA().going } }
    return { ok: true, data: { items: [{ id: "v9" }] } }
end function

function sendAll(op as string, params as object, query as object, max = 0 as integer, offset = 0 as dynamic) as object
    return { ok: true, data: [{ id: "v9" }, { id: "v8" }], nextOffset: invalid }
end function

function done(data as object) as object
    return { ok: true, data: data }
end function

function favoriteOf(profileId as string, itemId as string) as boolean
    return false
end function

function channelLoad(going as object) as object
    GetGlobalAA().calls = []
    GetGlobalAA().going = going
    r = loadChannel({ channelId: "c1", profileId: "p1" })
    return { resume: r.data.resume, calls: GetGlobalAA().calls }
end function

' Where a channel tile's Play goes, from what the slim load reads.
function channelPlayLoad(going as object) as object
    GetGlobalAA().calls = []
    GetGlobalAA().going = going
    r = loadChannelPlay({ channelId: "c1" })
    return { route: controlsChannelPlay(r.data.resume, r.data.videos), calls: GetGlobalAA().calls }
end function

function channelPage(resume as dynamic, videos as object) as object
    m.global = { me: { profiles: [{ id: "p1", kid: false }] }, profileId: "p1", music: {} }
    m.top = {}
    m.menuNode = invalid
    m.page = {}
    m.current = "play"
    m.resume = resume
    m.videos = videos
    onKeyEvent("OK", true)
    return m.top.navigate
end function
`,
  );
  const v1 = '{ id: "v1" }';
  const v5 = '{ id: "v5", positionMs: 4000 }';
  const v = brsValues(
    {
      loaded: `channelLoad([${v5}])`,
      none: "channelLoad([])",
      tileResume: `channelPlayLoad([${v5}])`,
      tileNewest: "channelPlayLoad([])",
      pageResume: `channelPage(${v5}, [${v1}, ${v5}])`,
      pageNewest: `channelPage(invalid, [${v1}, ${v5}])`,
      pageEmpty: "channelPage(invalid, [])",
    },
    ["components/common/ui.brs", "components/common/view.brs", "components/common/menu.brs", "components/views/ChannelView.brs", "build/tests/remote-channel-stub.brs"],
  );
  const asked = v.loaded.calls.find((c) => c.query.inProgress);
  assert.deepEqual(asked, { op: "listYouTubeVideos", params: {}, query: { channelId: "c1", inProgress: true, sort: "newest", limit: 1 } }, "the newest video in progress");
  assert.deepEqual(v.loaded.resume, { id: "v5", positionMs: 4000 });
  assert.equal(v.none.resume, null, "a channel with none in progress resumes nothing");
  assert.deepEqual(v.tileResume.route, { to: "player", item: { id: "v5", positionMs: 4000 } }, "a tile resumes what its page resumes");
  assert.deepEqual(v.tileResume.calls, [asked], "from its one video in progress");
  assert.deepEqual(v.tileNewest.route, { to: "player", item: { id: "v9" } }, "else plays the newest, as its page does");
  assert.deepEqual(v.tileNewest.calls[1], { op: "listYouTubeVideos", params: {}, query: { channelId: "c1", sort: "newest", limit: 1 } }, "the one newest video, not the channel's every video");
  assert.equal(v.tileNewest.calls.length, 2);
  assert.deepEqual(v.pageResume, { to: "player", item: { id: "v5", positionMs: 4000 } }, "the page resumes the video in progress");
  assert.deepEqual(v.pageNewest, { to: "player", item: { id: "v1" } }, "else its newest");
  assert.equal(v.pageEmpty, null);
  const channel = readRoot("components/views/ChannelView.brs");
  assert.match(body(channel, "onChannel"), /m\.resume = r\.data\.resume/);
  assert.match(body(channel, "onPatch"), /m\.resume = r\.data\.resume/);
  assert.match(body(channel, "header"), /uiButton\(m\.head, "play", controlsPlayLabel\(m\.resume <> invalid\)/, "the button reads Resume when it resumes");
  assert.match(body(readRoot("components/common/menu.brs"), "onItemMenuChannel"), /controlsChannelPlay\(r\.data\.resume, r\.data\.videos\)/, "a tile plays what the page plays");
});

// libraryDraw is Rnd's: the test holds which videos are dealt, not where.
test("a channel's Shuffle deals every video, read whole while some are still to load", () => {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  writeFileSync(
    join(root, "build/tests/channel-shuffle-stub.brs"),
    `sub netLoad(name as string, args as object, callback as string)
    m.loaded = { name: name, args: args, callback: callback }
end sub

function batchMore() as boolean
    return m.more
end function

function everyVideo() as object
    return { ok: true, data: [{ id: "v1", title: "One" }, { id: "v2", title: "Two" }] }
end function

function dealt(n as dynamic) as object
    if n = invalid then return invalid
    ids = [n.item.id]
    for each v in n.queue
        ids.Push(v.id)
    end for
    ids.Sort()
    return { to: n.to, ids: ids }
end function

function shufflePress(more as boolean) as object
    m.global = { me: { profiles: [{ id: "p1", kid: false }] }, profileId: "p1", music: {} }
    m.top = {}
    m.menuNode = invalid
    m.page = {}
    m.current = "shuffle"
    m.channel = { id: "c1" }
    m.videos = [{ id: "v1", title: "One" }]
    m.more = more
    m.loaded = invalid
    onKeyEvent("OK", true)
    return { loaded: m.loaded, played: dealt(m.top.navigate) }
end function

function shuffleRead() as object
    m.top = {}
    onShuffleVideos({ getData: everyVideo })
    return dealt(m.top.navigate)
end function
`,
  );
  const v = brsValues(
    { loaded: "shufflePress(false)", more: "shufflePress(true)", read: "shuffleRead()" },
    ["components/common/ui.brs", "components/common/view.brs", "components/common/menu.brs", "components/views/ChannelView.brs", "build/tests/channel-shuffle-stub.brs"],
  );
  assert.deepEqual(v.loaded, { loaded: null, played: { to: "player", ids: ["v1"] } }, "every video loaded: dealt from them");
  assert.deepEqual(v.more.played, null, "nothing plays before the rest is read");
  assert.deepEqual(v.more.loaded, { name: "rest", args: { op: "listYouTubeVideos", params: {}, query: { channelId: "c1" }, offset: 0 }, callback: "onShuffleVideos" }, "every video of the channel");
  assert.deepEqual(v.read, { to: "player", ids: ["v1", "v2"] }, "dealt from every video read");
});

test("Play on a show or season tile plays what its page's Play plays: the next episode the progress names, else read from its episodes", () => {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  const tasks = readRoot("components/tasks/ApiTask.brs");
  writeFileSync(
    join(root, "build/tests/remote-show-stub.brs"),
    `${body(tasks, "loadNextEpisode")}

${body(tasks, "statesById")}

function showReady() as boolean
    m.global = { me: { profiles: [{ id: "p1", kid: false }] }, profileId: "p1", music: {} }
    return true
end function

sub netLoad(name as string, args as object, callback as string)
    m.top.loaded = { name: name, args: args, callback: callback }
end sub

' Play on t, then the episode the load answers.
function showPlay(t as object, episode as dynamic) as object
    m.top = {}
    taken = itemMenuPlay(t)
    loaded = m.top.loaded
    GetGlobalAA().answerData = { episode: episode }
    if loaded <> invalid and loaded.callback = "onItemMenuEpisodes" then onItemMenuEpisodes({ getData: showAnswer })
    return { taken: taken, loaded: loaded, navigate: m.top.navigate }
end function

function showAnswer() as object
    return { ok: true, data: GetGlobalAA().answerData }
end function

' Show sh1: specials s0 listed first, then s1 with e1 and e2, then s2 with e3.
function sendAll(op as string, params as object, query as object, max = 0 as integer, offset = 0 as dynamic) as object
    GetGlobalAA().calls.Push({ op: op, query: query })
    if op = "listWatchStates" then return { ok: true, data: GetGlobalAA().states }
    if query.parentId = "sh1" then return { ok: true, data: [{ id: "s0", seasonNumber: 0 }, { id: "s1", seasonNumber: 1 }, { id: "s2", seasonNumber: 2 }] }
    return { ok: true, data: { s0: [{ id: "x1", seasonNumber: 0 }], s1: [{ id: "e1", seasonNumber: 1 }, { id: "e2", seasonNumber: 1 }], s2: [{ id: "e3", seasonNumber: 2 }] }[query.parentId] }
end function

function done(data as object) as object
    return { ok: true, data: data }
end function

' The episode the load picks for itemId over the profile's states.
function nextLoad(itemId as string, show as boolean, states as object) as object
    GetGlobalAA().calls = []
    GetGlobalAA().states = states
    r = loadNextEpisode({ itemId: itemId, profileId: "p1", show: show })
    return { episode: r.data.episode.id, calls: GetGlobalAA().calls }
end function
`,
  );
  const show = (progress) => `itemMenuTitle({ id: "sh1", kind: "show", title: "Show" }, {}, ${progress})`;
  const season = 'itemMenuTitle({ id: "s9", kind: "season", title: "Season 1", showId: "sh1" }, {}, {})';
  const e1 = '{ id: "e1", seasonNumber: 1 }';
  const watched = (id, day = "01") => `{ itemId: "${id}", watched: true, positionMs: 0, lastPlayedAt: "2026-12-${day}T00:00:00Z" }`;
  const v = brsValues(
    {
      ready: "showReady()",
      fresh: `showPlay(${show("{}")}, ${e1})`,
      next: `showPlay(${show('{ sh1: { nextEpisodeId: "e9", inProgress: false, unwatched: 2, episodes: 3 } }')}, invalid)`,
      season: `showPlay(${season}, ${e1})`,
      none: `showPlay(${show("{}")}, invalid)`,
      first: "nextLoad(\"sh1\", true, [])",
      after: `nextLoad("sh1", true, [${watched("e1")}])`,
      going: `nextLoad("sh1", true, [${watched("e1")}, { itemId: "e3", watched: false, positionMs: 5000, lastPlayedAt: "2026-12-02T00:00:00Z" }])`,
      all: `nextLoad("sh1", true, [${watched("e1")}, ${watched("e2", "02")}, ${watched("e3", "03")}])`,
      inSeason: `nextLoad("s1", false, [${watched("e1")}])`,
    },
    ["components/common/ui.brs", "components/common/menu.brs", "build/tests/remote-show-stub.brs"],
  );
  assert.deepEqual(v.next, { taken: true, loaded: null, navigate: { to: "player", item: { id: "e9" } } }, "the next episode its progress names, read from nothing");
  assert.deepEqual(v.fresh.loaded, { name: "nextEpisode", args: { itemId: "sh1", profileId: "p1", show: true }, callback: "onItemMenuEpisodes" }, "a show the progress names none for reads it");
  assert.deepEqual(v.fresh.navigate, { to: "player", item: { id: "e1", seasonNumber: 1 } }, "never its page");
  assert.equal(v.season.taken, true);
  assert.deepEqual(v.season.loaded.args, { itemId: "s9", profileId: "p1", show: false });
  assert.deepEqual(v.season.navigate, { to: "player", item: { id: "e1", seasonNumber: 1 } }, "a season plays as its page does, never opening it");
  assert.equal(v.none.navigate, null, "a show without episodes plays nothing");
  assert.equal(v.first.episode, "e1", "nothing watched: its first episode, never a special");
  assert.equal(v.after.episode, "e2", "the episode after the last watched, as the page reads it");
  assert.equal(v.going.episode, "e3", "the episode in progress");
  assert.equal(v.all.episode, "e1", "all watched: from its first again");
  assert.deepEqual(
    v.after.calls.map((c) => [c.op, c.query.parentId]),
    [["listItems", "sh1"], ["listItems", "s1"], ["listItems", "s2"], ["listItems", "s0"], ["listWatchStates", "sh1"]],
    "its episodes, specials last as its page lists them, and their states alone",
  );
  assert.equal(v.inSeason.episode, "e2");
  assert.deepEqual(v.inSeason.calls.map((c) => [c.op, c.query.parentId]), [["listItems", "s1"], ["listWatchStates", "s1"]]);
});

test("Play on a track row plays as OK on it does: on through the list it is in", () => {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  writeFileSync(
    join(root, "build/tests/remote-track-stub.brs"),
    `function trackPlay(state as object, key as string) as object
    m.global = { me: { profiles: [{ id: "p1", kid: false }] }, profileId: "p1", music: {} }
    m.top = {}
    m.menuNode = invalid
    m.songFavorites = {}
    m.Append(state)
    if key = "select"
        if m.grid <> invalid then onPick({ getData: second }) else onSong({ getData: second })
        taken = true
    else
        taken = onKeyEvent(key, true)
    end if
    return { taken: taken, music: m.global.music.command }
end function

function second() as integer
    return 1
end function

function batchMore() as boolean
    return false
end function

sub netLoad(name as string, args as object, callback as string)
end sub
`,
  );
  const songs = '[{ id: "s1", title: "One", albumTitle: "Low Tide" }, { id: "s2", title: "Two", albumTitle: "Low Tide" }]';
  const album = `{ current: "songs", songs: ${songs}, list: { itemFocused: 1 }, album: { id: "b1", title: "Low Tide" } }`;
  const artist = `{ page: {}, current: "songs", popular: ${songs}, list: { itemFocused: 1 }, artist: { id: "a1", name: "A" } }`;
  const grid = `{ current: "grid", view: "songs", items: ${songs}, grid: { content: {}, itemFocused: 1 } }`;
  const common = ["components/common/ui.brs", "components/common/view.brs", "components/common/menu.brs", "components/common/music.brs", "components/common/songs.brs"];
  const run = (view, state, more = []) =>
    brsValues({ play: `trackPlay(${state}, "play")`, ok: `trackPlay(${state}, "select")` }, [...common, ...more, `components/views/${view}.brs`, "build/tests/remote-track-stub.brs"]);
  const listing = ["components/common/stations.brs", "components/common/listing.brs", "components/common/bar.brs"];
  for (const [name, v] of [["album", run("AlbumView", album)], ["artist", run("ArtistView", artist)], ["songs", run("MediaView", grid, listing)]]) {
    assert.equal(v.play.taken, true, name);
    assert.deepEqual(v.play.music, v.ok.music, `${name}: Play is OK`);
    assert.equal(v.play.music.songs.length, 2, `${name}: on through its list`);
    assert.equal(v.play.music.index, 1, name);
  }
});

test("an artist's page Play plays its songs oldest album first, as its tile's Play does", () => {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  writeFileSync(
    join(root, "build/tests/remote-artist-stub.brs"),
    `' The artist's songs as the server's released sort lists them, by album year.
function artistPlay() as object
    m.global = { music: {} }
    m.shuffle = false
    m.artist = { id: "a1", name: "A" }
    onAllSongs({ getData: function() as object
        return { ok: true, data: [{ id: "s2", albumId: "b2", year: 2004 }, { id: "s1", albumId: "b1", year: 1990 }] }
    end function })
    return m.global.music.command
end function
`,
  );
  const v = brsValues({ page: "artistPlay()" }, ["components/common/ui.brs", "components/common/view.brs", "components/common/menu.brs", "components/common/music.brs", "components/common/songs.brs", "components/views/ArtistView.brs", "build/tests/remote-artist-stub.brs"]);
  assert.deepEqual(v.page.songs.map((s) => s.id), ["s2", "s1"], "in the server's order");
  assert.equal(v.page.index, 0, "from its first");
  assert.ok(readRoot("components/views/ArtistView.brs").includes("musicArtistLoad(m.artist.id)"), "oldest album first, as musicArtistLoad has it");
  assert.match(readRoot("components/views/ArtistView.brs"), /if m\.shuffle\n(?:\s+'[^\n]*\n)*\s+netLoad\("rest", \{ op: "listMusicSongs", params: \{\}, query: \{ artistId: m\.artist\.id, sort: "released" \}, offset: 0 \}, "onAllSongs"\)/, "a Shuffle deals from every song");
});

test("Play on a playlist or collection reads only its rows, its place and the edition the movie it starts resumes in", () => {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  const tasks = readRoot("components/tasks/ApiTask.brs");
  writeFileSync(
    join(root, "build/tests/remote-container-stub.brs"),
    `${body(tasks, "loadContainerPlay")}

${body(tasks, "stateOf")}

' Collection c1 holds m1 and m2, its place at m2, which was left in edition ed2.
function send(op as string, params = {} as object, query = {} as object, body = invalid as dynamic) as object
    GetGlobalAA().calls.Push(op)
    if op = "getWatchState" and params.itemId = "m2" then return { ok: true, data: { itemId: "m2", positionMs: 9000, watched: false, editionId: "ed2" } }
    if op = "getWatchState" then return { ok: false }
    return { ok: true, data: { status: "next", index: 1, itemId: "m2" } }
end function

function sendAll(op as string, params as object, query as object, max = 0 as integer, offset = 0 as dynamic) as object
    GetGlobalAA().calls.Push(op)
    if op = "listCollectionMovies" then return { ok: true, data: [{ id: "m1", kind: "movie", parsedTitle: "One" }, { id: "m2", kind: "movie", parsedTitle: "Two" }] }
    return { ok: true, data: [{ kind: "movie", entryId: "r1", itemId: "m1", item: { id: "m1", kind: "movie", parsedTitle: "One" } }, { kind: "movie", entryId: "r2", itemId: "m2", item: { id: "m2", kind: "movie", parsedTitle: "Two" } }] }
end function

function done(data as object) as object
    return { ok: true, data: data }
end function

' The load runs at once over the fake server.
sub netLoad(name as string, args as object, callback as string)
    GetGlobalAA().loaded = { name: name, args: args }
    GetGlobalAA().answered = loadContainerPlay(args)
    if callback = "onContainerRows" then onContainerRows({ getData: function() as object
        return GetGlobalAA().answered
    end function })
end sub

sub netCall(op as string, params as object, query as object, body as dynamic, callback as string)
    GetGlobalAA().calls.Push(op)
end sub

' Play, or Start over with restart, on kind c1, then where it goes.
function containerStart(kind as string, restart as boolean) as object
    m.global = { profileId: "p1" }
    m.top = {}
    m.containerRoute = invalid
    GetGlobalAA().calls = []
    containerPlay({ kind: kind, id: "c1", name: "Saga", progress: invalid }, restart)
    return { loaded: GetGlobalAA().loaded, calls: GetGlobalAA().calls, navigate: m.top.navigate, route: m.containerRoute }
end function
`,
  );
  const v = brsValues(
    {
      collection: 'containerStart("collection", false)',
      restart: 'containerStart("collection", true)',
      playlist: 'containerStart("playlist", false)',
    },
    ["components/common/container.brs", "build/tests/remote-container-stub.brs"],
  );
  assert.deepEqual(v.collection.loaded, { name: "containerPlay", args: { kind: "collection", id: "c1", profileId: "p1", restart: false } });
  assert.deepEqual(v.collection.calls, ["listCollectionMovies", "getCollectionProgress", "getWatchState"], "no favorite, holder or every watch state");
  assert.equal(v.collection.navigate.item.id, "m2", "from its place");
  assert.equal(v.collection.navigate.editionId, "ed2", "in the edition the movie was left in");
  assert.equal(v.restart.route.item.id, "m1", "Start over from its first");
  assert.equal(v.restart.route.editionId, undefined, "whose own state names no edition");
  assert.deepEqual(v.restart.calls, ["listCollectionMovies", "getCollectionProgress", "getWatchState", "putCollectionProgress"]);
  assert.deepEqual(v.playlist.calls, ["listPlaylistPlayOrder", "getPlaylistProgress"], "a playlist reads no state");
  assert.equal(v.playlist.navigate.item.id, "m2");
  assert.equal(v.playlist.navigate.playlistId, "c1");
});

// Now playing stays in the stack under a page opened over it, and leaves
// when the music stops: only its own place in the stack goes.
test("Back from a covered view takes it from the stack; from the top it pops", () => {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  const scene = readRoot("components/MainScene.brs");
  const router = ["onNavigate", "unstack", "drop", "leaveBehind", "release"].map((name) => body(scene, name)).join("\n\n");
  writeFileSync(join(root, "build/tests/router-scene.brs"), router);
  writeFileSync(
    join(root, "build/tests/router-stub.brs"),
    `function view(name as string) as object
    return { name: name, isSameNode: sameView, unobserveFieldScoped: ignore, callFunc: callNothing }
end function

function sameView(other as object) as boolean
    return m.name = other.name
end function

sub ignore(field as string)
end sub

function callNothing(name as string) as dynamic
    return invalid
end function

sub removeView(v as object)
    GetGlobalAA().removed.Push(v.name)
end sub

function sender() as object
    return GetGlobalAA().sender
end function

function backTo() as object
    return { to: "back" }
end function

function backFrom(name as string) as object
    m.stack = [view("TabsView"), view("NowPlayingView"), view("DetailsView")]
    m.screens = { removeChild: removeView }
    m.removed = []
    m.popped = false
    m.sender = view(name)
    onNavigate({ getData: backTo, getRoSGNode: sender })
    names = []
    for each v in m.stack
        names.Push(v.name)
    end for
    return { stack: names, removed: m.removed, popped: m.popped }
end function

sub pop()
    m.popped = true
end sub

sub push(name as string, params as object)
end sub

sub root(name as string, params as object)
end sub

sub route()
end sub

sub pick(params as object)
end sub

sub say(text as string)
end sub

sub netCall(op as string, params as object, query as object, body as dynamic, handler as string)
end sub
`,
  );
  const v = brsValues({ covered: 'backFrom("NowPlayingView")', top: 'backFrom("DetailsView")' }, ["build/tests/router-scene.brs", "build/tests/router-stub.brs"]);
  assert.deepEqual(v.covered, { stack: ["TabsView", "DetailsView"], removed: ["NowPlayingView"], popped: false }, "the page over it stays");
  assert.deepEqual(v.top, { stack: ["TabsView", "NowPlayingView", "DetailsView"], removed: [], popped: true });
});
