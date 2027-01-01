// The player's wiring that only a SceneGraph runtime could show; its rules
// are tested in tests/player_test.brs and tests/library_test.brs.
import { test } from "node:test";
import assert from "node:assert/strict";
import { mkdirSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { brsValues } from "./brs-eval.mjs";
import { body, read } from "./helpers.mjs";

const player = read("../components/views/PlayerView.brs");

// onHide leaves the controls up while paused and the timer runs once, so a
// resume that no key press made, as the other viewer's, must start it again.
test("controls left up by a pause fade again once the stream plays", () => {
  const playing = body(player, "onState").match(/if state = "playing"([\s\S]*?)else if/)?.[1] ?? "";
  assert.match(playing, /if m\.overlay\.visible\s+m\.hide\.control = "stop"\s+m\.hide\.control = "start"/);
});

// Apple TV and Android TV hide theirs 3 seconds after the last key too.
test("the controls hide 3 seconds after the last key", () => {
  assert.match(player, /m\.hide = uiTimer\(3, false, "onHide"\)/);
});

// As Apple's and Android's cards say it; Next up is a Home row's name.
test("the end-of-video card says Up next", () => {
  assert.ok(body(player, "drawUpNext").includes('"Up next: " + m.upNext.title'));
});

// The widths are the Roku system font's, measured in screenshots/tv: a Button's
// fill is its label and 38 either side, 40 more with an icon, and the ring
// it hides until focused still adds 10 a side to its boundingRect.
test("the Up next card holds its buttons, title and line inside its padding, within the screen's margins", () => {
  const root = new URL("..", import.meta.url).pathname;
  mkdirSync(join(root, "build/tests"), { recursive: true });
  writeFileSync(
    join(root, "build/tests/player-card-stub.brs"),
    `${body(player, "drawUpNext").replaceAll("uiButton(", "stubButton(")}

function stubButton(parent as object, id as string, text as string, kind as string, x as integer, y as integer, small = false as boolean, icon = "" as string) as object
    labels = { "Play now": 121.0, "Cancel": 92.0, "Autoplay": 122.0 }
    w = labels[text] + 76
    if icon <> "" then w = w + 40
    return { width: w, translation: [x, y], setFocus: function(on as boolean) as boolean
        return on
    end function, boundingRect: function() as object
        return { width: m.width + 20 }
    end function, GetChild: function(i as integer) as object
        return { width: m.width }
    end function }
end function

function card(autoplay as boolean, current as dynamic) as object
    m.top = CreateObject("roSGNode", "Group")
    m.card = invalid
    m.controls = {}
    m.rings = {}
    m.current = current
    m.autoplay = autoplay
    m.secondsLeft = 10
    m.upNext = { title: string(200, "W"), line: string(200, "W") }
    out = []
    ' Every second draws it again.
    for i = 1 to 2
        drawUpNext()
        fills = []
        for each id in m.layout[0]
            fills.Push([m.controls[id].translation[0], m.controls[id].translation[0] + m.controls[id].width])
        end for
        labels = []
        for each n in m.card.getChildren(-1, 0)
            if n.subtype() = "Label" and Len(n.text) > 100 then labels.Push([n.translation[0], n.translation[0] + n.width, n.wrap])
        end for
        out.Push({ x: m.card.translation[0], w: m.card.getChild(0).width, fills: fills, labels: labels })
    end for
    return out
end function
`,
  );
  const states = [];
  for (const auto of [true, false]) for (const current of ["invalid", '"upPlay"', '"upCancel"', '"upAuto"']) states.push(`card(${auto}, ${current})`);
  const v = brsValues(Object.fromEntries(states.map((s, i) => [`s${i}`, s])), ["components/common/ui.brs", "components/common/view.brs", "build/tests/player-card-stub.brs"]);
  for (const [i, draws] of Object.values(v).entries()) {
    assert.deepEqual(draws[1], draws[0], "a redraw moves nothing");
    const { x, w, fills, labels } = draws[0];
    assert.equal(fills.length, 3);
    assert.equal(labels.length, 2);
    for (const [a, b] of [...fills, ...labels]) assert.ok(a >= 32 && b <= w - 31, `${states[i]}: ${a} to ${b} in ${w}`);
    for (let j = 1; j < 3; j++) assert.ok(fills[j][0] - fills[j - 1][1] >= 20, "no ring covers the next button");
    for (const [, , wrap] of labels) assert.equal(wrap, false, "one line, which a Label ends in an ellipsis");
    assert.ok(x >= 96 && x + w <= 1920 - 96, `${x} and ${w} wide`);
  }
});

test("the player reads the file's facts, and starts subtitles by the profile's language", () => {
  const api = read("../components/tasks/ApiTask.brs");
  assert.ok(api.includes("p.Append(libraryFileFacts(file))"));
  // A station program without a file still has an audio list to read.
  assert.match(api, /p = \{ stream: r\.data\.stream, onAir: r\.data\.onAir,.*audio: \[\] \}/);
  assert.ok(body(player, "followCaptionMode").includes("playerSubtitleStart(profileActive(m.global.me, m.global.profileId), m.top.params.audioTrackId, m.info, m.stream.sidecars, di.GetCaptionsMode(), di.GetPreferredCaptionLanguage())"));
});

// The captions mode is the Roku's own: only a pick in the player sets it.
test("subtitles follow the Roku's captions mode until the viewer picks one", () => {
  const captions = body(player, "captions");
  assert.ok(captions.includes("playerCaptions(m.subtitle, m.picked, m.stream.sidecars)"));
  assert.match(captions, /if c\.mode <> invalid and c\.mode <> m\.modeSet\s+m\.video\.globalCaptionMode = c\.mode\s+m\.modeSet = c\.mode/);
  assert.ok(body(player, "onStarted").includes("if not m.picked then followCaptionMode()"));
  assert.ok(body(player, "onChanged").includes("if changed.captionMode <> invalid and not m.picked then followCaptionMode()"));
  assert.match(body(player, "onChosen"), /m\.subtitle = o\.key\s+m\.picked = true/);
  assert.ok(read("../components/tasks/DeviceWatchTask.brs").includes("changed.captionMode = mode"));
});

test("both players step a tune-in answer through the same lib decision", () => {
  assert.ok(body(player, "onTuned").includes("stationTuneStep(m.station.kind, r,"));
  const music = read("../components/MusicPlayer.brs").match(/^sub onStation\([\s\S]*?^end sub/m)?.[0] ?? "";
  assert.ok(music.includes("stationTuneStep(enumLibraries().music, r,"));
  // Each backs off as failures run on, and starts over on any other answer.
  for (const [name, f, call] of [["PlayerView", body(player, "onTuned"), "stationTuneStep(m.station.kind, r, CreateObject(\"roDateTime\").AsSeconds(), m.retries)"], ["MusicPlayer", music, "stationTuneStep(enumLibraries().music, r, CreateObject(\"roDateTime\").AsSeconds(), m.retries)"]]) {
    assert.ok(f.includes(call), name);
    assert.match(f, /if plan\.mode = "retry"\n\s+m\.retries = m\.retries \+ 1\n\s+else\n\s+m\.retries = 0\n\s+end if/, name);
  }
});

// Until the video node has the stream it reads 0; a bar drawn then shows the
// stream's start. A station and a Watch together keep the node's readings.
test("the bar stands at the stream's start until the node plays, outside stations and Watch together", () => {
  const tick = body(player, "tick");
  assert.match(tick, /if m\.station = invalid and m\.tg = invalid\s+bar = playerBarClock\(m\.startMs, at, duration, m\.item\)/);
  assert.ok(tick.indexOf("playerBarClock") < tick.indexOf("if m.scrub <> invalid then at = m.scrub"));
});

// Skip Intro and Skip Credits follow tests/segments_test.brs's rules; these
// hold the player to them.
const onKey = player.match(/^function onKeyEvent\([\s\S]*?^end function/m)?.[0] ?? "";

test("each position steps through the playback's segments once the stream plays, none for a station", () => {
  assert.match(body(player, "onStarted"), /if m\.skips = invalid\s+m\.skips = segmentsPlayback\(m\.info\.segments\)\s+m\.skipProfile = profileActive\(m\.global\.me, m\.global\.profileId\)/);
  assert.ok(!body(player, "onTuned").includes("m.skips"));
  assert.ok(body(player, "onPosition").includes("atSegment()"));
  const at = body(player, "atSegment");
  assert.ok(at.includes("if m.skips = invalid or m.gone or m.stream = invalid or m.upNext <> invalid or m.startMs <> invalid or m.scrub <> invalid then return"));
  // A seek clears m.played until the node plays from where it landed.
  assert.ok(at.includes('if not m.played and m.video.state <> "paused" then return'));
  assert.ok(body(player, "seekTo").includes("m.played = false"));
  assert.ok(at.includes("segmentsStep(m.skips, nowMs(), streamMs(), m.skipProfile, m.tg <> invalid)"));
});

test("a skip is a seek a Watch together follows, and the viewer's own seeks mark where they land", () => {
  const skip = body(player, "skipSegment");
  assert.ok(skip.includes("ms = segmentsSkipTo(s, streamMs(), m.tg <> invalid)"));
  assert.match(skip, /seekTo\(ms \/ 1000\)\s+syncLocal\(not playerPaused\(m\.video\.state, m\.hold\), ms\)/);
  assert.match(body(player, "viewerSeek"), /segmentsSeeked\(m\.skips, ms\)\s+showSkip\(segmentsStep\(m\.skips, ms, streamMs\(\), m\.skipProfile, m\.tg <> invalid\)\.show\)\s+end if\s+seekTo\(seconds\)/);
  assert.ok(body(player, "endScrub").includes("viewerSeek(m.scrub)") && !body(player, "endScrub").includes("seekTo("));
  assert.match(onKey, /at = m\.video\.position - skipFor\(-1\)\s+if at < 0 then at = 0\s+viewerSeek\(at\)/);
});

test("OK skips while the Skip control holds focus over the hidden overlay; Play still toggles", () => {
  const hidden = onKey.match(/else if not m\.overlay\.visible([\s\S]*?)else if m\.current = "seek"/)?.[1] ?? "";
  assert.match(hidden, /else if key = "OK" and skipVisible\(\)[\s\S]*?skipSegment\(m\.skipShown\)\s+return true\s+else if key = "OK"\s+toggle\(false\)/);
  assert.match(onKey, /else if key = "play"\s+toggle\(playerPaused\(m\.video\.state, m\.hold\)\)/);
  assert.match(onKey, /else if m\.current = "skip"\s+skipSegment\(m\.skipShown\)/);
  assert.match(body(player, "drawSkip"), /if shown and not m\.overlay\.visible and \(had or m\.top\.isInFocusChain\(\)\)\s+m\.skipButton\.setFocus\(true\)/);
  assert.match(body(player, "onHide"), /m\.top\.setFocus\(true\)\s+drawSkip\(\)/);
});

// Up from the bar reaches the Skip control, over it, before the chapter strip.
test("with the overlay up, the Skip control heads the layout and takes focus only by Up", () => {
  const draw = body(player, "drawSkip");
  assert.ok(draw.includes('if shown and m.layout <> invalid then m.layout.Unshift(["skip"])'));
  assert.ok(onKey.includes('key = "up" and m.current = "seek" and m.info.chapters.Count() >= 2 and not skipVisible()'));
  assert.ok(body(player, "drawOverlay").indexOf("m.controls.skip = m.skipButton") < body(player, "drawOverlay").indexOf("if m.current = invalid or m.controls[m.current] = invalid"));
});

test("the Skip control gives way to a scrub, the strip, a menu, Up next and the end", () => {
  assert.ok(body(player, "drawSkip").includes("shown = m.skipShown <> invalid and m.scrub = invalid and m.strip < 0 and m.menu = invalid and m.upNext = invalid"));
  for (const name of ["drawPreview", "drawStrip", "openMenu", "closeMenu"]) assert.ok(body(player, name).includes("drawSkip()"), name);
  assert.match(body(player, "offerUpNext"), /showSkip\(invalid\)\s+drawUpNext\(\)\s+uiFocus\("upPlay"\)/);
  assert.match(body(player, "onState"), /else if state = "finished"\s+showSkip\(invalid\)/);
});

// Back closes a StandardMessageDialog without a button, which would leave a
// black player behind it.
test("Back on the player's error dialog leaves the player as OK does", () => {
  const fail = body(player, "fail");
  assert.ok(fail.includes('d.observeFieldScoped("buttonSelected", "onFailClosed")'));
  assert.ok(fail.includes('d.observeFieldScoped("wasClosed", "onFailClosed")'));
  assert.match(body(player, "onFailClosed"), /event\.getRoSGNode\(\)\.close = true\s+leave\("back"\)/);
});

// A timer left armed would run the sync, the Up next countdown or a station's
// next tune on a dropped player.
test("close stops every timer the player and its sync start", () => {
  const close = player.match(/^function close\(\)[\s\S]*?^end function/m)?.[0] ?? "";
  assert.match(close, /for each child in m\.top\.getChildren\(-1, 0\)\s+if child\.subtype\(\) = "Timer" then child\.control = "stop"/);
  // Only uiTimer, which makes each a child of m.top, makes them.
  const scripts = player + read("../components/common/togethersync.brs");
  assert.ok(scripts.includes("uiTimer("));
  assert.doesNotMatch(scripts, /"Timer"\)/);
  assert.match(read("../components/common/ui.brs"), /^function uiTimer\([^)]*\) as object\s+t = m\.top\.CreateChild\("Timer"\)/m);
});

// Every telemetry reply runs captions(); a same-value write may reload the
// track. A new content node holds no track until one is written.
test("the subtitle track is written only when it changes", () => {
  assert.match(body(player, "captions"), /if url <> "" and url <> m\.trackSet\s+m\.video\.subtitleTrack = url\s+m\.trackSet = url/);
  assert.match(body(player, "load"), /m\.video\.content = c\s+m\.trackSet = ""[\s\S]*captions\(\)/);
});

// A telemetry reply comes every 10 seconds; a redraw rebuilds the whole
// overlay. Only the quality pill shows what a continue or a rung moves.
test("a stream update or a rung change redraws the overlay only for a changed pill it shows", () => {
  assert.match(body(player, "drawOverlay"), /pill = qualityPill\(m\.stream, rungInUse\(\)\)\s+m\.pillShown = FormatJson\(pill\)/);
  assert.match(body(player, "redrawPill"), /if FormatJson\(qualityPill\(m\.stream, rungInUse\(\)\)\) <> m\.pillShown then drawOverlay\(\)/);
  const update = body(player, "onUpdate").match(/else([\s\S]*?)end if\s+end sub/)?.[1] ?? "";
  assert.match(update, /m\.stream = r\.data\.stream\s+captions\(\)\s+if m\.overlay\.visible then redrawPill\(\)/);
  assert.doesNotMatch(update, /drawOverlay\(\)/);
  assert.match(body(player, "onSegment"), /if moved and m\.overlay\.visible then redrawPill\(\)/);
  // A pill that changed while hidden is drawn as the overlay shows.
  assert.match(body(player, "show"), /^sub show\(\)\s+redrawPill\(\)/);
});

// Each Left or Right on the strip, and each scrub step, four a second while a
// scan key is held, would otherwise make and decode a card's or the preview's
// nodes again.
test("a strip move and a scrub step change the nodes they show, making none", () => {
  const makes = /CreateChild|uiClear|ui(Label|Shape|Image|Ring|Rect)\(/;
  const scrubBadge = player.match(/^function scrubBadge\([\s\S]*?^end function/m)?.[0] ?? "";
  for (const [name, text] of [["drawStrip", body(player, "drawStrip")], ["drawPreview", body(player, "drawPreview")], ["scrubBadges", body(player, "scrubBadges")], ["scrubBadge", scrubBadge]]) {
    assert.ok(text, name);
    assert.doesNotMatch(text, makes, name);
  }
  assert.ok(body(player, "drawStrip").includes("if m.stripCards.Count() = 0 then makeStrip()"));
  assert.ok(body(player, "drawPreview").includes("if m.previewParts = invalid then makePreview()"));
  // A redraw of the overlay replaces the groups they were made in.
  assert.match(body(player, "drawOverlay"), /m\.stripGroup = m\.overlay\.CreateChild\("Group"\)\s+m\.stripCards = \[\]/);
  assert.match(body(player, "drawOverlay"), /m\.preview = m\.bar\.CreateChild\("Group"\)\s+m\.preview\.visible = false\s+m\.previewParts = invalid/);
});

// The episode names its show and season, so nothing is read for them before
// the stream starts; an episode that lacks its season number reads its season.
test("an episode starts without reading its show, and its season only for a missing number", () => {
  const root = new URL("..", import.meta.url).pathname;
  const tasks = read("../components/tasks/ApiTask.brs");
  const fn = (name) => tasks.match(new RegExp(`^function ${name}\\([\\s\\S]*?^end function`, "m"))?.[0] ?? "";
  mkdirSync(join(root, "build/tests"), { recursive: true });
  writeFileSync(
    join(root, "build/tests/player-play-stub.brs"),
    `${fn("loadPlay")}

${fn("nextSeasonPremiere")}

' Season s1 of show sh1 holds e1 and e2; season s2 follows it.
function send(op as string, params = {} as object, query = {} as object, body = invalid as dynamic) as object
    GetGlobalAA().calls.Push({ op: op, params: params, query: query })
    if op = "getItem" and params.itemId = "e1" then return { ok: true, data: GetGlobalAA().episode }
    if op = "getItem" and params.itemId = "e2" then return { ok: true, data: GetGlobalAA().episode }
    if op = "getItem" and params.itemId = "s1" then return { ok: true, data: { id: "s1", kind: "season", parentId: "sh1", seasonNumber: 1, parsedTitle: "Season 1" } }
    if op = "getItem" then return { ok: true, data: { id: params.itemId, kind: "show", parsedTitle: "Show" } }
    if op = "listItems" then return { ok: true, data: { items: [{ id: "e3" }] } }
    return { ok: true, data: { mediaFileId: invalid } }
end function

function sendAll(op as string, params as object, query as object, max = 0 as integer, offset = 0 as dynamic) as object
    GetGlobalAA().calls.Push({ op: op + "*", params: params, query: query })
    if query.parentId = "sh1" then return { ok: true, data: [{ id: "s1", seasonNumber: 1 }, { id: "s2", seasonNumber: 2 }] }
    return { ok: true, data: [{ id: "e1" }, { id: "e2" }] }
end function

function done(data as object) as object
    return { ok: true, data: data }
end function

function checkedSnapshot(quality as object) as object
    return {}
end function

sub describeFile(p as object, item as object, editionId as dynamic, playing as dynamic)
end sub

function playEpisode(episode as object) as object
    GetGlobalAA().calls = []
    GetGlobalAA().episode = episode
    r = loadPlay({ itemId: episode.id, profileId: "p1", video: false, quality: {} })
    return { title: r.data.title, nextId: r.data.nextId, calls: GetGlobalAA().calls }
end function
`,
  );
  const episode = (id, extra) => `{ id: "${id}", kind: "episode", parentId: "s1", parsedTitle: "Pilot", episodeNumber: 1${extra} }`;
  const named = ', showId: "sh1", showTitle: "Severance", seasonNumber: 1';
  const v = brsValues(
    {
      first: `playEpisode(${episode("e1", named)})`,
      finale: `playEpisode(${episode("e2", named)})`,
      unnumbered: `playEpisode(${episode("e2", ', showId: "sh1", showTitle: "Severance"')})`,
    },
    ["build/tests/player-play-stub.brs"],
  );
  const reads = (calls) => calls.filter((c) => c.op === "getItem").map((c) => c.params.itemId);
  assert.equal(v.first.title, "Severance", "the show's title, as the episode names it");
  assert.equal(v.first.nextId, "e2");
  assert.deepEqual(reads(v.first.calls), ["e1"], "the episode alone");
  assert.equal(v.finale.nextId, "e3", "a finale is followed by the next season's premiere");
  assert.deepEqual(reads(v.finale.calls), ["e2"]);
  assert.ok(v.finale.calls.some((c) => c.op === "listItems*" && c.query.parentId === "sh1"), "the show's seasons, by the episode's showId");
  assert.equal(v.unnumbered.nextId, "e3");
  assert.deepEqual(reads(v.unnumbered.calls), ["e2", "s1"], "its season for the number, never the show");
});

// A reaped session's restart plays the same title: the BIF already cut,
// named for the first session, serves it, and close drops it.
test("a restarted session keeps the previews it has and loads none again", () => {
  assert.equal(player.match(/netLoad\("bif"/g).length, 1);
  assert.match(body(player, "onStarted"), /if r\.data\.stream\.previews <> invalid and m\.bifSession = invalid\n\s+m\.bifSession = r\.data\.stream\.sessionId\n\s+netLoad\("bif"/);
  assert.doesNotMatch(body(player, "onBif"), /m\.stream/, "the answer is the first session's, whatever stream plays now");
});
