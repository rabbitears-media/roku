// profile_test checks which rows Account has and what a color saves; these
// check the view saves them through setProfilePreferences and reads Me again.
import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";

const read = (p) => readFileSync(new URL(p, import.meta.url), "utf8");
const body = (source, name) => new RegExp(`^(?:sub|function) ${name}\\(.*?^end (?:sub|function)`, "ms").exec(source)?.[0] ?? "";
const prefs = read("../components/views/PreferencesView.brs");

test("Use Gravatar saves with setProfilePreferences, which the profile keeps, and Me is read again for its picture", () => {
  assert.match(body(prefs, "onLeftChosen"), /row\.key = "useGravatar"[\s\S]*?AddReplace\("useGravatar", m\.gravatar\)[\s\S]*?netCall\("setProfilePreferences", \{ profileId: m\.profile\.id \}, \{\}, body, "onGravatarSaved"\)/);
  const saved = body(prefs, "onGravatarSaved");
  assert.match(saved, /profileSaved\(who\.profiles, m\.profile\.id, body\)/);
  assert.match(saved, /netCall\("getMe", \{\}, \{\}, invalid, "onGravatarMe"\)/);
  assert.match(body(prefs, "onGravatarMe"), /m\.global\.me = r\.data/);
});

test("Settings hands Account the server's Gravatar setting and the profile", () => {
  assert.match(body(prefs, "draw"), /me = m\.global\.me\n[\s\S]*?profile: m\.profile, gravatar: me\.gravatar/);
});

test("a color is a choice saved as any other, for an adult or a kid alike", () => {
  assert.match(body(prefs, "choose"), /profileChoiceSave\(row, i, m\.p\)/);
  assert.doesNotMatch(prefs, /kid[^\n]*setProfilePreferences|setProfilePreferences[^\n]*kid/);
});

test("the color grid moves within itself and hands left from its first column to Settings, which moves a level out", () => {
  const menu = read("../components/widgets/OptionMenu.brs");
  assert.match(body(menu, "swatches"), /m\.layout = focusRows\(ids, 4\)/);
  const keys = body(menu, "onKeyEvent");
  assert.match(keys, /moved = uiArrow\(key\)/);
  assert.match(keys, /if not moved and m\.top\.sideways and \(key = "left" or key = "right"\) then return false/);
  assert.match(body(prefs, "onKeyEvent"), /if key = "left" and m\.level > 0 then leave\(\)/);
});
