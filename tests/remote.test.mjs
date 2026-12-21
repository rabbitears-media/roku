// The remote's Play key: OK on a focused play control, Home's Continue
// watching and Next up tiles played, and the music's toggle everywhere else.
import { test } from "node:test";
import assert from "node:assert/strict";
import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { brsValues } from "./brs-eval.mjs";

const root = new URL("..", import.meta.url).pathname;
const read = (p) => readFileSync(join(root, p), "utf8");
const body = (source, name) => new RegExp(`^(?:sub|function) ${name}\\(.*?^end (?:sub|function)`, "ms").exec(source)?.[0] ?? "";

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
    const handler = body(read(`components/views/${name}.brs`), "onKeyEvent");
    const at = handler.indexOf("key = uiPlayKey(key)");
    assert.ok(at > 0, `${name} maps Play`);
    assert.ok(at < handler.indexOf('key = "OK"') || !handler.includes('key = "OK"'), `${name} maps Play before its first OK`);
    assert.ok(at < handler.indexOf("itemMenuKey(key)") || !handler.includes("itemMenuKey(key)"), `${name} maps Play before an open menu takes it`);
  }
});

test("the player maps Play only on its Up next card, so Play and Pause toggle once", () => {
  const handler = body(read("components/views/PlayerView.brs"), "onKeyEvent");
  assert.match(handler, /if m\.upNext <> invalid\n\s+key = uiPlayKey\(key\)\n\s+if key = "OK" and m\.current = "upPlay" then leave\("next"\)/);
  assert.equal(handler.match(/uiPlayKey/g).length, 1);
  assert.equal(handler.match(/toggle\(playerPaused/g).length, 2, "Play's toggle and OK on the seek bar's");
  assert.match(handler, /else if key = "play"\n\s+toggle\(playerPaused\(m\.video\.state, m\.hold\)\)/);
});

test("Play no view takes still toggles the music", () => {
  assert.match(body(read("components/MainScene.brs"), "onKeyEvent"), /op = \{ play: "toggle"/);
});

test("Play on Home plays a Continue watching or Next up tile and leaves the rest to the music", () => {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  // Home's state with one row of tiles, focused on its first; netCall and
  // netLoad record instead of sending.
  writeFileSync(
    join(root, "build/tests/remote-home-stub.brs"),
    `function homePlay(tiles as string, current as string, key as string) as object
    m.global = { me: { profiles: [{ id: "p1", kid: false }] }, profileId: "p1", music: {} }
    m.top = {}
    m.menuNode = invalid
    m.current = current
    e = { item: { id: "e1", kind: "episode", title: "Pilot", parentId: "s1", showId: "sh1" }, state: { editionId: "ed1", positionMs: 60000, watched: false }, show: invalid, video: false }
    ' A title or station row's entries are the items themselves.
    entry = e
    if tiles = "title" or tiles = "station" then entry = e.item
    m.model = { hero: e, rows: [{ title: "Row", tiles: tiles, entries: [entry] }], states: {}, progress: {} }
    m.heroItem = e.item
    m.heroEditionId = "ed1"
    m.rows = { rowItemFocused: [0, 0] }
    m.layout = [["resume", "details"], ["rows"]]
    m.controls = {}
    m.rings = {}
    taken = onKeyEvent(key, true)
    return { taken: taken, navigate: m.top.navigate }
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
      next: 'homePlay("next", "rows", "play")',
      progress: 'homePlay("progress", "rows", "play")',
      progressOk: 'homePlay("progress", "rows", "OK")',
      title: 'homePlay("title", "rows", "play")',
      station: 'homePlay("station", "rows", "play")',
      resume: 'homePlay("next", "resume", "play")',
      details: 'homePlay("next", "details", "play")',
    },
    ["components/common/ui.brs", "components/common/view.brs", "components/common/menu.brs", "components/views/HomeView.brs", "build/tests/remote-home-stub.brs"],
  );
  const episode = { id: "e1", kind: "episode", title: "Pilot", parentId: "s1", showId: "sh1" };
  assert.deepEqual(v.next, { taken: true, navigate: { to: "player", item: episode, editionId: "ed1" } });
  assert.equal(v.progress.taken, true);
  assert.deepEqual(v.progress.navigate, { to: "player", item: episode });
  assert.deepEqual(v.progressOk, { taken: false, navigate: null }, "OK on a tile is the RowList's, which opens it");
  assert.deepEqual(v.title, { taken: false, navigate: null });
  assert.deepEqual(v.station, { taken: false, navigate: null });
  assert.deepEqual(v.resume, { taken: true, navigate: { to: "player", item: episode, editionId: "ed1" } });
  assert.deepEqual(v.details, { taken: false, navigate: null }, "Play on Details is the music's");
});
