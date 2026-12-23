import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { readList } from "../scripts/lucide-list.mjs";

const root = new URL("..", import.meta.url).pathname;
const source = readFileSync(join(root, "components/common/ui.brs"), "utf8");
const names = Object.fromEntries([...(source.match(/names = \{([^}]*)\}/)?.[1] ?? "").matchAll(/(\w+):\s*"([\w.-]+)"/g)].map((m) => [m[1], m[2]]));

test("uiGlyph names only Lucide icons the list draws 64 pixels square", () => {
  const drawn = new Map(readList(join(root, "scripts/lucide-icons.json")).icons.map((i) => [`${i.stem}.png`, i.size]));
  const files = new Set(Object.values(names));
  assert.ok(files.size >= 10, "the kinds uiGlyph maps");
  for (const file of files) assert.equal(drawn.get(file), 64, file);
});

test("uiGlyph gives each kind its Lucide icon, a station a radio and a song a note", () => {
  assert.deepEqual(
    [names.movie, names.show, names.album, names.artist, names.channel, names.video, names.playlist, names.collection, names.person, names.station, names.song, names.music],
    ["film", "tv", "disc", "mic-vocal", "tv-minimal-play", "square-play", "list-music", "layers", "user", "radio", "eighth-note", "eighth-note"].map((n) => `lucide-${n}.png`),
  );
});
