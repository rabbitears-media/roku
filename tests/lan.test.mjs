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
  for (const [file, name, from] of [["../components/tasks/transport.brs", "transfer", "g"], ["../components/tasks/ArtTask.brs", "artFetch", "m.global"]]) {
    const sub = body(read(file), name);
    assert.ok(sub.includes(`trustSetup(xfer, ${from}.trust)`), file);
    assert.ok(sub.includes(`${from}.token, ${from}.trust)`), file);
    assert.ok(!sub.includes("ca-bundle"), file);
    assert.ok(!sub.includes("Authorization"), file);
  }
});

test("every reply is judged by the server's Health before the request answers, and only the server's lock or sign out", () => {
  const transport = read("../components/tasks/transport.brs");
  const deliver = body(transport, "deliver");
  const judged = deliver.indexOf("reply = trustDeliver(req, ctx)");
  assert.ok(judged > 0, "trustDeliver judges the reply");
  for (const wire of ["base: g.server", "since: g.since", "token: g.token", "kept: keptTrust", "attempt: attempt", "health: healthProves", "rediscover: rediscover"]) {
    assert.ok(deliver.indexOf(wire) >= 0 && deliver.indexOf(wire) < judged, wire);
  }
  // Read once a task run; the certificate and proofs only when a reply is checked.
  const globals = body(transport, "taskGlobals");
  for (const wire of ["server: g.server", "trust: g.trust", "token: g.token", "serverId: g.serverId", "since: g.rediscovered.gen"]) assert.ok(globals.includes(wire), wire);
  assert.match(body(transport, "keptTrust"), /return \{ cert: m\.global\.serverCert, proofs: m\.global\.proofs \}/);
  assert.match(body(transport, "rediscover"), /if found\.found then m\.globals = invalid\s+return found\.found/, "a found server's new address is read before the request is sent again");
  assert.ok(deliver.indexOf("if ctx.asked then m.global.proofs = ctx.proofs") > judged, "a new verdict is shared with every later request");
  assert.ok(judged < deliver.indexOf("m.global.locked = true") && judged < deliver.indexOf("m.global.signedOut = true"), "only a reply trustDeliver takes locks or signs out");
  assert.match(body(transport, "healthProves"), /return trustSame\(trustHealth\(base, g\.trust, limitWaitMs\("discovered"\)\), g\.serverId\)/);
  const scene = read("../components/MainScene.brs");
  assert.match(body(scene, "init"), /proofs: \{\}/);
  const queue = read("../components/tasks/QueueTask.brs");
  assert.ok(body(queue, "work").includes('m.global.observeField("rediscovered", m.port)'));
  assert.match(body(queue, "handle"), /else if field = "rediscovered" and data\.found = true\s+schedule\(0\)/, "writes kept while the server was lost go once it is found");
  assert.match(body(scene, "onRediscover"), /if not trustRuns\(event\.getData\(\)\.since, m\.global\.rediscovered\.gen, m\.finding\) then return\s+m\.finding = true/);
  assert.ok(body(scene, "onFound").includes("m.finding = false"));
  assert.match(body(transport, "rediscover"), /if trustAsks\(since, found, CreateObject\("roDateTime"\)\.AsSeconds\(\)\)/, "a search that found nothing stands a while");
  assert.match(body(scene, "onFound"), /m\.global\.rediscovered = \{ gen: [^}]*, at: CreateObject\("roDateTime"\)\.AsSeconds\(\) \}/);
});

// Each read of a global from a task waits on the render thread; a port does not.
test("who is active is read again only once the run's port hears it change, and let go as the run ends", () => {
  const transport = read("../components/tasks/transport.brs");
  const slot = body(transport, "cacheSlot");
  const watched = slot.indexOf("m.global.observeFieldScoped(field, m.slotPort)");
  assert.ok(watched > 0 && watched < slot.indexOf("m.global.locked"), "watched before it is read");
  assert.match(slot, /m\.slotPort\.PeekMessage\(\) <> invalid/);
  assert.match(body(read("../components/tasks/ApiTask.brs"), "work"), /end try\s+cacheSlotEnd\(\)/);
  assert.ok(body(transport, "cacheSlotEnd").includes("m.global.unobserveFieldScoped(field)"));
});

// A task's transfers are reused, as each new one may cost a TLS handshake.
test("a transfer is reused only as set up for the token and mode in use, and never after a cancel", () => {
  const transport = read("../components/tasks/transport.brs");
  const transfer = body(transport, "transfer");
  assert.match(transfer, /xfer = g\.xfer\s+if xfer = invalid/, "one a task run");
  assert.match(transfer, /xfer\.SetRequest\("GET"\)/, "no method a last request set");
  assert.match(transfer, /xfer\.SetHeaders\(g\.headers\)/, "no header a last request added");
  assert.match(body(transport, "finish"), /xfer\.AsyncCancel\(\)\s+.*\s+taskGlobals\(\)\.xfer = invalid/, "a cancelled one's late reply never answers the next request");
  const art = body(read("../components/tasks/ArtTask.brs"), "work");
  assert.ok(art.includes('m.global.observeField("token", port)') && art.includes('m.global.observeField("trust", port)'));
  assert.match(art, /if t\.era = era then idle\.Push\(t\.xfer\)/, "one set up before a change is let go");
});

// Every request that found the server lost waits on the search.
test("a search for the lost server takes the first reply that proves it, and listens 2 seconds besides", () => {
  const work = body(read("../components/tasks/DiscoveryTask.brs"), "work");
  const loop = work.slice(work.indexOf("while true"), work.indexOf("end while"));
  assert.match(loop, /trustSame\(trustHealth\(base, enumTrustModes\(\)\.pin, limitWaitMs\("discovered"\)\), lost\)\s+socket\.Close\(\)\s+m\.top\.found = base\s+return/, "probed as it arrives");
  assert.match(loop, /listen = listen \+ probe\.TotalMilliseconds\(\)/, "a probe's own time is not listening");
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

// With the stock certificates uiServerImage never asks the loader, which
// would only list its folder and wait.
test("the artwork loader starts the first time a server is reached by its pin or on first use", () => {
  const scene = read("../components/MainScene.brs");
  const init = body(scene, "init");
  assert.ok(!init.includes("m.global.art.control"), "not at launch");
  assert.ok(init.indexOf('m.global.observeFieldScoped("trust", "onTrust")') > init.indexOf("art: CreateObject(\"roSGNode\", \"ArtTask\")"));
  assert.ok(init.indexOf('m.global.observeFieldScoped("trust", "onTrust")') < init.indexOf("m.global.trust = enumTrustModes().pin"), "a pinned server kept is one");
  assert.match(body(scene, "onTrust"), /if m\.global\.trust = enumTrustModes\(\)\.stock then return\s+m\.global\.unobserveFieldScoped\("trust"\)\s+m\.global\.art\.control = "run"/);
  assert.match(body(read("../components/common/ui.brs"), "uiServerImage"), /else if m\.global\.trust <> enumTrustModes\(\)\.stock\s+m\.global\.art\.want = /);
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
