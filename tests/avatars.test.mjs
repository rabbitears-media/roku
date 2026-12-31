import { test } from "node:test";
import assert from "node:assert/strict";
import { readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";

const root = new URL("..", import.meta.url).pathname;
const read = (f) => readFileSync(join(root, f), "utf8");
const brs = (dir) =>
  readdirSync(join(root, dir), { recursive: true })
    .filter((f) => f.endsWith(".brs"))
    .map((f) => join(dir, f));

const body = (text, name) => new RegExp(`^(?:sub|function) ${name}\\(.*?^end (?:sub|function)`, "ms").exec(text)?.[0] ?? "";

// format_test.brs checks what formatAvatar gives: the color, initial and Gravatar.
test("uiAvatar draws a profile's picture whole: its color, its initial and its Gravatar", () => {
  const avatar = body(read("components/common/ui.brs"), "uiAvatar");
  for (const part of [/formatAvatar\(/, /"disc\.png"/, /\.initial\b/, /MaskGroup/, /uiArtPoster\([^\n]*uiServerArt\(/]) assert.match(avatar, part);
});

// A profile's color, initial or Gravatar read anywhere else is a view
// drawing its own copy of the picture.
test("no view draws a profile's picture but through uiAvatar", () => {
  const own = new Set(["components/common/ui.brs", "components/lib/format.brs", "components/lib/api.brs"]);
  for (const f of [...brs("components"), ...brs("source")].filter((f) => !own.has(f))) {
    const text = read(f);
    assert.doesNotMatch(text, /formatProfileColor\(|avatarUrl|formatAvatar\(/, f);
    assert.doesNotMatch(text, /Left\([\w.]*name, 1\)/i, f);
  }
});

test("Who's watching, the PIN pad, the browse bar, Preferences, a menu row and the lobby draw it", () => {
  const draws = [
    ["components/views/WhoView.brs", "draw"],
    ["components/views/WhoView.brs", "pad"],
    ["components/views/TabsView.brs", "drawBar"],
    ["components/views/PreferencesView.brs", "header"],
    ["components/widgets/OptionMenu.brs", "grow"],
  ];
  for (const [file, fn] of draws) assert.match(body(read(file), fn), /uiAvatar\(/, `${file} ${fn}`);
  assert.match(body(read("components/widgets/OptionMenu.brs"), "grow"), /uiAvatar\([^\n]*\.avatar\b/, "an option's own picture");
  assert.match(body(read("components/common/ui.brs"), "uiChip"), /uiAvatar\([^\n]*\bperson\b/, "a chip's person");
  const banner = body(read("components/MainScene.brs"), "bannerDraw");
  assert.match(banner, /togetherPeople\(/);
  assert.match(banner, /uiAvatar\([^\n]*togetherFace\(/, "each Watch Together member on the Join banner");
  assert.match(body(read("components/common/together.brs"), "togetherLobby"), /uiChip\([^\n]*togetherFace\(/, "each member in the lobby");
});
