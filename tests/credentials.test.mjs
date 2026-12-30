// The token rides on the scene's HTTP agent, which every Poster shares, and
// on the art loader's and ApiTask's transfers. These hold that nothing gives
// any of them an address that did not pass apiJoin or apiOnServer.
import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync, readdirSync, statSync } from "node:fs";
import { join, relative } from "node:path";

const root = new URL("..", import.meta.url).pathname;

function files(dir, ext) {
  return readdirSync(dir).flatMap((f) => {
    const p = join(dir, f);
    if (statSync(p).isDirectory()) return files(p, ext);
    return f.endsWith(ext) ? [p] : [];
  });
}

// Source lines without comments, as [file, line].
function lines(ext) {
  return [...files(join(root, "components"), ext), ...files(join(root, "source"), ext)].flatMap((f) =>
    readFileSync(f, "utf8")
      .split("\n")
      .filter((l) => !/^\s*'/.test(l))
      .map((l) => [relative(root, f), l]),
  );
}

function body(file, name) {
  const text = readFileSync(join(root, file), "utf8");
  const m = text.match(new RegExp(`^(sub|function) ${name}\\([\\s\\S]*?^end (sub|function)`, "m"));
  assert.ok(m, `${file} defines ${name}`);
  return m[0];
}

test("no server address is joined to a path except through apiJoin", () => {
  const joins = lines(".brs").filter(([, l]) => /(m\.global\.server|\bg\.server|homeStreamBase\([^)]*\)|homeMediaBase\([^)]*\))\s*\+/.test(l));
  assert.deepEqual(joins, []);
  assert.match(body("components/common/ui.brs", "uiServerArt"), /apiJoin\(m\.global\.server, path\)/);
  assert.match(body("components/tasks/transport.brs", "transfer"), /SetUrl\(apiJoin\(g\.server, path\)\)/);
});

test("only uiServerImage gives a Poster or the art loader a remote address", () => {
  const image = body("components/common/ui.brs", "uiServerImage");
  assert.match(image, /if not apiOnServer\(m\.global\.server, url\)\s+p\.uri = ""/);
  const sets = lines(".brs").filter(([, l]) => /\.(uri|want)\s*=|\buri\s*:/.test(l));
  for (const [file, l] of sets) {
    const value = l.split("=").slice(1).join("=").trim();
    const local = /^"(pkg:\/|font:)/.test(value) || /^(file|path|bifFrameFile\()/.test(value);
    const gated = file === "components/common/ui.brs" && image.includes(l.trim());
    assert.ok(local || gated, `${file}: ${l.trim()}`);
  }
  for (const [file, l] of lines(".xml")) {
    for (const m of l.matchAll(/\b(\w*[uU]ri|\w*PosterUrl)="([^"]*)"/g)) {
      assert.ok(/^(pkg:\/|font:)/.test(m[2]) || /<script /.test(l), `${file}: ${l.trim()}`);
    }
  }
});

test("no built-in node draws a content node's artwork itself", () => {
  const built = lines(".brs").filter(([, l]) => /"(PosterGrid|Overhang)"|\.(sdPosterUrl|hdGridPosterUrl|hdListItemIconUrl|hdBackgroundImageUrl)\s*=/i.test(l));
  assert.deepEqual(built, []);
  for (const f of files(join(root, "components"), ".brs")) {
    const text = readFileSync(f, "utf8");
    for (const m of text.matchAll(/(\w+(?:\.\w+)*) = [\w.]+\.CreateChild\("(RowList|ZoomRowList|MarkupGrid|MarkupList)"\)/g)) {
      assert.match(text, new RegExp(`${m[1].replace(".", "\\.")}\\.itemComponentName = "`), `${relative(root, f)}: ${m[1]} draws its own items`);
    }
  }
});

test("players fetch with their own agent, without the token", () => {
  const sets = lines(".brs").filter(([, l]) => /setHttpAgent\(|getHttpAgent\(/.test(l));
  assert.deepEqual(
    sets.map(([file, l]) => [file, l.trim()]),
    [
      ["components/MusicPlayer.brs", "m.audio.setHttpAgent(homeStreamAgent())"],
      ["components/common/session.brs", "agent = m.top.getScene().getHttpAgent()"],
      ["components/views/PlayerView.brs", "m.video.setHttpAgent(homeStreamAgent())"],
    ],
  );
  const created = lines(".brs").filter(([, l]) => /CreateChild\("(Video|Audio|SoundEffect)"\)|<(Video|Audio|SoundEffect)\b/.test(l));
  assert.deepEqual(
    created.map(([file]) => file),
    ["components/MusicPlayer.brs", "components/views/PlayerView.brs"],
  );
});
