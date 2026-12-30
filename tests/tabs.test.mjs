// The top bar of TabsView: what a move along it builds, and where focus
// goes as the tabs are rebuilt under it.
import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";

const tabs = readFileSync(new URL("../components/views/TabsView.brs", import.meta.url), "utf8");
const body = (name) => new RegExp(`^(?:sub|function) ${name}\\(.*?^end (?:sub|function)`, "ms").exec(tabs)?.[0] ?? "";

test("rebuilt tabs take focus back only when the tabs had it", () => {
  const libraries = body("onLibraries");
  assert.match(libraries, /had = m\.top\.isInFocusChain\(\)[\s\S]*?show\(m\.tab\)\n\s+if not had then return\n\s+if m\.onBar then focusBar\(\) else focusPage\(\)/);
  const owed = body("onOwed");
  assert.match(owed, /had = m\.top\.isInFocusChain\(\)\n\s+for each name in m\.views\n\s+drop\(/);
  assert.match(owed, /else if had\n\s+if m\.onBar then focusBar\(\) else focusPage\(\)/);
});
