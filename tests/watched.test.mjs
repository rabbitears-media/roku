import { test } from "node:test";
import assert from "node:assert/strict";
import { existsSync, readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { spawnSync } from "node:child_process";
import { mkdtempSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { brsValues } from "./brs-eval.mjs";

const root = new URL("..", import.meta.url).pathname;
const body = (source, name) => new RegExp(`^(?:sub|function) ${name}\\(.*?^end (?:sub|function)`, "ms").exec(source)?.[0] ?? "";
const sources = ["components/views", "components/widgets", "components/common"].flatMap((d) =>
  readdirSync(join(root, d))
    .filter((f) => f.endsWith(".brs"))
    .map((f) => [`${d}/${f}`, readFileSync(join(root, d, f), "utf8")]),
);

test("no screen draws a count badge or a container's resume bar", () => {
  for (const [file, source] of sources) {
    assert.doesNotMatch(source, /uiBadge|libraryBadge|\+ " new"/, file);
    assert.doesNotMatch(source, /libraryNextEpisodeFraction/, file);
  }
  const details = readFileSync(join(root, "components/views/DetailsView.brs"), "utf8");
  assert.doesNotMatch(body(details, "drawShow"), /uiProgress/, "a show's poster and its season tiles carry no bar");
});

test("the watched controls are icon-only dots, never text or a check", () => {
  for (const [file, source] of sources.filter(([file]) => !file.endsWith("watched.brs"))) {
    assert.doesNotMatch(source, /uiButton\([^)]*"watched"/, file);
    assert.doesNotMatch(source, /Mark (all )?(un)?watched"/, file);
    if (file.endsWith("EpisodeItem.brs")) assert.doesNotMatch(source, /check\.png/, file);
  }
  for (const view of ["DetailsView", "SeasonView", "VideoView", "ChannelView"])
    assert.match(readFileSync(join(root, `components/views/${view}.brs`), "utf8"), /watchedControl\(/, view);
});

test("every watch step's icon is drawn", (t) => {
  const out = mkdtempSync(join(tmpdir(), "images-"));
  t.after(() => rmSync(out, { recursive: true, force: true }));
  const run = spawnSync("node", [join(root, "scripts/lucide.mjs"), out], { encoding: "utf8" });
  assert.equal(run.status, 0, run.stderr);
  const steps = Array.from({ length: 21 }, (_, i) => i * 5);
  const icons = brsValues(Object.fromEntries(steps.map((s) => [`s${s}`, `formatWatchIcon(${s})`])));
  assert.equal(new Set(Object.values(icons)).size, 21, "a distinct icon for each step");
  for (const [step, name] of Object.entries(icons)) assert.ok(existsSync(join(out, name)), `${step}: ${name}`);
});

const together = readFileSync(join(root, "components/common/together.brs"), "utf8");

// The rows of Watch together in More are togetherMenuRows', in together_test.
test("a details row is Play, Watched, Favorite, More, with the rest in More's menu", () => {
  const row = body(together, "togetherRow");
  assert.match(row, /for each b in after[\s\S]*togetherButton\("more", "", "s", "lucide-ellipsis\.png"\)/, "More follows the buttons of after");
  assert.doesNotMatch(together, /togetherButton\("(together|join|leave)"/, "Watch together has no button of its own");
  assert.match(body(together, "togetherRows"), /togetherMenuRows\(m\.tg, m\.global\.profileId\)/);
  const details = readFileSync(join(root, "components/views/DetailsView.brs"), "utf8");
  const video = readFileSync(join(root, "components/views/VideoView.brs"), "utf8");
  for (const [page, source] of [["movie", body(details, "drawMovie")], ["episode", body(details, "drawEpisode")], ["video", video]]) {
    assert.match(source, /after = \[watchedControl\([^\n]*, favoriteControl\(/, page);
    assert.match(source, /togetherRow\([^\n]*, after, /, page);
  }
  for (const v of [details, video]) assert.doesNotMatch(v, /"start", "Start over"|dismissButtons|m\.layout\[0\]\.Push\("start"\)/);
});
