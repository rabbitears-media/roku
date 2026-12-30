// What the artwork loader keeps and fetches is art_test's; these check how a
// Poster of server artwork follows its load.
import { test } from "node:test";
import assert from "node:assert/strict";
import { mkdirSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { brsValues } from "./brs-eval.mjs";

const root = new URL("..", import.meta.url).pathname;

test("a poster stops hearing its load once it is ready or has failed, and fades in only when ready", () => {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  writeFileSync(
    join(root, "build/tests/art-status-stub.brs"),
    `' onArtStatus heard status on a poster: whether it still listens and how many children it made.
function artStatus(status as string) as object
    p = { id: "art1", listening: true, made: 0, unobserveFieldScoped: stubUnobserve, CreateChild: stubChild }
    GetGlobalAA().status = status
    GetGlobalAA().poster = p
    onArtStatus({ getRoSGNode: stubPoster, getData: stubStatus })
    return { listening: p.listening, made: p.made }
end function

function stubPoster() as object
    return GetGlobalAA().poster
end function

function stubStatus() as string
    return GetGlobalAA().status
end function

sub stubUnobserve(field as string)
    m.listening = false
end sub

function stubChild(kind as string) as object
    GetGlobalAA().poster.made = GetGlobalAA().poster.made + 1
    return { CreateChild: stubChild }
end function
`,
  );
  const v = brsValues(
    { loading: 'artStatus("loading")', ready: 'artStatus("ready")', failed: 'artStatus("failed")' },
    ["components/common/ui.brs", "build/tests/art-status-stub.brs"],
  );
  assert.deepEqual(v.loading, { listening: true, made: 0 });
  assert.equal(v.ready.listening, false);
  assert.ok(v.ready.made > 0, "the fade");
  assert.deepEqual(v.failed, { listening: false, made: 0 }, "a failed load stays clear");
});
