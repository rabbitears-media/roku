// A watch change reaches a view through liveTouches or watchedList, never as a
// reload of every view; bsc does not check the scripts a component includes
// for the names its observers are given as strings.
import { test } from "node:test";
import assert from "node:assert/strict";
import { mkdirSync, readFileSync, readdirSync, writeFileSync } from "node:fs";
import { brsValues } from "./brs-eval.mjs";
import { join } from "node:path";
import { readRoot } from "./helpers.mjs";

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
const liveFunctions = [...readRoot("components/lib/live.brs").matchAll(/^(?:function|sub) (\w+)/gm)].map((m) => m[1]);
const watching = views.filter((v) => /observeFieldScoped\("watch", "onWatch"\)/.test(v.source));

test("the views that follow watch changes are the ones the design names", () => {
  assert.deepEqual(
    watching.map((v) => v.name.replace(".xml", "")).sort(),
    ["ArtistView", "ChannelView", "CollectionView", "DetailsView", "GridView", "HomeView", "MediaView", "OccasionView", "PersonView", "PlaylistView", "SearchView", "SeasonView", "VideoView"],
  );
});

test("a view that follows watch changes includes what its handler calls", () => {
  for (const v of watching) {
    // A view includes live.brs only when something it includes calls it.
    const others = v.uris.filter((u) => u !== "pkg:/components/lib/live.brs").map((u) => readFileSync(join(root, u.startsWith("pkg:/") ? u.slice(5) : `components/views/${u}`), "utf8")).join("\n");
    const calls = liveFunctions.some((f) => new RegExp(`\\b${f}\\b`).test(others));
    assert.equal(v.uris.includes("pkg:/components/lib/live.brs"), calls, v.name);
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
  const home = views.find((x) => x.name === "HomeView.xml").source.match(/^sub onOwed\([\s\S]*?^end sub$/m)[0];
  assert.match(home, /owed\.stationVersion = true and not showsStations\(\) then return/, "a station's next program reads Home only while it shows stations");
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
  assert.match(readFileSync(join(root, "components/views/PlaylistView.brs"), "utf8"), /uiClear\(m\.top\)\n(?:.*\n)*?\s+watchedRedrawn\(\)/, "the playlist's redraw puts back the wait it cleared");
  const home = readFileSync(join(root, "components/views/HomeView.brs"), "utf8");
  assert.doesNotMatch(home, /uiClear\(m\.top\)/, "Home's redraw clears its page, never the timers beside it");
  assert.match(home, /uiClear\(m\.page\)/);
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
  const task = readRoot("components/tasks/ApiTask.brs");
  assert.match(task, /if cacheRefresh\(m\.cache\) and apiAnswersAgain\(r\) then m\.top\.response = answer\(r\)/);
  // Its second answer asks again only what is kept, as cacheAsk holds the rest.
  assert.match(task, /if apiAnswersAgain\(r\) then m\.replies = \{\}/);
  assert.match(task, /cacheContext\([^\n]*, m\.replies\)/);
  assert.match(readRoot("components/tasks/transport.brs"), /^\s+else\n\s+reply = cacheAsk\(m\.cache, req\)/m, "a question too");
  assert.doesNotMatch(readRoot("components/MainScene.brs"), /cacheVersion/);
  const files = ["components/MainScene.brs", "components/MusicPlayer.brs", ...["components/common", "components/views"].flatMap((d) => readdirSync(join(root, d)).filter((f) => f.endsWith(".brs")).map((f) => `${d}/${f}`))];
  const once = ["onAllSongs", "onOrder", "onDeepItem", "onContainerRows", "onAddLists", "batchOnRows"];
  let drawn = 0;
  for (const f of files) {
    for (const m of readRoot(f).matchAll(/\bnetDraw(?:Call)?\([^\n]*"(\w+)"\)$/gm)) {
      drawn++;
      assert.ok(!once.includes(m[1]) && !m[1].startsWith("onItemMenu"), `${f} ${m[1]} draws once or acts`);
    }
    if (/(menu|container|adding|batch)\.brs$|MainScene|PlayerView|MusicPlayer/.test(f)) assert.doesNotMatch(readRoot(f), /\bnetDraw/, f);
  }
  assert.ok(drawn > 15, "the reads views draw again");
});

test("a write of this device's is told once, at once, and its echo is dropped", () => {
  const writers = { "components/common/watched.brs": "onMarked", "components/common/favorite.brs": "onFavorited", "components/common/menu.brs": "onItemMenuDone", "components/common/container.brs": "onContainerMoved", "components/common/adding.brs": "onAdded" };
  for (const [f, handler] of Object.entries(writers)) {
    const body = readRoot(f).match(new RegExp(`^sub ${handler}\\([\\s\\S]*?^end sub$`, "m"))[0];
    assert.match(body, /netWrote\(event\)/, `${f} ${handler}`);
    assert.doesNotMatch(body, /Version = /, `${f} ${handler} raises no counter of its own`);
  }
  assert.match(readRoot("components/common/adding.brs").match(/^sub onAddCreated\([\s\S]*?^end sub$/m)[0], /netWrote\(event\)/, "a new playlist shows even when adding to it fails");
  const scene = readRoot("components/MainScene.brs");
  const tell = scene.match(/^sub tell\([\s\S]*?^end sub$/m)[0];
  assert.ok(tell.indexOf("liveUnechoed(") >= 0 && tell.indexOf("liveUnechoed(") < tell.indexOf("m.global.live = "), "echoes are dropped before anything hears the batch");
  assert.match(scene, /m\.global\.observeFieldScoped\("wrote", "onWrote"\)/);
  // A write the queue only kept (202) is told again by the server's event
  // once sent, so Home and show progress read what the server derived.
  assert.match(readRoot("components/common/net.brs").match(/^sub netWrote\([\s\S]*?^end sub$/m)[0], /status: r\.status/);
  assert.match(scene.match(/^sub onWrote\([\s\S]*?^end sub$/m)[0], /if w\.status <> 202\n\s+for each id in wrote\.ids\n\s+m\.wrote\[id\] = now/, "a queued write's echo is told");
  assert.match(readRoot("components/tasks/ApiTask.brs").match(/^function loadMarkAll\([\s\S]*?^end function$/m)[0], /return send\("putWatchStates"/, "Mark all answers as the queue kept it");
  const flush = readRoot("components/tasks/QueueTask.brs").match(/^sub flush\(\)[\s\S]*?^end sub$/m)[0];
  assert.match(flush, /if rejected then m\.global\.stateVersion = /, "only a refused write has the views read again");
  assert.doesNotMatch(flush, /if removed\n[^\n]*stateVersion/);
});

// net.brs: a dropped view's reads stop reaching it, and a finished task is
// let go rather than kept until its handler calls again.
test("every view that calls the server drops its reads as it closes", () => {
  const calling = views.filter((v) => /\bnet(?:Call|Load|Draw|DrawCall)\(/.test(v.source));
  assert.ok(calling.length > 20, "the views that call");
  for (const v of calling) {
    // The player's handlers finish what a closed player started: a session
    // that opened after it closed is ended, its BIF frames dropped.
    if (v.name === "PlayerView.xml") continue;
    const xml = readFileSync(join(root, "components/views", v.name), "utf8");
    assert.match(xml, /<function name="close" \/>/, v.name);
    const close = v.source.match(/^function close\(\) as dynamic\n[\s\S]*?^end function$/m);
    assert.ok(close, v.name);
    assert.match(close[0], /^ {4}netDropAll\(\)$/m, v.name);
  }
  const net = readFileSync(join(root, "components/common/net.brs"), "utf8");
  assert.match(net, /task\.observeFieldScoped\("state", "netFinished"\)/);
  assert.match(net.match(/^sub netFinished\([\s\S]*?^end sub$/m)[0], /isSameNode\(task\)[\s\S]*?m\.netTasks\.Delete\(handler\)/, "only the task still named for its handler is let go");
});

test("a closing view drops only its reads, and a finished task is let go once", () => {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  // Tasks as m.netTasks holds them, recording what net.brs does to them.
  writeFileSync(
    join(root, "build/tests/net-stub.brs"),
    `function fakeTask(id as string, request as object) as object
    return { id: id, request: request, control: "run", off: [], unobserveFieldScoped: function(f as string) as boolean
            m.off.Push(f)
            return true
        end function, observeFieldScoped: function(f as string, h as string) as boolean
            return true
        end function, isSameNode: function(o as object) as boolean
            return o.id = m.id
        end function }
end function

function fakeEvent(state as string, task as object) as object
    return { state: state, task: task, getData: function() as string
            return m.state
        end function, getRoSGNode: function() as object
            return m.task
        end function }
end function

function dropping() as object
    grid = fakeTask("grid", { load: "grid", args: {} })
    found = fakeTask("found", { op: "search", params: {}, query: {} })
    saved = fakeTask("saved", { op: "setProfilePreferences", params: {}, query: {} })
    marked = fakeTask("marked", { load: "markAll", args: {} })
    m.netTasks = { onGrid: grid, onFound: found, onSaved: saved, onMarked: marked }
    netDropAll()
    return { grid: [grid.control, grid.off], found: [found.control, found.off], saved: [saved.control, saved.off], marked: [marked.control, marked.off] }
end function

function releasing() as object
    now = fakeTask("now", { load: "grid", args: {} })
    m.netTasks = { onGrid: now }
    netFinished(fakeEvent("done", fakeTask("before", { load: "grid", args: {} })))
    stale = m.netTasks.Count()
    netFinished(fakeEvent("run", now))
    running = m.netTasks.Count()
    netFinished(fakeEvent("done", now))
    return { stale: stale, running: running, done: m.netTasks.Count(), off: now.off }
end function
`,
  );
  const v = brsValues({ dropping: "dropping()", releasing: "releasing()" }, ["components/common/net.brs", "build/tests/net-stub.brs"]);
  assert.deepEqual(v.dropping.grid, ["stop", ["response"]], "a read load stops and is not heard");
  assert.deepEqual(v.dropping.found, ["run", ["response"]], "a read is not heard");
  assert.deepEqual(v.dropping.saved, ["run", []], "a write's handler still hears it");
  assert.deepEqual(v.dropping.marked, ["run", []]);
  assert.deepEqual(v.releasing, { stale: 1, running: 1, done: 0, off: ["state"] }, "only the task named for its handler, once finished");
});

// A play of any of the artist's songs may move one into Popular, as Apple
// reads it for; Roku holds only the five shown.
test("an artist's Popular reads again for a change to its songs at once, for any other once a minute", () => {
  const artist = views.find((v) => v.name === "ArtistView.xml").source;
  assert.match(artist.match(/^sub onWatch\([\s\S]*?^end sub$/m)[0], /then owe\("watch"\) else watchedList\(true\)/);
});

// decor.brs: a list of titles reads, for watch changes alone, only the
// states and progress they touched, as liveDecorAsk picks them.
test("a list of titles reads only what a watch change touched, every state for a change of the profile's", () => {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  writeFileSync(
    join(root, "build/tests/decor-stub.brs"),
    `function decorReads(owed as object, inFlight as boolean) as object
    m.global = { profileId: "p1" }
    m.titles = [{ id: "m1", kind: "movie" }, { id: "s1", kind: "show" }, { id: "m2", kind: "movie" }]
    m.ids = liveIds([m.titles])
    m.netTasks = {}
    if inFlight then m.netTasks.decorOnRead = {}
    m.asked = invalid
    m.owedNames = []
    m.touched = invalid
    decorWatched({ ids: { m1: true, elsewhere: true } })
    decorWatched({ ids: { s1: true } })
    decorWatched({ ids: { elsewhere: true } })
    decorRead(owed)
    return { asked: m.asked, owed: m.owedNames, touched: m.touched }
end function

function decorMerges() as object
    m.titles = [{ id: "m1", kind: "movie" }, { id: "s1", kind: "show" }, { id: "m2", kind: "movie" }]
    m.states = { m1: { positionMs: 1 }, m2: { positionMs: 2 } }
    m.progress = { s1: { watchStep: 50 } }
    decorOnRead({ getData: function() as object
        return { ok: true, data: { states: {}, progress: { s1: { watchStep: 100 } }, items: ["m1"], shows: ["s1"] } }
    end function })
    return { states: m.states, progress: m.progress, drawn: m.drawn }
end function

function decorFull() as object
    m.titles = [{ id: "m1", kind: "movie" }]
    m.drawn = "unset"
    decorOnRead({ getData: function() as object
        return { ok: true, data: { states: { m1: { positionMs: 5 } }, progress: {}, items: invalid, shows: invalid } }
    end function })
    return { states: m.states, drawn: m.drawn }
end function

sub owe(what as string)
    if m.owedNames = invalid then m.owedNames = []
    m.owedNames.Push(what)
end sub

sub netDraw(name as string, args as object, handler as string)
    m.asked = { name: name, args: args, handler: handler }
end sub

sub decorDrawn(at as dynamic)
    m.drawn = at
end sub
`,
  );
  const v = brsValues(
    { watch: "decorReads({ watch: true }, false)", state: "decorReads({ watch: true, stateVersion: true }, false)", busy: "decorReads({ watch: true }, true)", merged: "decorMerges()", full: "decorFull()" },
    ["components/common/decor.brs", "build/tests/decor-stub.brs"],
  );
  assert.deepEqual(v.watch.owed, ["watch", "watch", "watch"], "a change to a title shown, or to an id that may be an episode of a show shown, is owed");
  assert.deepEqual(v.watch.asked, { name: "decor", args: { profileId: "p1", items: ["m1"], shows: ["s1"] }, handler: "decorOnRead" });
  assert.deepEqual(v.watch.touched, {}, "what was read is no longer kept");
  assert.deepEqual(v.state.asked.args, { profileId: "p1" }, "a change to the profile's state reads every state");
  assert.deepEqual(v.busy.asked.args, { profileId: "p1" }, "a read it drops has it read every state");
  assert.deepEqual(v.merged, { states: { m2: { positionMs: 2 } }, progress: { s1: { watchStep: 100 } }, drawn: [0, 1] }, "a read of some titles names their rows");
  assert.deepEqual(v.full, { states: { m1: { positionMs: 5 } }, drawn: null }, "a read of every state names none");
  for (const name of ["OccasionView", "PersonView"]) {
    const source = views.find((x) => x.name === `${name}.xml`).source;
    assert.match(source.match(/^sub onWatch\([\s\S]*?^end sub$/m)[0], /decorWatched\(event\.getData\(\)\)/, name);
    assert.match(source.match(/^sub onOwed\([\s\S]*?^end sub$/m)[0], /decorRead\(owed\)/, name);
    assert.match(source.match(/^sub decorDrawn\([\s\S]*?^end sub$/m)[0], /if read <> invalid\n[\s\S]*?\.content\.replaceChild\(\w+\(m\.titles\[i\]\), i\)[\s\S]*?return\n\s+end if/, `${name} replaces only the rows read`);
  }
});

test("a read of some titles' states asks each alone, a 404 as none and any other failure as the read's", () => {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  const task = readFileSync(join(root, "components/tasks/ApiTask.brs"), "utf8");
  // The loader runs alone over a fake server: brs cannot parse the task's try.
  writeFileSync(
    join(root, "build/tests/decor-task-stub.brs"),
    `${task.match(/^function loadDecor\([\s\S]*?^end function$/m)[0]}

function send(op as string, params = {} as object, query = {} as object, body = invalid as dynamic) as object
    GetGlobalAA().calls.Push(op)
    id = params.itemId
    if id = invalid then id = params.showId
    if id = "none" then return { ok: false, status: 404 }
    if id = "down" then return { ok: false, status: 503 }
    return { ok: true, status: 200, data: { id: id } }
end function

function done(data as object) as object
    return { ok: true, data: data }
end function

function decorStates(profileId as string) as object
    return { m1: {} }
end function

function decorProgress(profileId as string) as object
    return {}
end function

function decorEvery() as object
    return loadDecor({ profileId: "p1" }).data
end function

function decorTask(items as object, shows as object) as object
    GetGlobalAA().calls = []
    r = loadDecor({ profileId: "p1", items: items, shows: shows })
    return { ok: r.ok, data: r.data, calls: GetGlobalAA().calls }
end function
`,
  );
  const v = brsValues({ some: 'decorTask(["m1", "none"], ["s1"])', down: 'decorTask(["down"], [])', every: "decorEvery()" }, ["build/tests/decor-task-stub.brs"]);
  assert.deepEqual(v.some.calls, ["getWatchState", "getWatchState", "getShowProgress"]);
  assert.deepEqual(v.some.data, { states: { m1: { id: "m1" } }, progress: { s1: { id: "s1" } }, items: ["m1", "none"], shows: ["s1"] });
  assert.equal(v.down.ok, false, "a failure keeps what is shown");
  assert.deepEqual(v.every, { states: { m1: {} }, progress: {}, items: null, shows: null }, "a read of every state names none, as an AA's own items() is no answer");
});

// ChannelView: a change to some videos reads them alone and patches their
// tiles; the channel's own change, a scan or too many reads the list again.
test("a channel reads again only the videos a watch change names, the whole list for the channel's", () => {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  writeFileSync(
    join(root, "build/tests/channel-watch-stub.brs"),
    `function channelReads(changes as object, owed as object, inFlight as boolean, focus = invalid as dynamic) as object
    m.global = { profileId: "p1" }
    m.top = { params: { channel: { id: "c1" } } }
    m.page = {}
    m.controls = {}
    if focus <> invalid then m.controls.grid = { itemFocused: focus }
    m.channel = { id: "c1" }
    m.videos = [{ id: "v1" }, { id: "v2" }, { id: "v3" }]
    m.index = {}
    indexVideos(0)
    m.touched = {}
    m.whole = false
    m.owedNames = []
    m.read = invalid
    m.netTasks = {}
    if inFlight then m.netTasks.onPatch = {}
    ' brs has no closures: each event hands its change through the global AA.
    for each c in changes
        GetGlobalAA().change = c
        onWatch({ getData: function() as object
            return GetGlobalAA().change
        end function })
    end for
    onOwed(owed)
    return { owed: m.owedNames, read: m.read, whole: m.whole }
end function

function uiDropped(node as object, name as string) as boolean
    return false
end function

sub owe(what as string)
    m.owedNames.Push(what)
end sub

sub netDraw(name as string, args as object, handler as string)
    m.read = { args: args, handler: handler }
end sub
`,
  );
  const v = brsValues(
    {
      some: 'channelReads([{ ids: { v2: true, elsewhere: true } }, { ids: { elsewhere: true } }], { watch: true }, false)',
      star: "channelReads([], { stateVersion: true }, false)",
      channel: 'channelReads([{ ids: { c1: true } }], { watch: true }, false)',
      scan: "channelReads([], { libraryVersion: true }, false)",
      busy: 'channelReads([{ ids: { v1: true } }], { watch: true }, true)',
      focused: 'channelReads([], { libraryVersion: true }, false, 450)',
    },
    ["components/views/ChannelView.brs", "build/tests/channel-watch-stub.brs"],
  );
  assert.deepEqual(v.some.owed, ["watch"], "a change naming nothing shown is not owed");
  assert.deepEqual(v.some.read, { args: { channelId: "c1", profileId: "p1", videoIds: ["v2"] }, handler: "onPatch" });
  assert.deepEqual(v.star.read.args.videoIds, [], "a star reads the channel, its resume and star alone");
  for (const name of ["channel", "scan", "busy"]) {
    assert.deepEqual(v[name].read, { args: { channelId: "c1", profileId: "p1", keep: null }, handler: "onChannel" }, name);
    assert.equal(v[name].whole, false, name);
  }
  assert.deepEqual(v.focused.read.args.keep, 450, "a full reload reads to the video in focus");
});

test("a channel load reads only the videos named, else a first batch of a few hundred", () => {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  const task = readFileSync(join(root, "components/tasks/ApiTask.brs"), "utf8");
  // The loader runs alone over a fake server: brs cannot parse the task's try.
  writeFileSync(
    join(root, "build/tests/channel-task-stub.brs"),
    `${task.match(/^function loadChannel\([\s\S]*?^end function$/m)[0]}

function send(op as string, params = {} as object, query = {} as object, body = invalid as dynamic) as object
    GetGlobalAA().calls.Push(op)
    if op = "getYouTubeVideo" then return { ok: true, data: { id: params.videoId } }
    return { ok: true, data: { id: "c1", items: [] } }
end function

function sendAll(op as string, params as object, query as object, max = 0 as integer, offset = 0 as dynamic) as object
    GetGlobalAA().calls.Push(op + " " + max.ToStr())
    return { ok: true, data: [{ id: "v9" }], nextOffset: 400 }
end function

function favoriteOf(profileId as string, itemId as string) as boolean
    return false
end function

function done(data as object) as object
    return { ok: true, data: data }
end function

function channelTask(ids as dynamic) as object
    GetGlobalAA().calls = []
    r = loadChannel({ channelId: "c1", profileId: "p1", videoIds: ids })
    return { videos: r.data.videos, rest: r.data.rest <> invalid, calls: GetGlobalAA().calls }
end function
`,
  );
  const v = brsValues({ some: 'channelTask(["v2", "v3"])', whole: "channelTask(invalid)" }, ["build/tests/channel-task-stub.brs"]);
  assert.deepEqual(v.some, { videos: [{ id: "v2" }, { id: "v3" }], rest: false, calls: ["getYouTubeChannel", "listYouTubeVideos", "getYouTubeVideo", "getYouTubeVideo"] });
  assert.deepEqual(v.whole.calls, ["getYouTubeChannel", "listYouTubeVideos", "listYouTubeVideos 400"]);
  assert.equal(v.whole.rest, true, "the rest comes in batches as focus nears them");
});

test("an occasion's rows draw the watch mark of their title, as the other title lists", () => {
  const source = readFileSync(join(root, "components/views/OccasionView.brs"), "utf8");
  assert.match(source.match(/^function rowOf\([\s\S]*?^end function$/m)[0], /watchStep: libraryTileStep\(item, m\.states, m\.progress\)/);
});

// A long list's ids are gathered as its rows load, not walked per event.
test("a list view tests a watch change against the ids it gathered as its rows loaded", () => {
  for (const name of ["ChannelView", "PlaylistView", "CollectionView", "OccasionView", "PersonView"]) {
    const source = views.find((x) => x.name === `${name}.xml`).source;
    assert.doesNotMatch(source.match(/^sub onWatch\([\s\S]*?^end sub$/m)[0], /liveIds\(/, name);
    // A playlist's ids are its play order's, read whole on every load.
    const batch = source.match(/^sub batchRows\([\s\S]*?^end sub$/m);
    if (batch && name !== "PlaylistView") assert.match(batch[0], /liveCollect\(rows, m\.ids\)|indexVideos\(/, `${name} gathers the ids of a batch`);
  }
});

// netDraw answers a handler twice when the server's answer differs from
// the kept one: each starts from a clean page, and builds its list detached.
test("a page drawn from a refreshed kept answer clears what the first answer drew", () => {
  const handlers = { AlbumView: ["onAlbum", /uiClear\(m\.top\)/], ArtistView: ["onArtist", /m\.top\.removeChild\(m\.page\)/], PersonView: ["onItems", /m\.top\.removeChild\(m\.controls\.grid\)/], OccasionView: ["onTitles", /m\.top\.removeChild\(m\.body\)/], PlaylistView: ["draw", /uiClear\(m\.top\)/] };
  for (const [view, [name, clears]] of Object.entries(handlers)) {
    const source = readRoot(`components/views/${view}.brs`);
    const on = source.match(new RegExp(`^sub ${name}\\([\\s\\S]*?^end sub$`, "m"))[0];
    assert.match(on, clears, view);
    assert.doesNotMatch(on, /\.content = CreateObject/, `${view} assigns its list's content once, built`);
  }
});
