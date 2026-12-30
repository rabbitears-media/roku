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
