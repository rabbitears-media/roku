// A list reuses its item components as it scrolls, setting each one's
// itemContent again, so an item makes its nodes once and its bind only sets
// them; new art alone takes a new poster, through uiItemArt.
import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";

const read = (p) => readFileSync(new URL(p, import.meta.url), "utf8");
const body = (source, name) => new RegExp(`^(?:sub|function) ${name}\\(.*?^end (?:sub|function)`, "ms").exec(source)?.[0] ?? "";
const items = ["TileItem", "EntryItem", "EpisodeItem", "SongItem", "PersonItem"];
const makers = /CreateChild\(|uiClear\(|\bui(Label|Image|Rect|Shape|Ring|Round|Glyph|Progress|WatchMark|ArtPoster|Art)\(/;

test("a list item makes its nodes in init and its bind only sets them", () => {
  for (const name of items) {
    const source = read(`../components/widgets/${name}.brs`);
    const draw = body(source, "draw");
    assert.ok(draw, name);
    assert.doesNotMatch(draw, makers, name);
    assert.doesNotMatch(body(source, "onFocus"), makers, name);
    assert.match(body(source, "init"), /CreateChild\("Group"\)/, name);
    assert.match(read(`../components/widgets/${name}.xml`), /<field id="itemContent" type="node" onChange="draw" \/>/, name);
  }
});

test("an item's art gives way to a new poster only for another url or size", () => {
  const art = body(read("../components/common/ui.brs"), "uiItemArt");
  assert.match(art, /key = url \+ " " \+ w\.ToStr\(\) \+ "x" \+ h\.ToStr\(\)\s+if key = shown then return key/);
  assert.match(art, /art\.removeChildIndex\(art\.getChildCount\(\) - 1\)\s+uiArtPoster\(art, w, h, url\)/);
  for (const name of ["TileItem", "EntryItem", "EpisodeItem", "PersonItem"]) assert.match(body(read(`../components/widgets/${name}.brs`), "draw"), /uiItemArt\(/, name);
});
