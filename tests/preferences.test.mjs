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
  const draw = body(menu, "draw");
  assert.match(draw, /if m\.top\.peek and m\.top\.maxHeight > 0 and i >= reveals and m\.current <> invalid\n\s+if y > m\.top\.maxHeight and y > m\.controls\[m\.current\]\.translation\[1\] \+ 88 then exit for/);
  assert.match(read("../components/widgets/OptionMenu.xml"), /<field id="peek" type="boolean" \/>/);
});

test("the library's languages redraw only a language row's list", () => {
  const languages = body(prefs, "onLanguages");
  assert.doesNotMatch(languages, /\bdraw\(\)/);
  assert.match(languages, /if key <> "audioLanguage" and key <> "subtitleLanguage" then return[\s\S]*drawRight\(\)/);
});
