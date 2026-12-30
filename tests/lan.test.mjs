// The wiring of a server trusted by its certificate: where the token may
// go, what triggers rediscovery, and how artwork and media reach it. The
// rules themselves are tested in tests/trust_test.brs and tests/localcheck_test.brs.
import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync, readdirSync } from "node:fs";

const read = (p) => readFileSync(new URL(p, import.meta.url), "utf8");
const body = (source, name) => new RegExp(`^(?:sub|function) ${name}\\(.*?^end (?:sub|function)`, "ms").exec(source)?.[0] ?? "";
const brs = (dir) => readdirSync(new URL(dir, import.meta.url)).filter((f) => f.endsWith(".brs")).map((f) => [dir + f, read(dir + f)]);

test("every token-carrying transfer is set up and headed for the server's mode", () => {
  for (const [file, name] of [["../components/tasks/transport.brs", "transfer"], ["../components/tasks/ArtTask.brs", "artFetch"]]) {
    const sub = body(read(file), name);
    assert.ok(sub.includes("trustSetup(xfer, m.global.trust)"), file);
    assert.ok(sub.includes("m.global.token, m.global.trust)"), file);
    assert.ok(!sub.includes("ca-bundle"), file);
    assert.ok(!sub.includes("Authorization"), file);
  }
});

test("every reply is judged by the server's Health before the request answers, and only the server's lock or sign out", () => {
  const transport = read("../components/tasks/transport.brs");
  const deliver = body(transport, "deliver");
  const judged = deliver.indexOf("reply = trustDeliver(req, ctx)");
  assert.ok(judged > 0, "trustDeliver judges the reply");
  for (const wire of ["base: m.global.server", "since: m.global.rediscovered.gen", "cert: m.global.serverCert", "token: m.global.token", "proofs: m.global.proofs", "attempt: attempt", "health: healthProves", "rediscover: rediscover"]) {
    assert.ok(deliver.indexOf(wire) >= 0 && deliver.indexOf(wire) < judged, wire);
  }
  assert.ok(deliver.indexOf("if ctx.asked then m.global.proofs = ctx.proofs") > judged, "a new verdict is shared with every later request");
  assert.ok(judged < deliver.indexOf("m.global.locked = true") && judged < deliver.indexOf("m.global.signedOut = true"), "only a reply trustDeliver takes locks or signs out");
  assert.match(body(transport, "healthProves"), /return trustSame\(trustHealth\(base, m\.global\.trust, limitWaitMs\("discovered"\)\), m\.global\.serverId\)/);
  const scene = read("../components/MainScene.brs");
  assert.match(body(scene, "init"), /proofs: \{\}/);
  const queue = read("../components/tasks/QueueTask.brs");
  assert.ok(body(queue, "work").includes('m.global.observeField("rediscovered", m.port)'));
  assert.match(body(queue, "handle"), /else if field = "rediscovered" and data\.found = true\s+schedule\(0\)/, "writes kept while the server was lost go once it is found");
  assert.match(body(scene, "onRediscover"), /if not trustRuns\(event\.getData\(\)\.since, m\.global\.rediscovered\.gen, m\.finding\) then return\s+m\.finding = true/);
  assert.ok(body(scene, "onFound").includes("m.finding = false"));
});

// Wait(0) waits forever, so a deadline's time left is read once and checked
// before the wait it bounds.
test("no wait reads the clock again for its timeout", () => {
  for (const [file, text] of brs("../components/tasks/")) {
    assert.doesNotMatch(text, /Wait\([^,]*TotalMilliseconds\(\)/, file);
  }
});

test("the certificate file is written from the registry before the scene sends anything", () => {
  const main = read("../source/main.brs");
  const file = /function trustFile\(\) as string\s+return ("[^"]+")/.exec(read("../components/lib/trust.brs"))?.[1];
  assert.ok(file);
  const write = main.indexOf(`WriteAsciiFile(${file}, cert)`);
  assert.ok(write >= 0 && write < main.indexOf("CreateScene"));
});

test("server artwork goes through uiServerImage, never straight to a Poster", () => {
  assert.ok(body(read("../components/common/ui.brs"), "uiArtPoster").includes("uiServerImage(p, url)"));
  for (const [file, text] of [...brs("../components/views/"), ...brs("../components/widgets/"), ...brs("../components/common/")]) {
    assert.doesNotMatch(text, /\.uri = (m\.global\.server|uiArtUrl|uiServerArt|uiPersonArtUrl)/, file);
  }
});

test("media and subtitles are reached through the media base, never the token-carrying one", () => {
  for (const file of ["../components/views/PlayerView.brs", "../components/MusicPlayer.brs"]) {
    const text = read(file);
    assert.doesNotMatch(text, /m\.global\.server \+ (stream\.streamUrl|s\.url|c\.url)/, file);
    assert.doesNotMatch(text, /homeStreamBase\(m\.global\.server, m\.global\.home\)/, file);
  }
});

test("sign-in keeps nothing until the lib's trust rules allow it", () => {
  const session = read("../components/common/session.brs");
  const signedIn = body(session, "sessionSignedIn");
  assert.ok(signedIn.includes("trustChecks(key, m.global.trust, base)"));
  assert.ok(signedIn.search(/netLoad\("trust"/) < signedIn.search(/sessionSave/));
  assert.match(signedIn, /if not trustKeepsUnchecked\(m\.global\.trust\) then return "refused"\s+sessionKeep/);
  assert.ok(body(session, "sessionTrusted").includes("if not trustKeepsUnchecked(m.global.trust) then return false"));
  const trust = body(read("../components/tasks/ApiTask.brs"), "loadTrust");
  assert.ok(trust.indexOf("WriteAsciiFile(trustFile(), a.key.certificate)") < trust.indexOf("trust: enumTrustModes().pin"));
  assert.match(trust, /loadProbe\(\{ base: a\.base, trust: enumTrustModes\(\)\.pin \}\)\s+if trustSame\(r, a\.key\.serverId\)/);
});
