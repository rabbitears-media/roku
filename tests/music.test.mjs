// The music player's wiring that only a SceneGraph runtime could show; its
// rules are tested in tests/music_test.brs.
import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";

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
