// What a Home row's action saves and how the profile keeps it are
// profile_test's; these check Preferences and the tabs wire them.
import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";

const read = (p) => readFileSync(new URL(p, import.meta.url), "utf8");
const body = (source, name) => new RegExp(`^(?:sub|function) ${name}\\(.*?^end (?:sub|function)`, "ms").exec(source)?.[0] ?? "";
const tabs = read("../components/views/TabsView.brs");
const prefs = read("../components/views/PreferencesView.brs");

test("a Home row's action saves the whole list with setProfilePreferences", () => {
  assert.match(body(prefs, "choose"), /m\.homeSave = save[\s\S]*?netCall\("setProfilePreferences", \{ profileId: m\.profile\.id \}, \{\}, m\.homeSave\.body, "onHomeSaved"\)/);
});

test("a saved Home row list replaces the profile's and Home asks for itself again", () => {
  // A queued save answers before the server has it, with no body: the list saved is the whole list.
  assert.match(body(prefs, "onHomeSaved"), /s = m\.homeSave[\s\S]*?profileSaved\(who\.profiles, m\.profile\.id, s\.body\)/);
  const closed = body(tabs, "preferencesClosed");
  assert.match(closed, /profileHomeShown\(m\.profile\) <> m\.homeShown/);
  assert.match(closed, /drop\(v\)\s+m\.views\.Delete\("home"\)\s+if m\.tabs\[m\.tab\] = "home" then show\(m\.tab\)/);
});

test("Settings is a view the profile menu pushes, and Back from it reopens the menu on it", () => {
  assert.match(body(tabs, "onProfileChosen"), /label = "Settings"[\s\S]*?m\.homeShown = profileHomeShown\(m\.profile\)[\s\S]*?m\.top\.navigate = \{ to: "details", view: "PreferencesView" \}/);
  assert.match(body(tabs, "onFocus"), /m\.homeShown <> invalid[\s\S]*?preferencesClosed\(\)/);
  assert.match(body(tabs, "preferencesClosed"), /m\.homeShown = invalid\s+openProfile\(1\)/);
  assert.doesNotMatch(tabs, /openPreferences|openHomeRows|openHomeActions|setProfilePreferences/);
});

test("a saved hide reloads the tabs through hideVersion, as one saved elsewhere does", () => {
  assert.match(body(prefs, "onHideSaved"), /body\.AddReplace\("hideKidsContent", m\.hide\)\n\s+profileSaved\(who\.profiles, m\.profile\.id, body\)[\s\S]*?m\.global\.hideVersion = m\.global\.hideVersion \+ 1/);
});
