import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";

const read = (p) => readFileSync(new URL(p, import.meta.url), "utf8");
const body = (source, name) => new RegExp(`^(?:sub|function) ${name}\\(.*?^end (?:sub|function)`, "ms").exec(source)?.[0] ?? "";

// changelog_test.brs checks what changelogRead() reads from the package root.
test("the package carries the root changelog, which What's new reads", () => {
  assert.match(read("../Makefile"), /^\tzip -qr build\/rabbit-ears\.zip [^\n]*\bchangelog-roku\.json\b/m);
  assert.match(read("../components/views/WhatsNewView.brs"), /changelogRead\(\)/);
});

// profile_test.brs checks which sections profileSectionView() opens a view for.
test("a Preferences section opens the view profileSectionView names", () => {
  const enter = body(read("../components/views/PreferencesView.brs"), "enter");
  assert.match(enter, /profileSectionView\(/);
  assert.match(enter, /m\.top\.navigate = \{ to: "details", view: \w+ \}/);
});

test("What's new shows the installed version, and Back leaves it through the router", () => {
  assert.match(body(read("../components/views/PreferencesView.brs"), "draw"), /version: CreateObject\("roAppInfo"\)\.GetVersion\(\)/);
  assert.doesNotMatch(body(read("../components/views/WhatsNewView.brs"), "onKeyEvent"), /"back"/);
});

test("What's new builds its days as scrolling nears them, not all on open", () => {
  const view = read("../components/views/WhatsNewView.brs");
  assert.match(body(view, "grow"), /while m\.built < m\.entries\.Count\(\) and m\.y < m\.scroll \+ 2 \* m\.height/);
  assert.match(body(view, "init"), /m\.scroll = 0\n\s+grow\(\)/);
  assert.doesNotMatch(body(view, "init"), /for each change/);
  assert.match(body(view, "onKeyEvent"), /m\.scroll = m\.scroll \+ delta\n\s+grow\(\)\n\s+if m\.scroll > m\.bottom - m\.height/);
});
