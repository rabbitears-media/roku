// A watch change reaches a view through liveTouches or watchedList, never as a
// reload of every view; bsc does not check the scripts a component includes
// for the names its observers are given as strings.
import { test } from "node:test";
import assert from "node:assert/strict";
import { mkdirSync, readFileSync, readdirSync, writeFileSync } from "node:fs";
import { brsValues } from "./brs-eval.mjs";
import { join } from "node:path";

const root = new URL("..", import.meta.url).pathname;
const views = readdirSync(join(root, "components/views"))
  .filter((f) => f.endsWith(".xml"))
  .map((f) => {
    const xml = readFileSync(join(root, "components/views", f), "utf8");
    const uris = [...xml.matchAll(/<script[^>]*uri="([^"]+)"/g)].map((m) => m[1]);
    const source = uris
      .map((u) => readFileSync(join(root, u.startsWith("pkg:/") ? u.slice(5) : `components/views/${u}`), "utf8"))
      .join("\n");
    return { name: f, uris, source };
  });
const watching = views.filter((v) => /observeFieldScoped\("watch", "onWatch"\)/.test(v.source));

test("the views that follow watch changes are the ones the design names", () => {
  assert.deepEqual(
    watching.map((v) => v.name.replace(".xml", "")).sort(),
    ["ArtistView", "ChannelView", "CollectionView", "DetailsView", "GridView", "HomeView", "MediaView", "OccasionView", "PersonView", "PlaylistView", "SearchView", "SeasonView", "VideoView"],
  );
});

test("a view that follows watch changes includes what its handler calls", () => {
  for (const v of watching) {
    assert.ok(v.uris.includes("pkg:/components/lib/live.brs"), v.name);
    assert.match(v.source, /^sub onWatch\(/m, v.name);
    if (/\bwatchedList\(/.test(v.source)) {
      assert.ok(v.uris.includes("pkg:/components/common/watching.brs"), v.name);
      assert.match(v.source, /^sub onWatchRead\(/m, v.name);
      assert.match(v.source, /^sub onUncovered\(/m, v.name);
    }
  }
});

test("no view reloads on a watch change by stateVersion alone, which user actions raise", () => {
  const scene = readFileSync(join(root, "components/MainScene.brs"), "utf8");
  assert.match(scene, /if liveMoves\(events\) then m\.global\.stateVersion/);
  assert.match(scene, /m\.global\.watch = watched/);
});

test("a scan, a station or a playlist reaches the views that show it by its own counter", () => {
  const shows = {
    libraryVersion: ["Home", "Grid", "Media", "Tabs", "Details", "Season", "Channel", "Video", "Collection", "Playlist"],
    stationVersion: ["Home", "Grid", "Media"],
    playlistVersion: ["Home", "Grid", "Media", "Playlist"],
  };
  for (const [counter, names] of Object.entries(shows)) {
    for (const name of names) {
      const v = views.find((x) => x.name === `${name}View.xml`);
      assert.match(v.source, new RegExp(`observeFieldScoped\\("${counter}", "onVersion"\\)`), `${v.name} ${counter}`);
      assert.match(v.source, new RegExp(`unobserveFieldScoped\\("${counter}"\\)`), `${v.name} ${counter} in close`);
    }
  }
});

test("a watch change from elsewhere expires what is kept before the views it reaches read again", () => {
  const scene = readFileSync(join(root, "components/MainScene.brs"), "utf8");
  const subs = scene.split(/^end sub$/m).filter((s) => /m\.global\.watch = /.test(s));
  assert.deepEqual(subs.map((s) => s.match(/^sub (\w+)/m)[1]), ["tell", "onWrote"], "tell also tells what was held while the player was up");
  // A write of this device's expired what is kept as the server answered it,
  // or waits in the queue, whose overlay the reads show.
  const tell = subs[0];
  const expired = tell.indexOf("m.global.cacheExpired = ");
  assert.ok(expired >= 0 && expired < tell.indexOf("m.global.watch = "), tell.match(/^sub \w+/m)[0]);
  assert.match(tell, /if watched <> invalid or events\.Count\(\) = 0 then m\.global\.cacheExpired/, "a resync, held or not, expires too");
  const pop = scene.match(/^sub pop\(\)[\s\S]*?^end sub$/m)[0];
  assert.match(pop, /tell\(held\)/, "what was held is told as it was heard");
});

test("the end of playback raises no counter, nor does Next reveal the views behind", () => {
  const scene = readFileSync(join(root, "components/MainScene.brs"), "utf8");
  const ended = scene.match(/^sub onEnded\(\)[\s\S]*?^end sub$/m)[0];
  assert.doesNotMatch(ended, /Version|m\.global/, "the playback event reaches the views behind");
  assert.match(scene, /netCall\("endPlayback", [^\n]*"onEnded"\)/);
  const next = scene.match(/else if n\.to = "next"\n([\s\S]*?)\n\s+else\n/)[1];
  assert.doesNotMatch(next, /\bpop\(\)|shownVersion|visible = true/, "the player replaces itself");
  assert.match(next, /drop\(m\.stack\.Pop\(\)\)\s+push\("player", n\)/);
});

test("a list's wait for its next read survives a redraw that clears the view", () => {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  // A view's m with a Timer as a child that a redraw takes away, as
  // uiClear does; onWatchRead counts reads.
  writeFileSync(
    join(root, "build/tests/watching-stub.brs"),
    `function waited(redraw as string) as object
    m.top = { appendChild: function(n as object) as boolean
            n.parent = m
            return true
        end function }
    m.reads = invalid
    m.readTimer = invalid
    m.read = 0
    watchedList(true)
    if redraw = "before" then m.readTimer.parent = invalid
    watchedList(true)
    if redraw = "after"
        m.readTimer.parent = invalid
        m.readTimer.control = "stop"
        watchedRedrawn()
    end if
    return { read: m.read, attached: m.readTimer.parent <> invalid, control: m.readTimer.control }
end function

function uiTimer(seconds as float, again as boolean, handler as string) as object
    t = { duration: seconds, control: "", parent: invalid, getParent: function() as dynamic
            return m.parent
        end function }
    m.top.appendChild(t)
    return t
end function

function uiShown() as boolean
    return true
end function

' The device's, which brs lacks: both changes come in the same second.
function Uptime(dummy as integer) as float
    return 100.0
end function

function uiDetached() as boolean
    return false
end function

sub onWatchRead()
    m.read = m.read + 1
end sub
`,
  );
  const v = brsValues({ before: 'waited("before")', after: 'waited("after")' }, ["components/common/watching.brs", "build/tests/watching-stub.brs"]);
  assert.deepEqual(v.before, { read: 1, attached: true, control: "start" }, "a timer a redraw took is put back before it starts");
  assert.deepEqual(v.after, { read: 1, attached: true, control: "start" }, "one running when a redraw took it starts again");
  const home = readFileSync(join(root, "components/views/HomeView.brs"), "utf8");
  assert.match(home, /uiClear\(m\.top\)\n(?:.*\n)*?\s+watchedRedrawn\(\)/, "Home's redraw puts back the wait it cleared");
});

// owed.brs: the counters a view reads again for, and the watch changes it
// shows, reach it only through owe, which holds them while it is hidden or
// covered.
const counters = ["stateVersion", "stationVersion", "playlistVersion", "libraryVersion", "hideVersion"];

test("a view reads again for a counter or a watch change only through what it owes", () => {
  const owing = views.filter((v) => v.source.includes("owe(") || counters.some((c) => v.source.includes(`observeFieldScoped("${c}"`)));
  assert.ok(owing.length > 10, "the views that owe reads");
  for (const v of owing) {
    for (const m of v.source.matchAll(/m\.global\.observeFieldScoped\("(\w+)", "(\w+)"\)/g)) {
      if (counters.includes(m[1])) assert.equal(m[2], "onVersion", `${v.name} ${m[1]}`);
    }
    assert.ok(v.uris.includes("pkg:/components/common/owed.brs"), v.name);
    assert.match(v.source, /^sub onOwed\(/m, v.name);
    assert.match(v.source, /observeField(?:Scoped)?\("(?:visible|shownVersion)", "owedShown"\)|^ {4}owedShown\(\)$/m, `${v.name} reads what it owes once shown`);
    const onWatch = v.source.match(/^sub onWatch\([\s\S]*?^end sub$/m);
    if (onWatch) assert.doesNotMatch(onWatch[0], /netLoad\(|netCall\(|\bload\(\)|onWatchRead\(\)/, `${v.name}: onWatch reads only through owe or watchedList`);
  }
  assert.ok(owing.some((v) => v.name === "TabsView.xml"), "the tabs owe the libraries and Hide kids' content");
});

test("a shown view reads once for every counter a batch raises, a hidden one once it is shown", () => {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  // A view's m whose timer starts but never fires; showing it pays.
  writeFileSync(
    join(root, "build/tests/owed-stub.brs"),
    `function owing(shown as boolean) as object
    m.shown = shown
    m.owed = invalid
    m.owedTimer = invalid
    m.paid = []
    m.top = { appendChild: function(n as object) as boolean
            n.parent = m
            return true
        end function }
    owe("stateVersion")
    owe("libraryVersion")
    owe("stateVersion")
    paidAtOnce = m.paid.Count()
    started = m.owedTimer <> invalid and m.owedTimer.control = "start"
    m.shown = true
    owedShown()
    owedShown()
    return { paidAtOnce: paidAtOnce, started: started, paid: m.paid }
end function

function uiTimer(seconds as float, again as boolean, handler as string) as object
    t = { control: "", parent: invalid, handler: handler, getParent: function() as dynamic
            return m.parent
        end function }
    m.top.appendChild(t)
    return t
end function

function uiShown() as boolean
    return m.shown
end function

sub onOwed(owed as object)
    m.paid.Push(owed)
end sub
`,
  );
  const v = brsValues({ shown: "owing(true)", hidden: "owing(false)" }, ["components/common/owed.brs", "build/tests/owed-stub.brs"]);
  const once = [{ stateVersion: true, libraryVersion: true }];
  assert.deepEqual(v.shown, { paidAtOnce: 0, started: true, paid: once }, "read after the batch, by the timer, once");
  assert.deepEqual(v.hidden, { paidAtOnce: 0, started: false, paid: once }, "nothing while hidden, then once");
});

// A refreshed kept answer reaches only the handler that drew it, never as a
// reload of every view, and never a handler that acts or draws only once.
test("a read answers again only to a handler that draws it again", () => {
  const read = (p) => readFileSync(join(root, p), "utf8");
  const task = read("components/tasks/ApiTask.brs");
  assert.match(task, /if cacheRefresh\(m\.cache\) and apiAnswersAgain\(r\) then m\.top\.response = answer\(r\)/);
  assert.doesNotMatch(read("components/MainScene.brs"), /cacheVersion/);
  const files = ["components/MainScene.brs", "components/MusicPlayer.brs", ...["components/common", "components/views"].flatMap((d) => readdirSync(join(root, d)).filter((f) => f.endsWith(".brs")).map((f) => `${d}/${f}`))];
  const once = ["onEntries", "onAlbum", "onArtist", "onItems", "onTitles", "onAllSongs", "onOrder", "onDeepItem", "onContainerRows", "onAddLists", "batchOnRows"];
  let drawn = 0;
  for (const f of files) {
    for (const m of read(f).matchAll(/\bnetDraw(?:Call)?\([^\n]*"(\w+)"\)$/gm)) {
      drawn++;
      assert.ok(!once.includes(m[1]) && !m[1].startsWith("onItemMenu"), `${f} ${m[1]} draws once or acts`);
    }
    if (/(menu|container|adding|batch)\.brs$|MainScene|PlayerView|MusicPlayer/.test(f)) assert.doesNotMatch(read(f), /\bnetDraw/, f);
  }
  assert.ok(drawn > 15, "the reads views draw again");
});

test("a write of this device's is told once, at once, and its echo is dropped", () => {
  const read = (p) => readFileSync(join(root, p), "utf8");
  const writers = { "components/common/watched.brs": "onMarked", "components/common/favorite.brs": "onFavorited", "components/common/menu.brs": "onItemMenuDone", "components/common/container.brs": "onContainerMoved", "components/common/adding.brs": "onAdded" };
  for (const [f, handler] of Object.entries(writers)) {
    const body = read(f).match(new RegExp(`^sub ${handler}\\([\\s\\S]*?^end sub$`, "m"))[0];
    assert.match(body, /netWrote\(event\)/, `${f} ${handler}`);
    assert.doesNotMatch(body, /Version = /, `${f} ${handler} raises no counter of its own`);
  }
  assert.match(read("components/common/adding.brs").match(/^sub onAddCreated\([\s\S]*?^end sub$/m)[0], /netWrote\(event\)/, "a new playlist shows even when adding to it fails");
  const scene = read("components/MainScene.brs");
  const tell = scene.match(/^sub tell\([\s\S]*?^end sub$/m)[0];
  assert.ok(tell.indexOf("liveUnechoed(") >= 0 && tell.indexOf("liveUnechoed(") < tell.indexOf("m.global.live = "), "echoes are dropped before anything hears the batch");
  assert.match(scene, /m\.global\.observeFieldScoped\("wrote", "onWrote"\)/);
  const flush = read("components/tasks/QueueTask.brs").match(/^sub flush\(\)[\s\S]*?^end sub$/m)[0];
  assert.match(flush, /if rejected then m\.global\.stateVersion = /, "only a refused write has the views read again");
  assert.doesNotMatch(flush, /if removed\n[^\n]*stateVersion/);
});
