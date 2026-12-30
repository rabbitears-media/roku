// What only the SceneGraph runtime runs: Who's watching names the household by
// its own name, through householdLabel(), tested in household_test.brs.
import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";

const read = (p) => readFileSync(new URL(p, import.meta.url), "utf8");

test("Who's watching names the household through householdLabel", () => {
  const view = read("../components/views/WhoView.brs");
  assert.match(view, /me = m\.global\.me\n[\s\S]*?"This TV is in " \+ householdLabel\(me\.household, owner\) \+ "\."/);
  assert.match(read("../components/views/WhoView.xml"), /lib\/household\.brs/);
});

test("a PIN digit or Delete changes only the dots", () => {
  const view = read("../components/views/WhoView.brs");
  const select = /^sub onSelect\(.*?^end sub/ms.exec(view)[0];
  assert.match(select, /if id = "delete"[\s\S]*?end if\n\s+markDots\(\)\n\s+else/);
  assert.doesNotMatch(select, /draw\(\)/, "no digit rebuilds the screen");
  assert.match(/^sub markDots\(.*?^end sub/ms.exec(view)[0], /m\.dots\[i\]\.blendColor = /);
});
