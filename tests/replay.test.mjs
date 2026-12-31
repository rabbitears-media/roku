// A server replays a batch only when its apiVersion, queueReplayVersion(),
// is a release it knows, so every queued request must have the shape it had
// in that release.
import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { brsValues } from "./brs-eval.mjs";
import { replayFingerprint } from "./replay-fingerprint.mjs";
import { specInfoVersion } from "./helpers.mjs";

const yaml = readFileSync(new URL("../openapi.yaml", import.meta.url), "utf8");
const specVersion = specInfoVersion(yaml)[1];
const app = brsValues({
  operations: "apiOperations()",
  queued: "queueOps()",
  replay: "queueReplayVersion()",
  fingerprint: "queueReplayFingerprint()",
});

// Every op the queue sends, by apiOperations(), and the batch that carries them.
function queuedOperations() {
  const operations = new Map(Object.entries(app.operations).map(([name, op]) => [name.toLowerCase(), op]));
  const names = [...Object.keys(app.queued), "replaySyncActions"];
  return names.map((name) => {
    const op = operations.get(name.toLowerCase());
    assert.ok(op, `apiOperations() has no ${name}`);
    return op;
  });
}

test("the queued requests have the shapes they had in queueReplayVersion()'s release", () => {
  assert.ok(Object.keys(app.queued).length >= 7, "found no ops in queueOps()");
  assert.equal(
    replayFingerprint(yaml, queuedOperations()),
    app.fingerprint,
    `A queued request changed shape since ${app.replay}, so a server of that release may not replay it: ` +
      `set queueReplayVersion() to the spec's "${specVersion}" and queueReplayFingerprint() to the actual hash.`,
  );
});

const parts = (v) => v.split(".").map(Number);

test("queueReplayVersion() is no newer than the spec's info.version", () => {
  const [a, b] = [parts(app.replay), parts(specVersion)];
  assert.equal(a.length, 3, `queueReplayVersion() is not major.minor.patch: ${app.replay}`);
  const cmp = a.map((n, i) => n - b[i]).find((d) => d !== 0) ?? 0;
  assert.ok(cmp <= 0, `queueReplayVersion() ${app.replay} is above the spec's ${specVersion}`);
});
