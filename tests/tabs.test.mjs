// The top bar of TabsView: what a move along it builds, and where focus
// goes as the tabs are rebuilt under it.
import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";

const tabs = readFileSync(new URL("../components/views/TabsView.brs", import.meta.url), "utf8");
const body = (name) => new RegExp(`^(?:sub|function) ${name}\\(.*?^end (?:sub|function)`, "ms").exec(tabs)?.[0] ?? "";

test("a move along the bar relights two labels and builds the tab only once it settles", () => {
  const keys = body("onKeyEvent");
  assert.match(keys, /light\(m\.barIndex\)\n\s+m\.settle\.control = "start"/);
  assert.doesNotMatch(keys, /show\(m\.barIndex\)|drawBar\(/);
  assert.doesNotMatch(body("show"), /drawBar\(/, "showing a tab leaves the bar as built");
  assert.doesNotMatch(body("light"), /uiClear|Create|uiLabel|uiRect/, "relighting creates no node");
  assert.match(tabs, /m\.settle = uiTimer\(0\.3, false, "onSettled"\)/);
  assert.match(body("onSettled"), /show\(m\.lit\)/);
  assert.match(body("focusPage"), /if m\.lit <> m\.tab then show\(m\.lit\)/, "OK or Down shows the tab at once");
  for (const f of ["onMe", "onMusic", "onServerName", "onLibraries"]) assert.match(body(f), /drawBar\(\)/, f);
});

test("rebuilt tabs take focus back only when the tabs had it", () => {
  const libraries = body("onLibraries");
  assert.match(libraries, /had = m\.top\.isInFocusChain\(\)[\s\S]*?show\(m\.tab\)\n\s+if not had then return\n\s+if m\.onBar then focusBar\(\) else focusPage\(\)/);
  const owed = body("onOwed");
  assert.match(owed, /had = m\.top\.isInFocusChain\(\)\n\s+for each name in m\.views\n\s+drop\(/);
  assert.match(owed, /else if had\n\s+if m\.onBar then focusBar\(\) else focusPage\(\)/);
});
