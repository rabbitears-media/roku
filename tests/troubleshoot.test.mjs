// What only the SceneGraph runtime runs: the scene, the view's calls and
// the session. troubleshoot_test.brs and profile_test.brs check the pages'
// rows, the report sent, and when Reset tells the server.
import { test } from "node:test";
import assert from "node:assert/strict";
import { mkdirSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { brsValues } from "./brs-eval.mjs";
import { body, read, before } from "./helpers.mjs";

const view = read("../components/views/TroubleshootingView.brs");
const session = read("../components/common/session.brs");

test("the scene keeps each error it reports, and a reset forgets them", () => {
  const scene = read("../components/MainScene.brs");
  assert.match(body(scene, "onClientError"), /m\.global\.recentErrors = troubleKeep\(m\.global\.recentErrors,/);
  before(body(scene, "onClientError"), /if not reportFresh\(m\.reported, e\) then return/, /netCall\("reportClientErrors"/);
  assert.match(body(scene, "init"), /m\.reported = \{\}/);
  assert.match(body(session, "sessionReset"), /m\.global\.recentErrors = \[\]/);
});

test("Send to server log sends troubleBody through reportClientErrors", () => {
  const send = body(view, "send");
  before(send, /troubleBody\(/, /netCall\("reportClientErrors"/);
});

test("a danger drops the queued writes before it clears or resets", () => {
  const confirmed = body(view, "onConfirmed");
  before(confirmed, /m\.global\.queue\.command = \{ op: "drop" \}/, /\breset\(\)|clearCache\(\)/);
  assert.match(confirmed, /\breset\(\)/);
  assert.match(confirmed, /clearCache\(\)/);
});

test("Reset tells the server as troubleSignsOut says, and forgets the device either way", () => {
  const reset = body(view, "reset");
  assert.match(reset, /troubleSignsOut\(m\.online\)/);
  assert.match(reset, /netCall\("signOut", [^\n]*"onResetSignedOut"\)/);
  assert.match(reset, /^\s+onResetSignedOut\(\)$/m);
  before(body(view, "onResetSignedOut"), /sessionReset\(\)/, /navigate = \{ to: "SignInView" \}/);
  const forget = body(session, "sessionReset");
  assert.match(forget, /\.Delete\(registrySection\(\)\)/);
  assert.match(forget, /DeleteFile\(trustFile\(\)\)/);
});

test("Clear cached data keeps the sign-in and reads Me and Home again", () => {
  const clear = body(view, "clearCache");
  before(clear, /sectionsForget\(\)/, /netLoad\("cacheClear", \{\}, "onCleared"\)/);
  assert.match(body(view, "onCleared"), /netCall\("getMe", \{\}, \{\}, invalid, "onMe"\)/, "Me once the files are gone");
  assert.doesNotMatch(clear, /sessionClear|sessionReset|signOut/);
  before(body(view, "onMe"), /m\.global\.me = r\.data/, /navigate = \{ to: "TabsView" \}/);
});

test("the render thread neither lists, measures nor deletes the kept files", () => {
  const files = /ListDir\(|\.Stat\(|cacheClear\(|cacheSize\(/;
  assert.doesNotMatch(view, files);
  assert.doesNotMatch(session, files);
  assert.match(body(view, "init"), /m\.library = invalid[\s\S]*?netLoad\("cacheSize", \{\}, "onMeasured"\)/, "Measuring until it answers");
  assert.match(body(session, "sessionClear"), /netLoad\("cacheClear", \{\}, "onSessionCleared"\)/);
  const task = read("../components/tasks/ApiTask.brs");
  assert.match(body(task, "loadCacheClear"), /cacheClear\("cachefs:\/"\)\n\s+cacheClear\(artDir\(\)\)\n\s+m\.global\.art\.forget = true/);
  // A clear runs to its end, past the view that asked: netDropAll stops only reads.
  assert.match(read("../components/lib/api.brs"), /cacheClear: "write"/);
  const art = read("../components/tasks/ArtTask.brs");
  assert.match(art, /m\.top\.observeField\("forget", port\)/);
  assert.match(art, /msg\.getField\(\) = "forget"\n\s+artForget\(s, artExists\)/);
});

test("the server's last version is kept with its name, shown when it doesn't answer, and never another server's", () => {
  const root = new URL("..", import.meta.url).pathname;
  mkdirSync(join(root, "build/tests"), { recursive: true });
  // brs has no registry and no HTTP agent: the keys are held in m.kept, and
  // sessionUse leaves out the headers it sets after the server's facts.
  writeFileSync(
    join(root, "build/tests/session-version-stub.brs"),
    `${["sessionRead", "sessionStore", "sessionVersion", "sessionMove"].map((n) => body(session, n)).join("\n\n")}

${["registryFlag", "registryWriteFlag"].map((n) => body(read("../source/registry.brs"), n)).join("\n\n")}

${body(session, "sessionUse").replace(/\n\s+agent = [\s\S]*$/, "\nend sub")}

function registryOpen() as object
    return { Read: function(key as string) as string
        kept = GetGlobalAA().kept
        if kept[key] = invalid then return ""
        return kept[key]
    end function, Write: function(key as string, value as string) as void
        GetGlobalAA().kept[key] = value
        GetGlobalAA().writes = GetGlobalAA().writes + 1
    end function, Delete: function(key as string) as void
        GetGlobalAA().kept.Delete(key)
    end function, Flush: function() as void
    end function }
end function

' The registry of a launch signed in to server a at version 0.60.0.
sub launched(serverId as string)
    m.writes = 0
    m.kept = { server: "https://a.example.com", serverName: "Den", serverVersion: "0.60.0", token: "t", serverId: serverId }
    s = sessionRead()
    m.global = { server: s.server, serverName: s.serverName, serverVersion: s.serverVersion, token: s.token, serverId: s.serverId, serverCert: s.serverCert, discovered: false, trust: "", hint: s.server, health: {} }
end sub

function facts() as object
    return { shown: m.global.serverVersion, kept: m.kept.serverVersion, health: m.global.health.Count(), writes: m.writes }
end function

function offline() as object
    launched("")
    return facts()
end function

function answered(version as dynamic, serverId = "" as string, movedTo = "" as string) as object
    launched(serverId)
    if movedTo <> "" then sessionMove(movedTo, "pin")
    sessionVersion(version)
    return facts()
end function

' Another server chosen at sign-in, then signed in to.
function another(version as dynamic) as object
    launched(uid(1))
    sessionUse("https://b.example.com", "")
    unasked = facts()
    sessionVersion(version)
    chosen = facts()
    sessionStore()
    return { unasked: unasked, chosen: chosen, signedIn: facts() }
end function
`,
  );
  const v = brsValues(
    {
      offline: "offline()",
      same: 'answered("0.60.0")',
      newer: 'answered("0.63.0")',
      unread: "answered(7)",
      absent: "answered(invalid)",
      onLan: 'answered("0.63.0", uid(1), "https://10.0.0.2:8477")',
      another: 'another("0.58.0")',
      silent: "another(invalid)",
    },
    ["tests/assert.brs", "build/tests/session-version-stub.brs"],
  );
  const old = { shown: "0.60.0", kept: "0.60.0", health: 0, writes: 0 };
  assert.deepEqual(v.offline, old);
  assert.deepEqual(v.same, old, "written only when it changes");
  assert.deepEqual(v.newer, { shown: "0.63.0", kept: "0.63.0", health: 0, writes: 1 }, "and never the Health features are gated on");
  assert.deepEqual(v.unread, old);
  assert.deepEqual(v.absent, old);
  assert.deepEqual(v.onLan, v.newer, "the same server at another address");
  assert.equal(v.another.unasked.shown, "");
  assert.deepEqual([v.another.chosen.shown, v.another.chosen.kept], ["0.58.0", "0.60.0"], "kept for the server stored until this one is");
  assert.deepEqual([v.another.signedIn.shown, v.another.signedIn.kept], ["0.58.0", "0.58.0"]);
  assert.deepEqual([v.silent.signedIn.shown, v.silent.signedIn.kept], ["", ""]);
});

test("every Health the app reads for the server in use keeps its version, which the page shows", () => {
  assert.match(body(view, "onHealth"), /if r\.ok and Type\(r\.data\) = "roAssociativeArray" then sessionVersion\(r\.data\.version\)/);
  assert.match(body(view, "draw"), /serverVersion: m\.global\.serverVersion\b/);
  const brand = body(read("../components/lib/brand.brs"), "onBrandHealth");
  before(brand, /m\.brandAsked <> m\.global\.server/, /sessionVersion\(r\.data\.version\)/);
  before(brand, /sessionVersion\(/, /name = r\.data\.serverName/);
  before(body(read("../components/views/SignInView.brs"), "choose"), /sessionUse\(base, ""\)/, /sessionVersion\(m\.version\)/);
  assert.match(body(read("../components/MainScene.brs"), "init"), /m\.global\.serverVersion = s\.serverVersion/);
});
