// SceneGraph calls an observer by name in the observing component's scope,
// and finds nothing silently when that scope lacks it; bsc does not check
// names given as strings.
import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { join, dirname, relative } from "node:path";
import { files } from "./helpers.mjs";

const root = new URL("..", import.meta.url).pathname;

test("every observer a component's scripts name is a function in its scope", () => {
  for (const xml of files(join(root, "components"), ".xml")) {
    const scripts = [...readFileSync(xml, "utf8").matchAll(/<script[^>]*uri="([^"]+)"/g)].map((m) =>
      m[1].startsWith("pkg:/") ? join(root, m[1].slice(5)) : join(dirname(xml), m[1]),
    );
    const sources = scripts.map((s) => readFileSync(s, "utf8"));
    const defined = new Set(sources.flatMap((s) => [...s.matchAll(/^\s*(?:sub|function) (\w+)\(/gim)].map((m) => m[1].toLowerCase())));
    for (const [i, source] of sources.entries()) {
      for (const m of source.matchAll(/observeField(?:Scoped)?\("\w+", "(\w+)"\)/g)) {
        assert.ok(defined.has(m[1].toLowerCase()), `${relative(root, xml)}: ${relative(root, scripts[i])} observes with ${m[1]}`);
      }
    }
  }
});

// An observer left on m.global keeps a view alive after the router drops it,
// until that field next changes; the router calls a view's close as it drops it.
test("a view that observes m.global unobserves each field in its close", () => {
  for (const xml of files(join(root, "components/views"), ".xml")) {
    const text = readFileSync(xml, "utf8");
    const source = [...text.matchAll(/<script[^>]*uri="([^"]+)"/g)]
      .map((m) => readFileSync(m[1].startsWith("pkg:/") ? join(root, m[1].slice(5)) : join(dirname(xml), m[1]), "utf8"))
      .join("\n");
    const observed = new Set([...source.matchAll(/(m\.global(?:\.music)?)\.observeFieldScoped\("(\w+)"/g)].map((m) => `${m[1]}.unobserveFieldScoped("${m[2]}")`));
    if (observed.size === 0) continue;
    const name = relative(root, xml);
    assert.match(text, /<function name="close" \/>/, name);
    const close = source.match(/^function close\(\) as dynamic\n([\s\S]*?)^end function/m);
    assert.ok(close, `${name} defines close`);
    for (const call of observed) assert.ok(close[1].includes(call), `${name}: close lacks ${call}`);
  }
});

test("the tabs close each tab's view as they drop it", () => {
  const tabs = readFileSync(join(root, "components/views/TabsView.brs"), "utf8");
  const close = tabs.match(/^function close\(\) as dynamic\n([\s\S]*?)^end function/m);
  assert.ok(close && /drop\(/.test(close[1]), "the router's close reaches the tabs' views");
  assert.equal([...tabs.matchAll(/m\.page\.removeChild\(/g)].length, 1, "only drop removes a tab's view");
  assert.match(tabs, /^sub drop\(v as object\)\n\s+v\.callFunc\("close"\)\n\s+m\.page\.removeChild\(v\)/m);
});
