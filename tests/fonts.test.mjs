// A label's font is a Font node; a component's labels of one size and weight
// share one, rather than each making its own.
import { test } from "node:test";
import assert from "node:assert/strict";
import { brsValues } from "./brs-eval.mjs";

test("uiFont gives one Font per size and weight", () => {
  const v = brsValues(
    {
      same: "uiFont(30, true).isSameNode(uiFont(30, true))",
      weight: "uiFont(30, true).isSameNode(uiFont(30, false))",
      size: "uiFont(30).isSameNode(uiFont(26))",
      bold: "uiFont(26, true).uri",
      plain: "uiFont(26).uri",
    },
    ["components/common/ui.brs"],
  );
  assert.deepEqual(v, { same: true, weight: false, size: false, bold: "font:BoldSystemFontFile", plain: "font:SystemFontFile" });
});
