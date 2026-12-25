// What only the SceneGraph runtime runs: Who's watching names the household by
// its own name, through householdLabel(), tested in household_test.brs.
import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";

const read = (p) => readFileSync(new URL(p, import.meta.url), "utf8");

test("Who's watching names the household through householdLabel", () => {
  const view = read("../components/views/WhoView.brs");
  assert.match(view, /"This TV is in " \+ householdLabel\(m\.global\.me\.household, owner\) \+ "\."/);
  assert.match(read("../components/views/WhoView.xml"), /lib\/household\.brs/);
});
