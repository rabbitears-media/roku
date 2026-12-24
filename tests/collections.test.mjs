import { test } from "node:test";
import assert from "node:assert/strict";
import { readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";

const root = new URL("..", import.meta.url).pathname;
const read = (f) => readFileSync(join(root, f), "utf8");
const views = readdirSync(join(root, "components/views"))
  .filter((f) => f.endsWith(".brs"))
  .map((f) => read(`components/views/${f}`));

// The server lists a collection's movies in release order.
test("the collection view keeps the movies in the order they arrive", () => {
  assert.doesNotMatch(read("components/views/CollectionView.brs"), /\.sort(by)?\(/i);
});

// Which mark a step draws is formatWatchMark's, in format_test.
test("collection tiles and the movie's collection buttons draw the watched mark", () => {
  assert.ok(views.some((v) => /watchStep: libraryCollectionStep\(/.test(v)), "a collection tile");
  assert.match(read("components/views/DetailsView.brs"), /formatWatchMark\(libraryCollectionStep\(/);
});
