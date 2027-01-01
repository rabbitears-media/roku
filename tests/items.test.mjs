// A list reuses its item components as it scrolls, setting each one's
// itemContent again, so an item makes its nodes once and its bind only sets
// them; new art alone takes a new poster, through uiItemArt.
import { test } from "node:test";
import assert from "node:assert/strict";
import { brsValues } from "./brs-eval.mjs";
import { body, read } from "./helpers.mjs";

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

test("a focused entry's fill is the other rows' on the plain ground and lets an occasion's wash through", () => {
  const entry = read("../components/widgets/EntryItem.brs");
  const fill = (source) => /m\.bg = uiShape\([^\n]*uiColor\("(\w+)"\)\)/.exec(source)[1];
  const c = brsValues({ ground: 'uiColor("ground")', raised: `uiColor("${fill(read("../components/widgets/SongItem.brs"))}")`, entry: `uiColor("${fill(entry)}")` }, ["components/common/ui.brs"]);
  const rgba = (hex) => [2, 4, 6, 8].map((i) => parseInt(hex.slice(i, i + 2), 16));
  const over = (top, under) => [0, 1, 2].map((i) => under[i] + ((top[i] - under[i]) * top[3]) / 255);
  const [ground, raised, lift] = [c.ground, c.raised, c.entry].map(rgba);
  over(lift, ground).forEach((v, i) => assert.ok(Math.abs(v - raised[i]) <= 1, `channel ${i}: ${v} for ${raised[i]}`));
  const wash = [90, 30, 34];
  const seen = over(lift, wash);
  assert.ok(seen[0] - seen[1] > 50, `a red wash stays red under the row: ${seen}`);
  // The wash lies behind OccasionView's list alone.
  assert.match(read("../components/views/OccasionView.brs"), /itemComponentName = "EntryItem"/);
});
