// What only the SceneGraph runtime runs: the scene, the view's calls and
// the session. troubleshoot_test.brs and profile_test.brs check the pages'
// rows, the report sent, and when Reset tells the server.
import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";

const read = (p) => readFileSync(new URL(p, import.meta.url), "utf8");
const body = (source, name) => new RegExp(`^(?:sub|function) ${name}\\(.*?^end (?:sub|function)`, "ms").exec(source)?.[0] ?? "";
const view = read("../components/views/TroubleshootingView.brs");
const session = read("../components/common/session.brs");

// a is in text before the first b.
function before(text, a, b) {
  const i = text.search(a);
  const j = text.search(b);
  assert.ok(i >= 0 && j >= 0 && i < j, `${a} before ${b}`);
}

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
