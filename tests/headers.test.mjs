// Where the client headers are sent; what they carry is tested in
// tests/api_test.brs, tests/trust_test.brs and tests/localcheck_test.brs.
import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";

const read = (p) => readFileSync(new URL(p, import.meta.url), "utf8");
const body = (source, name) => new RegExp(`^(?:sub|function) ${name}\\(.*?^end (?:sub|function)`, "ms").exec(source)?.[0] ?? "";
const client = 'CreateObject("roAppInfo"), CreateObject("roDeviceInfo")';

test("every API call and every artwork download carries them", () => {
  for (const [file, name, from] of [["../components/tasks/transport.brs", "transfer", "g"], ["../components/tasks/ArtTask.brs", "artFetch", "m.global"]]) {
    const sub = body(read(file), name);
    assert.ok(sub.includes(`trustHeaders(${client}, ${from}.token, ${from}.trust)`), file);
    assert.ok(/AddHeader\(|SetHeaders\(g\.headers\)/.test(sub), file);
  }
});

test("posters carry them too, through the scene's agent", () => {
  const use = body(read("../components/common/session.brs"), "sessionUse");
  assert.ok(use.includes(`apiClientHeaders(${client})`));
  assert.ok(use.includes("agent.SetHeaders(headers)"));
});

test("streams carry them through an agent of their own", () => {
  const agent = body(read("../components/lib/localcheck.brs"), "homeStreamAgent");
  assert.ok(agent.includes('CreateObject("roHttpAgent")'));
  assert.ok(agent.includes(`homeStreamSetup(agent, ${client})`));
  assert.ok(read("../components/views/PlayerView.brs").includes("m.video.setHttpAgent(homeStreamAgent())"));
  assert.ok(read("../components/MusicPlayer.brs").includes("m.audio.setHttpAgent(homeStreamAgent())"));
});

test("the version sent is the one error reports name", () => {
  assert.ok(read("../components/MainScene.brs").includes('reportBody(CreateObject("roAppInfo").GetVersion()'));
});
