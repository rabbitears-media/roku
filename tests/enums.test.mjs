// specEnum relies on the layout the spec's linter fixes: schemas at four
// spaces of indent, each enum inline or as a list under it.
import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { brsValues } from "./brs-eval.mjs";

const yaml = readFileSync(new URL("../openapi.yaml", import.meta.url), "utf8");

// The first enum in the schema name's block.
function specEnum(name) {
  const lines = yaml.split("\n");
  const start = lines.indexOf(`    ${name}:`);
  assert.ok(start >= 0, `no schema ${name}`);
  for (let i = start + 1; i < lines.length && !/^ {0,4}\S/.test(lines[i]); i++) {
    const inline = /\benum: \[([^\]]*)\]/.exec(lines[i]);
    if (inline) return inline[1].split(",").map((v) => v.trim());
    if (/^\s+enum:\s*$/.test(lines[i])) {
      const values = [];
      for (let j = i + 1; /^\s+- /.test(lines[j]); j++) values.push(lines[j].trim().slice(2));
      return values;
    }
  }
  assert.fail(`no enum in ${name}`);
}

const app = brsValues({
  kinds: "enumKinds()",
  requestStatuses: "enumRequestStatuses()",
  libraries: "enumLibraries()",
  verdicts: "enumVerdicts()",
  progress: "enumProgress()",
  readiness: "enumReadiness()",
  together: "enumTogether()",
  onAir: "enumOnAir()",
  accounts: "enumAccounts()",
  errors: "enumErrors()",
  appErrors: "enumAppErrors()",
  sentStatuses: `[togetherStatus(false, "paused", false, 0, 0), togetherStatus(true, "paused", false, 0, 0), togetherStatus(true, "playing", false, 0, 0)]`,
  tabs: `[libraryTabView("tv"), libraryTabView("movies"), libraryTabView("music"), libraryTabView("youtube")]`,
});

const subset = (values, spec) => values.filter((v) => !spec.includes(v));

test("each spec enum function holds only its schema's values", () => {
  for (const [key, schema] of [
    ["kinds", "FavoriteKind"],
    ["requestStatuses", "MediaRequestStatus"],
    ["libraries", "LibraryKind"],
    ["verdicts", "Verdict"],
    ["progress", "ContainerProgressStatus"],
    ["readiness", "WatchTogetherHoldStatus"],
    ["together", "WatchTogetherStatus"],
    ["onAir", "StationStatus"],
    ["accounts", "AccountKind"],
    ["errors", "Error"],
  ]) {
    const values = Object.values(app[key]);
    assert.ok(values.length > 0, `${key} is empty`);
    assert.deepEqual(subset(values, specEnum(schema)), [], `${key} against ${schema}`);
  }
});

test("the app's own error codes are never the server's", () => {
  const codes = Object.values(app.appErrors);
  assert.deepEqual(codes.sort(), ["http", "mismatch", "network", "trust", "unsupported"]);
  const server = specEnum("Error");
  assert.ok(server.includes("bad_request"), "found no Error codes");
  assert.deepEqual(codes.filter((c) => server.includes(c)), []);
});

test("the values the app sends are ones the spec allows", () => {
  assert.deepEqual(app.sentStatuses.sort(), ["buffering", "ready", "starting"]);
  assert.deepEqual(subset(app.sentStatuses, specEnum("WatchTogetherReadinessInput")), [], "reportWatchTogetherReadiness status");
  const items = specEnum("ItemKind");
  const libraries = specEnum("LibraryKind");
  for (const tab of app.tabs) {
    // GridView lists items of its kind; MediaView sends its library kind.
    const allowed = tab.view === "GridView" ? items : libraries;
    assert.ok(allowed.includes(tab.kind), `${tab.view} kind ${tab.kind}`);
  }
});
