import { test } from "node:test";
import assert from "node:assert/strict";
import { mkdirSync, readdirSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { brsValues } from "./brs-eval.mjs";
import { body, readRoot } from "./helpers.mjs";

const root = new URL("..", import.meta.url).pathname;
const sources = (dir) =>
  readdirSync(join(root, dir))
    .filter((f) => f.endsWith(".brs"))
    .map((f) => [f, readRoot(`${dir}/${f}`)]);
const tasks = sources("components/tasks")
  .map(([, source]) => source)
  .join("\n");

// Every view that makes a playlist's tile captions it with playlistCaption(x).
test("every playlist tile tells TileItem whether it is shared", () => {
  const views = [...sources("components/views"), ...sources("components/common")].filter(([, source]) => source.includes("playlistCaption(x)"));
  assert.ok(views.length > 0, "the scripts that make playlist tiles");
  for (const [file, source] of views) assert.match(source, /shared: [^,}]*x\.shared/, file);
});

// Which badges, in which order, is tileBadges', in badges_test.
test("TileItem draws the badges tileBadges names", () => {
  assert.match(readRoot("components/widgets/TileItem.brs"), /tileBadges\(c\.shared, c\.smart\)/);
});

test("playlist and station tiles tell TileItem whether they are smart", () => {
  const tiles = [...sources("components/views"), ...sources("components/common")].filter(
    ([, source]) => source.includes("playlistCaption(x)") || /^function stationTile\(/m.test(source),
  );
  assert.ok(tiles.length > 1, "the playlist and station tiles");
  for (const [file, source] of tiles) assert.match(source, /smart: [^,}]*\.smart = true/, file);
});

// playlist_test has a smart list's caption say nothing of it.
test("a smart list's own screen marks it with the sparkles icon", () => {
  assert.match(readRoot("components/views/PlaylistView.brs"), /icon: "lucide-sparkles\.png"/);
});

// The router calls close on every view it drops; an observer of a global
// field would otherwise keep the view alive.
test("the sign-in views stop observing global fields when the router drops them", () => {
  for (const name of ["SignInView", "LinkView", "WhoView"]) {
    const source = readRoot(`components/views/${name}.brs`);
    assert.match(readRoot(`components/views/${name}.xml`), /<function name="close" \/>/, name);
    const close = body(source, "close");
    const fields = [...source.matchAll(/m\.global\.observeFieldScoped\("(\w+)"/g)].map((m) => m[1]);
    assert.ok(fields.length, name);
    for (const f of fields) assert.match(close, new RegExp(`m\\.global\\.unobserveFieldScoped\\("${f}"\\)`), `${name} ${f}`);
  }
});

// Which key sends which op is musicKeyOp's, in music_test.
test("Now Playing sends the op musicKeyOp names, and nothing seeks the music", () => {
  const view = readRoot("components/views/NowPlayingView.brs");
  assert.match(body(view, "onKeyEvent"), /musicKeyOp\(key, m\.current\)/);
  assert.doesNotMatch(view, /op: "seek"/);
  assert.doesNotMatch(readRoot("components/MusicPlayer.brs"), /c\.op = "seek"/);
});

// A profile's watch states run to thousands, 200 a page.
test("a details page reads no more than one page of the profile's watch states outside the title", () => {
  const details = body(tasks, "loadDetails");
  assert.ok(details);
  assert.doesNotMatch(details, /(?:statesById|decorStates)\(a\.profileId\)|parentId = invalid/);
  assert.match(body(tasks, "recentStates"), /send\("listWatchStates", \{ profileId: profileId \}, \{ limit: 200 \}\)/);
});

// Movies and TV both stay open under the tabs, and a library runs to
// thousands of titles.
test("a watch-state change has only the grid on screen read its states again, not its titles", () => {
  const grid = readRoot("components/views/GridView.brs");
  const handler = body(grid, "onOwed");
  assert.match(handler, /owed\.libraryVersion = true\s+load\(\)/);
  assert.match(handler, /owed\.stateVersion = true or owed\.watch = true\n(?:\s+'[^\n]*\n)*\s+watchedNow\(\)\s+if owed\.stateVersion = true then reloadStates\(\)\s+if owed\.watch = true then onWatchRead\(\)\s+end if/);
  // owed.brs holds a hidden or covered grid's reads; its own visible stays
  // true under a pushed view.
  assert.match(grid, /m\.global\.observeFieldScoped\("stateVersion", "onVersion"\)/);
  assert.doesNotMatch(grid, /m\.top\.visible/);
  const reload = body(grid, "reloadStates");
  assert.match(reload, /netDraw\("gridStates"/);
  assert.match(tasks, /r\.load = "gridStates"\s+result = loadGridStates\(a\)/);
  const load = body(tasks, "loadGridStates");
  assert.ok(load);
  assert.doesNotMatch(load, /listItems|genresOf|loadGenre/);
});

// tvOS's Sort menu: the sorts, then Reverse order, remembered with the sort.
// The menu's rows, the choice and the server's Oldest are library_test's.
test("every sort menu has Reverse order, stored next to the sort", () => {
  const bar = readRoot("components/common/bar.brs");
  assert.match(body(bar, "openSort"), /librarySortOptions\(barSorts\(\), barSorted\(\), barReversed\(\)\)/);
  assert.match(body(bar, "onBarChosen"), /librarySortChoice\(o, barSorted\(\), barReversed\(\)\)/);
  const views = sources("components/views").filter(([, source]) => /^sub barSort\(/m.test(source));
  assert.ok(views.length > 0);
  for (const [file, source] of views) {
    assert.match(source, /^function barReversed\(\) as boolean/m, file);
    assert.match(source, /^sub barSort\(sort as string, reversed as boolean\)/m, file);
    assert.match(source, /\+ "\.reversed"/, file);
    assert.match(body(source, "barSort"), /listingSortSave\(/, file);
  }
  assert.match(body(readRoot("components/common/listing.brs"), "listingSortSave"), /listingKeep\(\[\[key, sort\], \[key \+ "\.reversed", uiPick\(reversed, "1", ""\)\]\]\)/);
  // The render thread neither writes nor flushes a sort or a view; the queue's task does.
  assert.match(body(readRoot("components/common/listing.brs"), "listingKeep"), /m\.global\.queue\.command = \{ op: "keep", writes: writes \}/);
  assert.match(body(readRoot("components/views/MediaView.brs"), "choose"), /listingKeep\(\[\[registryViewKey\(m\.top\.params\.kind\), m\.view\]\]\)/);
  for (const file of ["components/common/listing.brs", "components/views/MediaView.brs", "components/views/GridView.brs"]) assert.doesNotMatch(readRoot(file), /\.Flush\(\)/, file);
  assert.match(body(readRoot("components/tasks/QueueTask.brs"), "handle"), /data\.op = "keep"\n\s+for each w in data\.writes\n\s+if w\[1\] = "" then m\.registry\.Delete\(w\[0\]\) else m\.registry\.Write\(w\[0\], w\[1\]\)\n\s+end for\n\s+m\.registry\.Flush\(\)/);
  assert.match(readRoot("components/views/GridView.brs"), /librarySort\([^\n]*m\.reversed\)/);
  assert.match(readRoot("components/views/MediaView.brs"), /libraryMediaSorts\(m\.view\)/);
  const load = body(tasks, "loadMedia");
  assert.match(load, /libraryMediaQuery\(a\.sort, a\.reversed = true, /);
  assert.match(load, /libraryReversed\(data\.items, a\.sort\)/);
});

// A task's response is invalid until it is first set, and an error raised in
// the catch stops the app.
test("a load that fails before it answers still answers as unreadable, and genres read libraries through libraryIdsOf", () => {
  assert.match(body(tasks, "work"), /if m\.top\.response = invalid or m\.top\.response\.Count\(\) = 0 then/);
  const genres = body(tasks, "genresOf");
  assert.match(genres, /for each libraryId in libraryIdsOf\(items\)/);
  assert.doesNotMatch(genres, /\.libraryId/);
});

// What shows, where and on which key is chip_test's; the scene alone owns the
// one chip, so no view draws or places its own.
test("the mini player is the scene's alone, placed by chipShown and chipRoom and keyed by chipKey", () => {
  for (const [file, source] of sources("components/views")) assert.doesNotMatch(source, /NowChip|nowChip\(|"chip"/, file);
  const scene = readRoot("components/MainScene.brs");
  assert.match(scene, /CreateChild\("NowChip"\)/);
  assert.match(body(scene, "place"), /chipShown\(top, now\)[\s\S]*chipRoom\(top, now\)/);
  assert.match(body(scene, "chipKeyed"), /chipKey\(key, m\.chip\.isInFocusChain\(\), m\.chip\.visible,/);
  assert.match(body(scene, "onKeyEvent"), /chipKeyed\(key\)/);
  assert.match(body(readRoot("components/views/TabsView.brs"), "drawBar"), /chipShown\("TabsView", m\.global\.music\.now\)[\s\S]*chipWidth\(\)/);
});

test("every list of video tiles builds them with videoTile", () => {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  writeFileSync(
    join(root, "build/tests/video-tile-stub.brs"),
    `function videoFields(video as object, lead as boolean) as object
    m.global = { server: "https://media.example" }
    c = videoTile(video, "2026-11-14", 400, 225, lead)
    out = { title: c.title, caption: c.shortDescriptionLine1, itemId: c.itemId, artWidth: c.artWidth, artHeight: c.artHeight, watchStep: c.watchStep, glyph: c.glyph }
    if c.progress <> invalid then out.progress = c.progress
    return out
end function
`,
  );
  const clip = '{ id: "v1", title: "Clip", durationMs: 600000, publishedOn: "2026-11-13", channelTitle: "Chan", positionMs: 150000, watched: false, watchStep: 25 }';
  const tile = brsValues(
    { lead: `videoFields(${clip}, true)`, plain: `videoFields(${clip}, false)` },
    ["components/common/ui.brs", "components/common/tiles.brs", "build/tests/video-tile-stub.brs"],
  );
  const own = { title: "Clip", itemId: "v1", artWidth: 400, artHeight: 225, watchStep: 25, glyph: "video", progress: 0.25 };
  assert.deepEqual(tile.lead, { ...own, caption: "10m \u00b7 yesterday \u00b7 Chan" });
  assert.deepEqual(tile.plain, { ...own, caption: "10m \u00b7 yesterday" });
  for (const view of ["HomeView", "MediaView", "SearchView"]) {
    assert.match(readRoot(`components/views/${view}.xml`), /common\/tiles\.brs/, view);
  }
  for (const [file, source] of [...sources("components/views"), ...sources("components/common")].filter(([f]) => !["tiles.brs", "ChannelView.brs"].includes(f))) {
    assert.doesNotMatch(source, /(shortDescriptionLine1|caption) = formatVideoSubline|tile\([^)]*formatVideoSubline/, `${file} builds no video tile of its own`);
  }
});

// What of a title tile follows the watch state is libraryTitleMarks', in library_test.
test("every list of title tiles builds them with titleTile", () => {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  writeFileSync(
    join(root, "build/tests/tile-stub.brs"),
    `function tileFields(item as object, states as object, progress as object, w as integer, h as integer) as object
    m.global = { server: "https://media.example" }
    c = titleTile(item, states, progress, w, h)
    out = { title: c.title, itemId: c.itemId, artWidth: c.artWidth, artHeight: c.artHeight, watchStep: c.watchStep, glyph: c.glyph }
    if c.progress <> invalid then out.progress = c.progress
    return out
end function
`,
  );
  const tile = brsValues(
    {
      movie: 'tileFields({ id: "m1", kind: "movie", parsedTitle: "A", metadata: { runtimeMinutes: 60 } }, { m1: { watched: false, positionMs: 1800000 } }, {}, 220, 330)',
      show: 'tileFields({ id: "s1", kind: "show", parsedTitle: "B" }, {}, { s1: { seasons: 2, watchStep: 40 } }, 160, 240)',
    },
    ["components/common/ui.brs", "components/common/tiles.brs", "build/tests/tile-stub.brs"],
  );
  assert.deepEqual(tile.movie, { itemId: "m1", artWidth: 220, artHeight: 330, watchStep: 50, glyph: "movie", progress: 0.5, title: "A" });
  assert.deepEqual(tile.show, { itemId: "s1", artWidth: 160, artHeight: 240, watchStep: 40, glyph: "show", title: "B" });
  for (const view of ["GridView", "PersonView", "HomeView", "DetailsView", "SearchView"]) {
    assert.match(readRoot(`components/views/${view}.xml`), /common\/tiles\.brs/, view);
  }
  for (const [file, source] of [...sources("components/views"), ...sources("components/common")].filter(([f]) => f !== "tiles.brs")) {
    assert.doesNotMatch(source, /artWidth: [^}]*watchStep: libraryTileStep\(/, `${file} builds no title tile of its own`);
    assert.doesNotMatch(source, /^function (titleTile|titleMarks)\(/m, file);
  }
});
