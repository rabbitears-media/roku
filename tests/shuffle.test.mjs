// Shuffle's wiring; its queue, Up next and Next are tested in
// tests/library_test.brs and tests/player_test.brs.
import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { body } from "./helpers.mjs";

const root = new URL("..", import.meta.url).pathname;
const read = (f) => readFileSync(join(root, f), "utf8");
const player = read("components/views/PlayerView.brs");

// One countdown, so the system auto-play setting is honored in one place.
test("a shuffled Up next goes through the same card and countdown as the server's", () => {
  const ask = body(player, "askUpNext");
  assert.ok(ask.includes("playerUpNextCall(m.top.params, m.global.profileId, m.shuffle)"));
  assert.ok(ask.includes("offerUpNext(libraryQueueNext(m.queue))"));
  assert.ok(body(player, "onUpNext").includes("offerUpNext("));
  assert.ok(body(player, "offerUpNext").includes("m.countdown = uiTimer("));
});

test("Next follows the queue the player was given", () => {
  assert.ok(body(player, "onStarted").includes("playerNextId(m.info.nextId, m.top.params, m.tg <> invalid, m.shuffle, m.queue)"));
  assert.ok(body(player, "leave").includes("shuffle: m.shuffle, queue: m.queue"));
});

test("show, season and collection shuffle their whole scope into the player", () => {
  assert.ok(read("components/common/details.brs").includes("libraryQueueNext(libraryShuffle(items, series, libraryDraw))"));
  assert.match(read("components/views/DetailsView.brs"), /id = "shuffle"[\s\S]*shuffle\(m\.episodes, item\)/);
  assert.match(read("components/views/SeasonView.brs"), /m\.current = "shuffle"[\s\S]*shuffle\(m\.episodes, m\.d\.show\)/);
  const collection = read("components/views/CollectionView.brs");
  assert.ok(collection.includes("libraryQueueNext(libraryShuffle(m.movies, invalid, libraryDraw))"));
  assert.match(collection, /uiButton\(m\.top, "shuffle", "", "s"/, "an icon-only Shuffle beside Play");
});
