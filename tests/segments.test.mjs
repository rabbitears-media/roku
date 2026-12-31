// What only the SceneGraph runtime runs: Preferences hands Playback the
// server's skipSegments, which profile_test.brs shows hides Intros and Credits.
import { test } from "node:test";
import assert from "node:assert/strict";
import { read } from "./helpers.mjs";


test("Preferences offers Intros and Credits only while Me.skipSegments is true", () => {
  assert.match(read("../components/views/PreferencesView.brs"), /me = m\.global\.me\n[\s\S]*?skipSegments: me\.skipSegments = true,/);
});
