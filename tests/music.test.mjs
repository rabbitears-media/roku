// The music player's wiring that only a SceneGraph runtime could show; its
// rules are tested in tests/music_test.brs.
import { test } from "node:test";
import assert from "node:assert/strict";
import { mkdirSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { brsValues } from "./brs-eval.mjs";
import { body, read } from "./helpers.mjs";

const root = new URL("..", import.meta.url).pathname;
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
test("a Songs listing answers its args for the queue, except where it loads whole or reversed or favorites, as a server without the parameters has it", () => {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  writeFileSync(
    join(root, "build/tests/media-list-stub.brs"),
    `function songsList(chip as string, reversed as boolean, on as object) as dynamic
    m.global = { health: {} }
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
  const order = body(read("../components/views/PlaylistView.brs"), "playRows");
  assert.match(order, /playSongs\(order\.playables, at, list\.name, m\.shuffle, list\.id, playOrderMore\(m\.global\.profileId, list\.id, rows, order\.playables\)\)/);
  const menu = body(read("../components/common/menu.brs"), "onItemMenuOrder");
  assert.match(menu, /w = musicWindow\(songs, 0, playOrderMore\(m\.global\.profileId, m\.menuPlaylistId, r\.data, songs\)\)\s+m\.global\.music\.command = \{ op: "play", songs: w\.songs, index: 0, .*more: w\.more \}/);
});

// The MusicPlayer's handlers driven in order under brs, without its init,
// which makes the Audio node and timers, and its alert, which makes a
// dialog: m.audio is a plain AA whose state each step sets, and every call
// and load sent is recorded in m.sent.
function musicPlayer(name, stub) {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  const player = music.replace(/^sub init\(\)[\s\S]*?^end sub$/m, "").replace(/^sub alert\([\s\S]*?^end sub$/m, "");
  writeFileSync(join(root, `build/tests/${name}-player.brs`), player);
  writeFileSync(
    join(root, `build/tests/${name}-stub.brs`),
    `sub musicSetUp(repeat as string)
    m.global = { server: "http://s", home: { url: "", at: 0 }, trust: "stock", profileId: "p1" }
    m.top = {}
    m.audio = { state: "none", position: 0, duration: 0, control: "", errorMsg: "bad codec", errorCode: -5 }
    m.report = {}
    m.ends = {}
    m.sent = []
    m.alerts = []
    m.queue = [{ id: "s1", entry: 1, title: "One" }, { id: "s2", entry: 2, title: "Two" }]
    m.ordered = m.queue
    m.entries = 2
    m.index = 0
    m.from = "Album"
    m.playlistId = invalid
    m.shuffle = false
    m.repeat = repeat
    m.stream = invalid
    m.failures = 0
    m.station = invalid
    m.saved = invalid
    m.heldMs = invalid
    m.startMs = 0
    m.pausedAt = invalid
    m.resuming = false
    m.more = invalid
    m.loadingMore = false
    m.tuning = false
    m.retries = 0
    m.onAir = invalid
    m.published = invalid
end sub

function reply(data as object) as object
    GetGlobalAA().replyData = data
    return { getData: replyData }
end function

function replyData() as object
    return GetGlobalAA().replyData
end function

' The song's startPlayback answered with session id.
function started(id as string) as object
    return reply({ ok: true, data: { sessionId: id, streamUrl: "/stream/" + id, streamKind: "hls", positionMs: 0 } })
end function

function ended() as object
    out = []
    for each s in m.sent
        if s.op = "endPlayback" then out.Push(s.params.sessionId)
    end for
    return out
end function

function songLoads() as object
    out = []
    for each s in m.sent
        if s.op = "song" then out.Push(s.args)
    end for
    return out
end function

sub alert(message as string)
    m.alerts.Push(message)
end sub

sub netLoad(name as string, args as object, handler as string)
    m.sent.Push({ op: name, args: args })
end sub

sub netCall(op as string, params as object, query as object, body as dynamic, handler as string)
    m.sent.Push({ op: op, params: params, body: body })
end sub

sub netDrop(handler as string)
end sub

' brs has no Uptime.
function Uptime(dummy as integer) as float
    return 0.0
end function
${stub}`,
  );
  return [`build/tests/${name}-player.brs`, `build/tests/${name}-stub.brs`];
}

// Apple's MusicPlayer counts failures until a song ends or one is picked,
// and finish() ends each failed song's session.
test("songs that start but will not play stop the queue at the third, each session ended", () => {
  const files = musicPlayer(
    "music-fails",
    `function failLoop() as object
    musicSetUp("all")
    startSong()
    for i = 1 to 6
        if m.index < 0 then exit for
        onSong(started("x" + i.ToStr()))
        m.audio.state = "error"
        onState()
        m.audio.state = "stopped"
        onFailover(reply({ ok: false, status: 409, code: "http", message: "Nothing left to try." }))
    end for
    return { index: m.index, ended: ended(), loads: songLoads().Count(), alerts: m.alerts.Count() }
end function

' Two fail, the third plays to its end, then two more fail.
function endedBetween() as object
    musicSetUp("all")
    startSong()
    for i = 1 to 5
        onSong(started("x" + i.ToStr()))
        m.audio.state = "error"
        if i = 3 then m.audio.state = "finished"
        onState()
        m.audio.state = "stopped"
        if i <> 3 then onFailover(reply({ ok: false, status: 409, code: "http", message: "Nothing left to try." }))
    end for
    return { index: m.index, failures: m.failures, alerts: m.alerts.Count() }
end function
`,
  );
  const v = brsValues({ r: "failLoop()", between: "endedBetween()" }, files);
  assert.deepEqual(v.r, { index: -1, ended: ["x1", "x2", "x3"], loads: 3, alerts: 1 });
  assert.deepEqual(v.between, { index: 1, failures: 2, alerts: 0 }, "a song that ends starts the count again");
});

// Apple's PlayerAfterMusic pauses the music before a video starts; the
// queue stays for the mini player and Now playing once the video closes.
test("a video holds the music where it was and keeps the queue", () => {
  const files = musicPlayer(
    "music-hold",
    `function held() as object
    musicSetUp("off")
    startSong()
    onSong(started("x1"))
    m.audio.state = "playing"
    m.audio.position = 42.5
    onCommand(reply({ op: "hold" }))
    out = { ended: ended(), control: m.audio.control, index: m.index, queued: m.queue.Count(), now: m.top.now }
    onCommand(reply({ op: "toggle" }))
    resumed = songLoads()[1]
    out.resumed = { songId: resumed.songId, positionMs: resumed.positionMs }
    return out
end function

' Held while its startPlayback is out: the session it opens is ended.
function heldWhileStarting() as object
    musicSetUp("off")
    startSong()
    onCommand(reply({ op: "hold" }))
    onSong(started("x1"))
    return { ended: ended(), stream: m.stream <> invalid, control: m.audio.control }
end function
`,
  );
  const v = brsValues({ held: "held()", starting: "heldWhileStarting()" }, files);
  assert.deepEqual(v.held.ended, ["x1"]);
  assert.equal(v.held.control, "stop");
  assert.equal(v.held.index, 0);
  assert.equal(v.held.queued, 2);
  assert.equal(v.held.now.song.id, "s1");
  assert.equal(v.held.now.playing, false);
  assert.deepEqual(v.held.resumed, { songId: "s1", positionMs: 42500 }, "play starts it again where it was");
  assert.deepEqual(v.starting, { ended: ["x1"], stream: false, control: "stop" });
  const scene = read("../components/MainScene.brs");
  assert.match(body(scene, "push"), /if name = "player" then m\.global\.music\.command = \{ op: "hold" \}/);
  assert.match(body(scene, "root"), /m\.global\.music\.command = \{ op: "stop" \}/, "leaving for a root view still stops it");
});

// tuneIn sets the queue aside where holdSong would hold it: at the stream's
// position once one plays, else where the song was to start.
test("tuning in sets the song aside where it was, or where it was to start", () => {
  const files = musicPlayer(
    "music-tune",
    `function tunedFrom(playing as boolean) as object
    musicSetUp("off")
    m.heldMs = 90000
    startSong()
    if playing
        onSong(started("x1"))
        m.audio.state = "playing"
        m.audio.position = 42.5
    end if
    tuneIn({ id: "st1", name: "Radio" })
    stopStation()
    return { heldMs: m.heldMs, index: m.index }
end function
`,
  );
  const v = brsValues({ starting: "tunedFrom(false)", playing: "tunedFrom(true)" }, files);
  assert.deepEqual(v.starting, { heldMs: 90000, index: 0 }, "a song still starting comes back at its start");
  assert.deepEqual(v.playing, { heldMs: 42500, index: 0 }, "a playing song comes back where it was");
});

// A paused Audio node would resume against the old address and fail there.
test("a song paused when the server moves starts again at the new address where it was", () => {
  const files = musicPlayer(
    "music-moved",
    `function moved() as object
    musicSetUp("off")
    startSong()
    onSong(started("x1"))
    m.audio.state = "paused"
    m.audio.position = 30
    m.global.server = "http://t"
    onServerMoved()
    out = { ended: ended(), control: m.audio.control, playing: m.top.now.playing }
    onCommand(reply({ op: "toggle" }))
    out.at = songLoads()[1].positionMs
    return out
end function
`,
  );
  const v = brsValues({ r: "moved()" }, files);
  assert.deepEqual(v.r, { ended: ["x1"], control: "stop", playing: false, at: 30000 });
});

test("an artist's Play, Shuffle and menu Play read a window of its songs and queue it as the paged lists do", () => {
  const artist = read("../components/views/ArtistView.brs");
  assert.match(artist, /netLoad\("list", musicArtistLoad\(m\.artist\.id\), "onAllSongs"\)/);
  assert.match(body(artist, "onAllSongs"), /playSongs\(songs, start, m\.artist\.name, m\.shuffle, invalid, musicArtistMore\(r\)\)/);
  const menu = read("../components/common/menu.brs");
  assert.match(menu, /netLoad\("list", musicArtistLoad\(itemId\), "onItemMenuSongs"\)/);
  assert.match(body(menu, "onItemMenuSongs"), /w = musicWindow\(r\.data, 0, musicArtistMore\(r\)\)\s+m\.global\.music\.command = \{ op: "play", songs: w\.songs, index: 0, .*more: w\.more \}/);
});

test("a list load stops at the max its args name, else at 2000", () => {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  writeFileSync(
    join(root, "build/tests/list-max-stub.brs"),
    `function listMax(args as object) as dynamic
    loadList(args)
    return GetGlobalAA().asked
end function

function sendAll(op as string, params as object, query as object, max = 0 as integer, offset = 0 as dynamic) as object
    GetGlobalAA().asked = max
    return { ok: true, data: [], nextOffset: invalid, total: 0 }
end function
`,
  );
  writeFileSync(join(root, "build/tests/list-max-task.brs"), read("../components/tasks/ApiTask.brs").replace(/^sub work\(\)[\s\S]*?^end sub$/m, ""));
  const v = brsValues({ some: 'listMax({ op: "listMusicSongs", params: {}, query: {}, max: 400 })', every: 'listMax({ op: "listMusicSongs", params: {}, query: {} })' }, ["build/tests/list-max-task.brs", "build/tests/list-max-stub.brs"]);
  assert.equal(v.some, 400);
  assert.equal(v.every, 2000);
});
