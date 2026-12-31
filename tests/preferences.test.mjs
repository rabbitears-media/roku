// Settings' two columns: what a move in the left one redraws on the right.
import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";

const read = (p) => readFileSync(new URL(p, import.meta.url), "utf8");
const body = (source, name) => new RegExp(`^(?:sub|function) ${name}\\(.*?^end (?:sub|function)`, "ms").exec(source)?.[0] ?? "";
const prefs = read("../components/views/PreferencesView.brs");
const menu = read("../components/widgets/OptionMenu.brs");

test("Up and Down in the left column redraw the right once they rest", () => {
  assert.match(prefs, /m\.rightTimer = uiTimer\(0\.15, false, "drawRight"\)/);
  const focused = body(prefs, "onLeftFocused");
  assert.match(focused, /m\.rightTimer\.control = "start"/);
  assert.doesNotMatch(focused, /drawRight\(\)/);
  assert.match(body(prefs, "drawRight"), /m\.rightTimer\.control = "stop"[\s\S]*m\.right\.peek = not open\n\s+m\.right\.options = options/);
});

test("the right column, until it has focus, builds only the rows it shows", () => {
  const grow = body(menu, "grow");
  assert.match(grow, /ahead = m\.top\.maxHeight\n\s+if m\.top\.peek then ahead = 0\n/);
  assert.match(read("../components/widgets/OptionMenu.xml"), /<field id="peek" type="boolean" \/>/);
});

test("a long menu builds its rows down to a screen past the focused one, and more as focus moves down", () => {
  const grow = body(menu, "grow");
  assert.match(grow, /while m\.built < m\.options\.Count\(\)\n\s+if m\.top\.maxHeight > 0 and m\.built > m\.reveals and m\.current <> invalid\n\s+if y > m\.top\.maxHeight and y > m\.controls\[m\.current\]\.translation\[1\] \+ 88 \+ ahead then exit while/);
  assert.match(body(menu, "draw"), /m\.built = 0\n\s+m\.y = y\n\s+grow\(\)/);
  assert.match(body(menu, "onKeyEvent"), /moved = uiArrow\(key\)\n\s+grow\(\)\n\s+reveal\(\)/);
});

test("the library's languages redraw only a language row's list", () => {
  const languages = body(prefs, "onLanguages");
  assert.doesNotMatch(languages, /\bdraw\(\)/);
  assert.match(languages, /if key <> "audioLanguage" and key <> "subtitleLanguage" then return[\s\S]*drawRight\(\)/);
});
