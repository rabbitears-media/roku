@~/.agents/instructions/agents.md
@./README.md
@./memory.md
@../server/AGENTS.md

- Red-green: write the failing test first, then the minimum code. Judge
  coverage by the defects caught at seams: the API boundary, playback, the
  release script against a Roku.
- Comments explain intent, invariants and side effects of non-obvious code.
  Never what the code does, never history or rationale.
- No Markdown beyond `README.md`, `AGENTS.md`, `memory.md` and
  `docs/manual-checks.md`. No ADRs, no decision logs.
- Never edit `openapi.yaml`; `make spec` replaces it whole and sets
  `queueApiVersion()` to its `info.version`. The app may assume the API of
  the server release that version names, except in the writes it queues.
- A server replays a queued batch only when the batch's `apiVersion` lies
  from its `syncAPIMin` to its own version. Batches carry
  `queueReplayVersion()`, the oldest server release whose queued requests
  have the shapes, and the behavior, this build relies on; an older server
  keeps them unsent and the app says to update the server.
  `tests/replay.test.mjs` holds `queueReplayFingerprint()` to a hash of the
  queued requests in the spec. When it fails, or a queued write starts
  relying on server behavior newer than that release, set
  `queueReplayVersion()` to the spec's `info.version` and the fingerprint
  to the hash the test reports.
- Only the owner raises `major_version` and `minor_version` in `manifest`,
  never a script or an agent. `build_version` is stamped by `make build`
  and never committed.
- When you're done with the local hardware Roku, power it off (ECP
  `keypress/PowerOff`).
