// What only the SceneGraph runtime runs: the launch, sign-in and link go
// through the load that asks Health when the server's answer can't be used,
// and the launch shows the mismatch it names. mismatch_test.brs checks what
// counts as a mismatch and what it says.
import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";

const read = (p) => readFileSync(new URL(p, import.meta.url), "utf8");
const body = (source, name) => new RegExp(`^(?:sub|function) ${name}\\(.*?^end (?:sub|function)`, "ms").exec(source)?.[0] ?? "";

test("the checked load asks the server in use for Health only when its answer can't be used", () => {
  const task = read("../components/tasks/ApiTask.brs");
  assert.match(body(task, "answer"), /r\.load = "checked"\s+result = loadChecked\(a\)/);
  const checked = body(task, "loadChecked");
  assert.match(checked, /if not mismatchAsks\(a\.reads, r\) then return r/);
  assert.match(checked, /loadProbe\(\{ base: m\.global\.server, trust: m\.global\.trust \}\)/);
  assert.match(checked, /mismatchFrom\(r, h, serverShown\(m\.global\.server\)\)/);
  assert.match(read("../components/tasks/ApiTask.xml"), /uri="pkg:\/components\/lib\/mismatch\.brs"/);
});

test("the launch, sign-in and link read through the checked load", () => {
  const scene = read("../components/MainScene.brs");
  assert.match(body(scene, "meAsk"), /netLoad\("checked", \{ op: "getMe", params: \{\}, query: \{\}, reads: "me" \}, "onMe"\)/);
  assert.match(body(scene, "init"), /meAsk\(\)/);
  assert.match(body(scene, "onRetry"), /meAsk\(\)/);
  assert.doesNotMatch(scene, /netCall\("getMe", \{\}, \{\}, invalid, "onMe"\)/);
  const signIn = read("../components/views/SignInView.brs");
  assert.match(body(signIn, "signIn"), /netLoad\("checked", \{ op: "signIn",.*reads: "signIn" \}, "onSignedIn"\)/);
  assert.match(body(signIn, "onMoved"), /netLoad\("checked", \{ op: "getMe", params: \{\}, query: \{\}, reads: "me" \}, "onMe"\)/);
  const link = read("../components/views/LinkView.brs");
  assert.match(body(link, "onPoll"), /netLoad\("checked", \{ op: "pollDeviceLink",.*reads: "link" \}, "onPolled"\)/);
  assert.match(body(link, "onPolled"), /outcome = enumLinkOutcomes\(\)\.mismatch\s+draw\(r\.message\)/);
});

test("a launch that met a mismatch shows it with Try again and Sign out, keeping the sign-in", () => {
  const scene = read("../components/MainScene.brs");
  const shown = body(scene, "cantReach");
  assert.match(shown, /if r\.code = enumAppErrors\(\)\.mismatch\s+d\.title = r\.title\s+d\.message = \[r\.detail\]/);
  assert.match(shown, /d\.buttons = \["Try again", "Sign out"\]/);
  assert.doesNotMatch(shown, /sessionClear|forgotten/);
  const onMe = body(scene, "onMe");
  assert.match(onMe, /else if apiSignedOut\(r\)\s+forgotten\(\)/);
  assert.match(onMe, /m\.unreached = r/);
  assert.match(onMe, /cantReach\(r\)/);
  assert.match(body(scene, "onLifted"), /cantReach\(m\.unreached\)/);
});

test("a signed-in launch asks the server's name only once Me answers", () => {
  const scene = read("../components/MainScene.brs");
  assert.match(body(scene, "init"), /if s\.server <> "" and s\.token = "" then brandRefresh\(\)/);
  assert.match(body(scene, "onMe"), /if r\.ok\n\s+keyFrom\(r\.data\)\n\s+brandRefresh\(\)/);
});

test("Back on the launch's dialog tries again, never leaving a bare scene", () => {
  const scene = read("../components/MainScene.brs");
  assert.match(body(scene, "cantReach"), /d\.observeFieldScoped\("wasClosed", "onRetry"\)/);
  // A button closes the dialog too; its wasClosed is not a second answer.
  assert.match(body(scene, "onRetry"), /d\.unobserveFieldScoped\("wasClosed"\)\n\s+d\.close = true\n\s+if event\.getField\(\) = "wasClosed" or event\.getData\(\) = 0\n\s+meAsk\(\)/);
});
