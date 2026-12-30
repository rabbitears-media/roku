// The rows, the menu and the save are tested in brs (profile_test,
// quality_test, library_test, player_test); these check the views wire them.
import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";

const read = (p) => readFileSync(new URL(`../${p}`, import.meta.url), "utf8");
const body = (source, name) => new RegExp(`^(?:sub|function) ${name}\\(.*?^end (?:sub|function)`, "ms").exec(source)?.[0] ?? "";
const prefs = read("components/views/PreferencesView.brs");
const details = read("components/views/DetailsView.brs");

test("Preferences asks for the library's languages once and redraws a language row's list with them", () => {
  assert.match(body(prefs, "init"), /netDrawCall\("listTrackLanguages", \{\}, \{\}, "onLanguages"\)/);
  const heard = body(prefs, "onLanguages");
  assert.match(heard, /if not r\.ok then return\n\s+m\.languages = r\.data\n\s+m\.p\.languages = r\.data/);
  assert.match(heard, /drawRight\(\)/);
});

test("Preferences hands the profile's languages and the library's to its rows", () => {
  const draw = body(prefs, "draw");
  for (const field of ["audioLanguage: profileLanguage(m.profile.audioLanguage)", "subtitleLanguage: profileLanguage(m.profile.subtitleLanguage)", "languages: m.languages"])
    assert.ok(draw.includes(field), field);
});

test("a saved language is kept on the profile as a skip amount is, and says why a save failed", () => {
  const saved = body(prefs, "onSkipSaved");
  assert.match(saved, /profileSaved\(who\.profiles, m\.profile\.id, s\.body\)/);
  assert.match(saved, /m\.errors\[s\.label\] = r\.message/);
  assert.match(body(prefs, "choose"), /m\.skipSave = save[\s\S]*?"onSkipSaved"/);
});

test("the Audio row and menu name the track that plays, by the profile's language", () => {
  assert.match(body(details, "audioPlaying"), /playerAudioPlaying\(m\.audio, m\.audioTrackId, profileLanguage\(profileActive\(m\.global\.me, m\.global\.profileId\)\.audioLanguage\)\)/);
  assert.match(body(details, "mediaRows"), /playing = audioPlaying\(\)[\s\S]*?qualityMediaRows\(m\.file, playing, /);
  assert.match(body(details, "openAudio"), /libraryAudioOptions\(m\.audio, audioPlaying\(\)\)/);
  for (const lib of ["library", "player", "profile", "quality"]) assert.match(read("components/views/DetailsView.xml"), new RegExp(`lib/${lib}\\.brs`), lib);
});
