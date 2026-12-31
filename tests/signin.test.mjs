// What only the SceneGraph runtime runs: the task's transfers and the
// views' flow. server_test.brs checks how a check chooses a base and which
// public addresses are asked; household_test.brs where a row moves the Roku.
import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";

const read = (p) => readFileSync(new URL(p, import.meta.url), "utf8");
const body = (source, name) => new RegExp(`^(?:sub|function) ${name}\\(.*?^end (?:sub|function)`, "ms").exec(source)?.[0] ?? "";
const task = read("../components/tasks/ApiTask.brs");
const view = read("../components/views/SignInView.brs");

// a is in text before the first b.
function before(text, a, b) {
  const i = text.search(a);
  const j = text.search(b);
  assert.ok(i >= 0 && j >= 0 && i < j, `${a} before ${b}`);
}

test("the address probe asks only for health and carries no token", () => {
  assert.match(body(task, "loadProbe"), /trustHealth\(/);
  const health = body(read("../components/lib/trust.brs"), "trustHealth");
  assert.match(health, /apiRequest\("getHealth"\)\.path/);
  assert.doesNotMatch(health, /token|Authorization|transfer\(|send\(|deliver\(/i);
  assert.match(read("../components/tasks/DiscoveryTask.brs"), /trustHealth\(base, enumTrustModes\(\)\.pin,/);
});

test("finding public addresses asks through the probe alone", () => {
  assert.match(body(task, "loadPublics"), /serverPublics\([^\n]*\bprobeHealth\)/);
  assert.match(body(task, "probeHealth"), /loadProbe\(/);
});

test("sign-in sends a credential only to a base its check chose", () => {
  assert.equal([...view.matchAll(/m\.base = (?!"")/g)].length, 1, "one place chooses the base");
  before(body(view, "choose"), /m\.base = base\b/, /sessionUse\(base,/);
  for (const name of ["signIn", "link"]) {
    const sub = body(view, name);
    before(sub, /if m\.base = ""/, /net(?:Call|Load)\(|m\.top\.navigate/);
    assert.match(sub, /check\("\w+"\)/, `${name} checks an unchosen address`);
  }
  assert.equal([...view.matchAll(/op: "signIn"|to: "LinkView"/g)].length, 2, "and nothing else sends one");
});

test("sign-in opens on the server chooser, then the code; the password form is the alternative", () => {
  assert.match(body(view, "init"), /chooser\(\)/);
  const choose = body(view, "choose");
  assert.match(choose, /m\.after <> "signin"/);
  assert.match(choose, /link\(\)/);
  assert.match(body(view, "onParams"), /m\.top\.params\.password = true then form\(\)/);
  assert.match(read("../components/views/SignInView.xml"), /<field id="params"[^>]*onChange="onParams"/);
  const link = read("../components/views/LinkView.brs");
  assert.match(link, /"password", "Sign in with a password instead"/);
  assert.match(body(link, "onKeyEvent"), /m\.top\.navigate = \{ to: "SignInView", password: true \}/);
});

test("picking a household row moves the Roku as householdMove says, with no Continue", () => {
  assert.doesNotMatch(body(view, "homes"), /confirm|Continue/);
  const select = body(view, "onSelect");
  assert.match(select, /householdMove\(m\.homes,/);
  assert.match(select, /netCall\("moveDevice"/);
});

test("a launch signed in to a server found here before asks the network nothing until sign-in opens", () => {
  const scene = read("../components/MainScene.brs");
  assert.match(body(scene, "init"), /if s\.token = "" or not s\.discovered then discover\(\)/);
  assert.match(body(scene, "root"), /if name = "SignInView" then discover\(\)/);
  assert.match(body(scene, "discover"), /if m\.discovery <> invalid then return\n\s+m\.discovery = CreateObject\("roSGNode", "DiscoveryTask"\)/);
  assert.equal(scene.match(/"DiscoveryTask"/g).length, 2, "discover and the rediscovery search");
});

test("Search again runs one search at a time and redraws through onServers alone", () => {
  assert.match(view, /else if id = "again"\n\s+if m\.search <> invalid and m\.search\.state = "run" then return\n\s+m\.search = CreateObject\("roSGNode", "DiscoveryTask"\)/);
  assert.doesNotMatch(body(view, "onSearch"), /chooser\(/);
  assert.match(body(view, "onServers"), /chooser\(true\)/);
});

test("Sign in sends one request at a time and says so until it is answered", () => {
  const sub = body(view, "signIn");
  assert.match(sub, /^sub signIn\(\)\n\s+if m\.signingIn then return\n/);
  before(sub, /m\.signingIn = true\n\s+form\(\)/, /netLoad\("checked", \{ op: "signIn"/);
  assert.match(body(view, "form"), /else if m\.signingIn\n\s+uiLabel\(m\.top, "Signing in…", 26, false, "dim", 192, 790, 820\)/);
  assert.match(body(view, "onSignedIn"), /^sub onSignedIn\(event as object\)\n\s+m\.signingIn = false\n/);
  assert.match(body(view, "onSignedIn"), /kept = sessionSignedIn\([^\n]*\n\s+' [^\n]*\n\s+m\.signingIn = kept = "checking"\n/);
  assert.match(body(view, "onTrusted"), /^sub onTrusted\(event as object\)\n\s+m\.signingIn = false\n/);
});

test("the password is sent as typed; only the server and email are trimmed", () => {
  const keyboard = body(view, "onKeyboard");
  assert.match(keyboard, /if m\.editing = "password" then m\.values\.password = d\.text else m\.values\[m\.editing\] = d\.text\.Trim\(\)/);
});

test("the code's polls wait longer through failures in a row, as linkPollSeconds says", () => {
  const link = read("../components/views/LinkView.brs");
  const polled = body(link, "onPolled");
  assert.match(polled, /if r\.ok then m\.failures = 0 else m\.failures = m\.failures \+ 1\n\s+wait = linkPollSeconds\(m\.failures\)/);
  assert.match(polled, /m\.poll\.duration = wait\n\s+m\.poll\.control = "start"/);
  assert.match(body(link, "onCreated"), /m\.failures = 0\n\s+m\.poll\.duration = linkPollSeconds\(0\)\n\s+m\.poll\.control = "start"/);
});

test("a code no longer waiting dims its QR, as Apple", () => {
  const draw = body(read("../components/views/LinkView.brs"), "draw");
  assert.match(draw, /if status <> "" then qr\.opacity = 0\.2\n\s+if status = "" then status = "Waiting for approval/);
});
