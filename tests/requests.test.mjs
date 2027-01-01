// Requests' wiring: what the scene follows, what the profile menu offers, and
// what a screen does with a late answer; bsc checks none of these names.
import { test } from "node:test";
import assert from "node:assert/strict";
import { mkdirSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { brsValues } from "./brs-eval.mjs";
import { body, readRoot } from "./helpers.mjs";

const root = new URL("..", import.meta.url).pathname;
const scene = readRoot("components/MainScene.brs");
const tabs = readRoot("components/views/TabsView.brs");
const requests = readRoot("components/views/RequestsView.brs");
const title = readRoot("components/views/RequestTitleView.brs");

const stub = (name, text) => {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  writeFileSync(join(root, "build/tests", name), text);
  return `build/tests/${name}`;
};

test("the poll follows request events only while a Requests screen is open, and asks again only as that changes", () => {
  assert.match(body(scene, "follow"), /liveQuery\(m\.live\.cursor, m\.global\.requestScreens > 0\)/);
  const file = stub(
    "requests-scene-stub.brs",
    `${body(scene, "onRequestScreens")}

sub follow()
    m.asked = m.asked + 1
end sub

function screens(counts as object) as object
    m.global = { requestScreens: 0 }
    m.followsRequests = false
    m.asked = 0
    out = []
    for each n in counts
        m.global.requestScreens = n
        onRequestScreens()
        out.Push(m.asked)
    end for
    return out
end function
`,
  );
  const v = brsValues({ asked: "screens([1, 2, 3, 2, 1, 0, 0, 1])" }, [file]);
  assert.deepEqual(v.asked, [1, 1, 1, 1, 1, 2, 2, 3], "the first screen opening and the last closing");
});

test("a server that says requests are off has Me read again as the screen leaves", () => {
  assert.match(body(scene, "onNavigate"), /n\.requestsOff = true then netCall\("getMe", \{\}, \{\}, invalid, "onPreferences"\)/);
  assert.match(readRoot("components/common/requests.brs"), /m\.top\.navigate = \{ to: "back", requestsOff: off \}/);
});

test("every Requests screen counts itself, follows Me, events and being uncovered, and lets all of it go as it closes", () => {
  for (const [name, source] of [["RequestsView", requests], ["RequestTitleView", title]]) {
    assert.match(body(source, "init"), /m\.global\.requestScreens = m\.global\.requestScreens \+ 1/, name);
    assert.match(body(source, "close"), /m\.global\.requestScreens = m\.global\.requestScreens - 1/, name);
    for (const field of ["me", "live", "shownVersion"]) {
      assert.match(body(source, "init"), new RegExp(`m\\.global\\.observeFieldScoped\\("${field}"`), `${name} observes ${field}`);
      assert.match(body(source, "close"), new RegExp(`m\\.global\\.unobserveFieldScoped\\("${field}"\\)`), `${name} lets ${field} go`);
    }
  }
  const shared = readRoot("components/common/requests.brs");
  assert.match(body(shared, "onMe"), /not requestsMe\(m\.global\.me\) then requestsLeave/);
  assert.match(body(shared, "onLive"), /requestsHeard\(event\.getData\(\)\.events\) then owe\(/);
});

test("Requests joins the profile menu only for a profile that has them, on a server that takes a withdrawal", () => {
  const file = stub(
    "requests-menu-stub.brs",
    `function labelsFor(me as object, features as object) as object
    m.global = { me: me, health: { features: features } }
    return profileLabels()
end function

function chosen() as object
    m.menu = { options: [{ label: "Switch profile" }, { label: "Settings" }, { label: "Requests" }, { label: "Sign out" }] }
    m.top = { removeChild: sink, navigate: invalid }
    m.requestsShown = false
    onProfileChosen({ getData: third })
    return { navigate: m.top.navigate, shown: m.requestsShown, closed: m.menu = invalid }
end function

sub sink(_child as dynamic)
end sub

function third() as integer
    return 2
end function
`,
  );
  const v = brsValues(
    {
      on: 'labelsFor({ requests: true }, ["request-withdraw"])',
      off: 'labelsFor({ requests: false }, ["request-withdraw"])',
      old: 'labelsFor({ requests: true }, [])',
      chosen: "chosen()",
    },
    ["components/views/TabsView.brs", file],
  );
  assert.deepEqual(v.on, ["Switch profile", "Settings", "Requests", "Sign out"]);
  assert.deepEqual(v.off, ["Switch profile", "Settings", "Sign out"]);
  assert.deepEqual(v.old, ["Switch profile", "Settings", "Sign out"], "a server before request-withdraw");
  assert.deepEqual(v.chosen, { navigate: { to: "details", view: "RequestsView" }, shown: true, closed: true });
  assert.match(body(tabs, "onFocus"), /if m\.requestsShown[\s\S]*?openProfile\(at\)/, "Back lands on Requests in the menu");
});

test("a search answer for a query no longer in the box is never drawn", () => {
  const file = stub(
    "requests-found-stub.brs",
    `${body(requests, "onFound")}

sub showSections(sections as object, text as string, key as string)
    m.drawn.Push({ rows: sections.Count(), text: text })
end sub

sub requestsLeave(_off as boolean)
    m.left = true
end sub

sub requestsReport(_context as string, _bad as integer)
end sub

function late(asked as string, now as string, r as object) as object
    m.drawn = []
    m.left = false
    m.query = now
    m.asked = asked
    m.answer = r
    onFound({ getRoSGNode: askedNode, getData: answerData })
    return { drawn: m.drawn, left: m.left }
end function

function askedNode() as object
    return { request: { query: { q: GetGlobalAA().asked } } }
end function

function answerData() as object
    return GetGlobalAA().answer
end function
`,
  );
  const call = (asked, now, r) => `late("${asked}", "${now}", ${r})`;
  const found = `apiResult(200, FormatJson({ titles: [{ kind: "movie", tmdbId: 1, title: "Sea" }], page: 1, pages: 1 }))`;
  const down = `apiResult(503, FormatJson({ code: "upstream_unavailable", message: "TMDB is down." }))`;
  const off = `apiResult(403, FormatJson({ code: "requests_off", message: "Off." }))`;
  const v = brsValues(
    {
      current: call("seas", "seas", found),
      older: call("sea", "seas", found),
      cleared: call("sea", "", found),
      down: call("seas", "seas", down),
      staleDown: call("sea", "seas", down),
      off: call("seas", "seas", off),
    },
    [file],
  );
  assert.deepEqual(v.current, { drawn: [{ rows: 1, text: "" }], left: false });
  assert.deepEqual(v.older, { drawn: [], left: false }, "a slower answer for an older query");
  assert.deepEqual(v.cleared, { drawn: [], left: false }, "an answer after the box was cleared");
  assert.deepEqual(v.down, { drawn: [{ rows: 0, text: "Search is unavailable right now. Try again in a moment." }], left: false });
  assert.deepEqual(v.staleDown, { drawn: [], left: false }, "a late failure clears nothing");
  assert.deepEqual(v.off, { drawn: [], left: true }, "requests off leaves the screen");
});

test("Request is sent once: each write ignores a press while one is on its way", () => {
  for (const name of ["sendTitle", "sendSeasons", "sendParts"]) {
    assert.match(body(title, name), /if m\.sending( or [^\n]*)? then return/, name);
    assert.match(body(title, name), /m\.sending = true/, name);
  }
  for (const name of ["onSent", "onPartSent"]) assert.match(body(title, name), /m\.sending = false/, name);
});

test("a title's write is sent now, never queued, and a withdrawal asks for withdraw=true", () => {
  assert.match(requests, /netCall\("deleteRequest", \{ requestId: e\.id \}, \{ withdraw: true \}/);
  assert.doesNotMatch(requests + title, /netLoad\(|netDraw\(|netDrawCall\(/, "nothing of Requests is kept");
  assert.match(title, /netCall\("createRequest"/);
});
