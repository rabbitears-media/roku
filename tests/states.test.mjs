// Which watch states a screen's pull asks the server for.
import { test } from "node:test";
import assert from "node:assert/strict";
import { mkdirSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { brsValues } from "./brs-eval.mjs";
import { body, readRoot } from "./helpers.mjs";

const root = new URL("..", import.meta.url).pathname;
const tasks = readRoot("components/tasks/ApiTask.brs");

// The task's own state pulls over a fake server that answers each
// listWatchStates query with the states of its kind, or of every kind.
function stub() {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  const file = "build/tests/states-stub.brs";
  writeFileSync(
    join(root, file),
    `${["statesById", "decorStates", "loadGridStates", "progressById"].map((n) => body(tasks, n)).join("\n\n")}

function sendAll(op as string, params as object, query as object, max = 0 as integer, offset = 0 as dynamic) as object
    GetGlobalAA().calls.Push({ op: op, query: query })
    if op <> "listWatchStates" then return { ok: true, data: [] }
    all = [{ itemId: "m1", kind: "movie" }, { itemId: "e1", kind: "episode" }, { itemId: "s1", kind: "song" }]
    if query.kind = invalid then return { ok: true, data: all }
    kept = []
    for each w in all
        if w.kind = query.kind then kept.Push(w)
    end for
    return { ok: true, data: kept }
end function

function done(data as object) as object
    return { ok: true, data: data }
end function

function pull(features as dynamic, load as string, kind as string) as object
    GetGlobalAA().calls = []
    m.global = { health: { features: features } }
    ids = []
    if load = "grid"
        r = loadGridStates({ profileId: "p1", kind: kind })
        for each id in r.data.states
            ids.Push(id)
        end for
    else
        for each id in decorStates("p1")
            ids.Push(id)
        end for
    end if
    ids.Sort()
    states = []
    for each c in GetGlobalAA().calls
        if c.op = "listWatchStates" then states.Push(c.query)
    end for
    return { ids: ids, queries: states }
end function
`,
  );
  return file;
}

test("a grid reads only its kind's watch states from a server that filters them, every state from one that does not", () => {
  const v = brsValues(
    {
      movies: 'pull(["watch-state-filters"], "grid", "movie")',
      shows: 'pull(["watch-state-filters"], "grid", "show")',
      older: 'pull([], "grid", "movie")',
    },
    [stub()],
  );
  assert.deepEqual(v.movies, { ids: ["m1"], queries: [{ kind: "movie" }] });
  assert.deepEqual(v.shows, { ids: [], queries: [{ kind: "show" }] });
  assert.deepEqual(v.older, { ids: ["e1", "m1", "s1"], queries: [{}] }, "no feature, the old pull");
});

test("a screen's decoration reads a server's movie and episode states, never the songs', and every state from one that cannot filter", () => {
  const v = brsValues(
    { filtered: 'pull(["watch-state-filters"], "decor", "")', older: 'pull([], "decor", "")' },
    [stub()],
  );
  assert.deepEqual(v.filtered, { ids: ["e1", "m1"], queries: [{ kind: "movie" }, { kind: "episode" }] });
  assert.deepEqual(v.older, { ids: ["e1", "m1", "s1"], queries: [{}] });
});
