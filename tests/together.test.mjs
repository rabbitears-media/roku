// The Watch Together wiring that only a SceneGraph runtime could show: which
// lib decision each view, the scene and the router call. The decisions
// themselves are tested in tests/together_test.brs and tests/player_test.brs.
import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";

const read = (p) => readFileSync(new URL(p, import.meta.url), "utf8");
const body = (source, name) => new RegExp(`^(?:sub|function) ${name}\\(.*?^end (?:sub|function)`, "ms").exec(source)?.[0] ?? "";
const calls = (text, call) => text.includes(call);
const scene = read("../components/MainScene.brs");
// The player's scripts: the view and its Watch Together sync.
const player = read("../components/views/PlayerView.brs") + "\n" + read("../components/common/togethersync.brs");
const details = read("../components/common/together.brs");

test("the router leaves what a leaving view held, and a player leaves only this TV unless told", () => {
  assert.ok(calls(body(scene, "release"), "togetherLeaveCall(n)"));
  assert.ok(calls(body(player, "close"), "playerHeld("));
  assert.ok(calls(body(player, "leave"), "playerLeave(n, target, scope,"));
  assert.match(player, /^sub leave\(target as string, scope = "self" as string\)/m);
});

test("the end of the video, Back and the leave dialog go through the lib", () => {
  assert.ok(calls(body(player, "onState"), "playerAtEnd(m.station <> invalid, m.tg <> invalid)"));
  assert.match(body(player, "onKeyEvent"), /togetherAsksToLeave\(m\.stream <> invalid, m\.tg, m\.global\.profileId\)\s+openMenu\("leave"\)/);
  assert.ok(calls(body(player, "openMenu"), "togetherLeaveMenu(m.tg, m.global.profileId)"));
  assert.ok(calls(body(player, "onChosen"), "togetherLeaveScope(o.key)"));
  assert.ok(!player.includes('"everyone"'), "only togetherLeaveScope ends it for everyone");
});

test("an answer that ended it closes the player and says who ended it", () => {
  assert.ok(calls(body(player, "syncTake"), "togetherOutcome(m.tg, w, m.global.profileId)"));
  assert.ok(calls(body(player, "syncTake"), "syncEnd(heard.notice)"));
  assert.match(body(player, "onSync"), /r\.status = 404\s+syncEnd\(""\)/);
  const end = body(player, "syncEnd");
  // m.tg goes first, so close() leaves nothing for the router to leave.
  assert.ok(end.indexOf("m.tg = invalid") >= 0 && end.indexOf("m.tg = invalid") < end.indexOf("close()"));
  assert.ok(calls(end, "n.notice = said"));
  assert.ok(calls(body(scene, "onNavigate"), "say(n.notice)"));
});

test("the player includes its Watch Together sync", () => {
  assert.match(read("../components/views/PlayerView.xml"), /uri="pkg:\/components\/common\/togethersync\.brs"/);
});

test("the sync chip names the other members", () => {
  assert.ok(calls(body(player, "togetherOverlay"), "togetherSync(m.tg, me)"));
});

test("the banner follows the live events app-wide and stays off the player", () => {
  assert.match(read("../components/MainScene.xml"), /uri="pkg:\/components\/lib\/together\.brs"/);
  assert.match(body(scene, "tell"), /liveNames\(events, "watch_together"\) then offersAsk\(\)/);
  const root = body(scene, "root");
  assert.ok(calls(root, "follow()") && calls(root, "offersAsk()"));
  assert.ok(calls(body(scene, "onOffers"), "m.offers = r.data.items"));
  for (const name of ["push", "pop", "onOffers", "dismissOffer"]) assert.ok(calls(body(scene, name), "bannerDraw()"), name);
  const draw = body(scene, "bannerDraw");
  assert.ok(calls(draw, "togetherBannerFor(top, m.offers, m.global.profileId, m.dismissed)"));
  assert.ok(calls(draw, "togetherBanner(w)"));
  // Never steals focus: it only keeps or hands back focus it already had.
  for (const line of draw.split("\n").filter((l) => /setFocus/.test(l))) assert.match(line, /if focused then/);
});

test("the scene hands keys to the banner, and the tabs leave Up to it", () => {
  assert.ok(calls(body(scene, "bannerKey"), "togetherBannerKey(key,"));
  assert.match(body(scene, "onKeyEvent"), /press and bannerKey\(key\) then return true/);
  assert.doesNotMatch(body(read("../components/views/TabsView.brs"), "onKeyEvent"), /return key = "up"/);
});

test("Join joins, then opens the title's details; Dismiss holds for this run", () => {
  assert.match(body(scene, "joinOffer"), /netCall\("joinWatchTogether", \{ watchTogetherId: m\.offer\.id \}/);
  assert.ok(calls(body(scene, "onJoinedOffer"), 'push("details", togetherDetails(r.data))'));
  assert.match(body(scene, "onJoinedOffer"), /then leaveBehind\(m\.stack\.Peek\(\)\)\s+push\("details"/, "the page it covers leaves its Watch together");
  assert.ok(calls(body(scene, "dismissOffer"), "m.dismissed.AddReplace(m.offer.id, true)"));
});

test("details' rows, lobby and Play together go through the lib", () => {
  assert.ok(calls(body(details, "togetherSelect"), "togetherAction(id, m.tg, m.tgItem)"));
  const lobby = body(details, "togetherLobby");
  for (const call of ["togetherHere(m.tg)", "togetherChips(m.tg, me)", '"The lobby will stay open until someone presses play."']) assert.ok(calls(lobby, call), call);
  assert.ok(calls(body(details, "togetherTake"), "togetherStarts(was, now, m.global.profileId) and m.top.visible"));
  assert.ok(calls(body(details, "togetherStarted"), "togetherReopens(was, m.tg)"));
});

test("the player reports its status in a hold through the lib, on each change", () => {
  assert.ok(calls(body(player, "syncReport"), "togetherReadiness(m.tg, m.tgReported,"));
  assert.ok(calls(body(player, "syncAsk"), "togetherAskQuery(op, query, m.tgTrip)"));
  // A report that never arrived is sent again with the next answer.
  assert.match(body(player, "onSync"), /if not r\.ok then m\.tgReported = ""/);
  for (const name of ["syncTake", "onState", "onStarted"]) assert.ok(calls(body(player, name), "syncReport()"), name);
  // First seen in a hold: a report stands in for the first poll.
  assert.ok(calls(body(player, "syncStart"), "if w.hold <> invalid then syncReport() else syncPoll()"));
});

test("Play or Pause in a hold cancels it, and a jump is reported", () => {
  assert.ok(calls(body(player, "toggle"), "togetherCancel(m.tg)"));
  const follow = body(player, "syncFollow");
  assert.ok(calls(follow, "togetherJump(f.seekMs, nowMs(), f.aimMs)"));
  // A seek that landed early is not made again: the rule is told the position sought and the tries made.
  assert.ok(calls(follow, "togetherAllowance(m.stream, m.tg.hold <> invalid), m.tgSought, m.tgTries)"));
  assert.match(follow, /if m\.tgLanding and m\.tgSettle\.TotalMilliseconds\(\) < 10000 then return/);
  assert.match(follow, /if not m\.tg\.playing then m\.tgSought = f\.aimMs/);
  assert.match(body(player, "onState"), /syncLanded\(\)\s+syncReport\(\)/);
  assert.ok(calls(body(player, "syncReport"), "nowMs(), m.tgSought)"));
  for (const name of ["syncFollow", "syncLocal"]) assert.ok(calls(body(player, name), "togetherAllowance(m.stream, m.tg.hold <> invalid)"), name);
});

test("the waiting card shows after a second of hold, between the video and the overlay", () => {
  assert.match(player, /m\.waitTimer = uiTimer\(1, false, "onWaitShow"\)/);
  const hold = body(player, "syncHold");
  assert.ok(calls(hold, 'm.waitTimer.control = "start"'));
  for (const call of ['togetherWaitEnd(m.tg) = "finish"', "togetherWaitRows(m.waitHold, true)", "m.waitCard.finish = true", "m.top.removeChild(m.waitCard)"]) assert.ok(calls(hold, call), call);
  assert.ok(calls(body(player, "onWaitShow"), 'CreateObject("roSGNode", "WaitCard")'));
  assert.ok(calls(body(player, "onWaitShow"), "m.top.insertChild(m.waitCard, 2)"));
  assert.match(body(player, "onState"), /m\.loading\.visible = state = "buffering" and m\.waitCard = invalid/);
  // Index 2 is above the Video node and the loading label and under the
  // overlay, so the Leave menu is over the card.
  const init = body(player, "init");
  const beforeOverlay = init.slice(0, init.indexOf("m.overlay = m.top.CreateChild"));
  assert.equal(beforeOverlay.match(/m\.top\.CreateChild\(|ui\w+\(m\.top,|uiTimer\(/g)?.length, 2);
});

test("the waiting card draws the splash's marks", () => {
  const card = read("../components/widgets/WaitCard.brs");
  for (const image of ["lucide-circle-filled.png", "lucide-check.png", "lucide-circle-28.png", "lucide-loader-circle.png"]) assert.ok(card.includes(`"${image}"`), image);
  assert.match(card, /"Waiting for everyone"[\s\S]*"Playback starts when everyone is ready\."/);
});

test("a details view leaves its Watch Together when the router drops it or pushes another details over it", () => {
  const held = body(details, "togetherHeld");
  assert.ok(calls(held, "togetherLeaving(m.tg, m.global.profileId)"));
  // An answer already in flight must not bring the Watch Together back.
  assert.ok(calls(held, "m.tg = invalid") && calls(held, 'm.tgAsk = "left"'));
  for (const view of ["DetailsView", "VideoView"]) {
    assert.match(read(`../components/views/${view}.xml`), /<function name="leaveTogether" \/>/, view);
    assert.ok(calls(body(read(`../components/views/${view}.brs`), "leaveTogether"), "return togetherHeld()"), view);
  }
  assert.ok(calls(body(scene, "drop"), "leaveBehind(v)"));
  assert.match(body(scene, "leaveBehind"), /held = v\.callFunc\("leaveTogether"\)\s+if held <> invalid then release\(held\)/);
  // The player a details view opens follows the Watch Together, so it stays.
  const navigate = body(scene, "onNavigate");
  assert.match(navigate, /if n\.to = "details" and [^\n]*then leaveBehind\(m\.stack\.Peek\(\)\)/);
  assert.doesNotMatch(navigate, /n\.to = "player"[^\n]*leaveBehind/);
});

test("a failed sync poll waits as the lib backs off before the next", () => {
  assert.ok(calls(body(player, "onSync"), "m.tgRetryMs = togetherRetryMs(m.tgRetryMs, r.ok)"));
  assert.ok(calls(body(player, "onSyncTick"), "if m.syncWait and not m.syncBusy and m.tgSent.TotalMilliseconds() >= m.tgRetryMs then syncPoll()"));
});

// The live events carry watch_together, so a details page asks only as it
// opens, as it shows again and when one is heard; its 1 s timer keeps this
// TV's own held poll going and wakes nothing while the page is covered.
test("details ask about Watch Together by the live events, and tick only for this TV's own while shown", () => {
  assert.match(body(details, "togetherStart"), /m\.top\.observeFieldScoped\("visible", "togetherShown"\)\s+togetherPoll\(\)/);
  assert.match(body(details, "togetherHeard"), /m\.top\.visible and not togetherMine\(\) and liveNames\(m\.global\.live\.events, "watch_together"\)\s+togetherPoll\(\)/);
  assert.match(body(details, "togetherShown"), /togetherPace\(\)\s+if m\.top\.visible then togetherPoll\(\)/);
  assert.ok(calls(body(details, "togetherPace"), 'if m.top.visible and togetherMine() then m.tgTimer.control = "start" else m.tgTimer.control = "stop"'));
  for (const name of ["togetherTake", "togetherHeld", "togetherStart"]) assert.ok(calls(body(details, name), "togetherPace()"), name);
  const tick = body(details, "togetherTick");
  assert.ok(calls(tick, "if m.top.visible and togetherMine() then togetherPoll()"));
  assert.doesNotMatch(tick, /mod/);
  // Only togetherPace starts the timer.
  assert.equal(details.match(/m\.tgTimer\.control = "start"/g).length, 1);
});
