// What only the SceneGraph runtime runs: Who's watching names the household by
// its own name, through householdLabel(), tested in household_test.brs.
import { test } from "node:test";
import assert from "node:assert/strict";
import { body, read } from "./helpers.mjs";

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

test("a lock heard before the launch's first view leaves Who's watching to the launch, whose unlock clears it", () => {
  const scene = read("../components/MainScene.brs");
  const body = (name) => new RegExp(`^sub ${name}\\(.*?^end sub`, "ms").exec(scene)[0];
  assert.match(body("onLocked"), /if m\.stack\.Count\(\) = 0 then return/);
  assert.match(body("onRemembered"), /then home\(\)/);
  assert.match(body("home"), /m\.global\.locked = false\n\s+root\("TabsView"/, "the tabs follow and keep as unlocked");
});

test("no key but Sign in as someone else acts while an unlock is in flight", () => {
  const view = read("../components/views/WhoView.brs");
  const sub = (name) => new RegExp(`^sub ${name}\\(.*?^end sub`, "ms").exec(view)[0];
  assert.match(sub("onSelect"), /^sub onSelect\(id as string\)\n\s+if m\.unlocking and id <> "switch" then return\n/);
  assert.match(sub("unlock"), /m\.unlocking = true\n[\s\S]*netCall\("unlockProfile"/);
  assert.match(sub("onUnlocked"), /if r\.ok\n\s+netCall\("getMe"[\s\S]*?end if\n\s+m\.unlocking = false\n/);
  assert.match(sub("onMe"), /^sub onMe\(event as object\)\n\s+m\.unlocking = false\n/);
});

test("the PIN pad's line is a PIN's error alone", () => {
  const pad = body(read("../components/views/WhoView.brs"), "pad");
  assert.match(pad, /\n    if m\.pinError <> invalid\n\s+l = uiLabel\(dialog, m\.pinError, 24, false, "accent", 56, 724, 448\)\n\s+l\.horizAlign = "center"\n\s+end if\n/);
  assert.equal(pad.match(/, 724, /g).length, 1);
});
