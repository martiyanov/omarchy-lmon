import test from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs";

const source = fs.readFileSync(new URL("../History.js", import.meta.url), "utf8")
  .replace(/^\.pragma library\s*/, "");
const exportsObject = {};
new Function("exports", source + "\nexports.advance = advance;\n")(exportsObject);
const { advance } = exportsObject;

const col = (id, value, state = "ok") => ({ id, value, state });

test("an outage records a null gap and does not shift old data to the right", () => {
  let h = advance({}, [col("N", 41), col("G", 1)], ["N", "G"], 30);
  h = advance(h, [col("N", 88), col("G", 2)], ["N", "G"], 30);
  h = advance(h, [col("N", null, "no_reply"), col("G", 3)], ["N", "G"], 30);
  assert.deepEqual(h.N.map(x => x.v), [41, 88, null]);
  assert.deepEqual(h.G.map(x => x.v), [1, 2, 3]);
  assert.equal(h.N.at(-1).s, "no_reply");
  assert.equal(h.N.length, h.G.length, "both rows must keep the same time grid");
});

test("no_sensor, blank and an absent requested column all produce a timed gap", () => {
  let h = advance({}, [col("T", null, "no_sensor"), col("U", null, "blank")], ["T", "U", "S"], 30);
  assert.deepEqual(h.T, [{ v: null, s: "no_sensor" }]);
  assert.deepEqual(h.U, [{ v: null, s: "blank" }]);
  assert.deepEqual(h.S, [{ v: null, s: "blank" }]);
});

test("history stays capped at 30 while all series advance together", () => {
  let h = {};
  for (let i = 0; i < 35; i++) {
    h = advance(h, [col("N", i), col("G", i + 1)], ["N", "G"], 30);
  }
  assert.equal(h.N.length, 30);
  assert.equal(h.G.length, 30);
  assert.equal(h.N[0].v, 5);
  assert.equal(h.N.at(-1).v, 34);
});

test("wanted id duplicates do not add duplicate samples and are case-insensitive", () => {
  let h = advance({}, [col("n", 7), col("G", 1)], ["N", "n", "G"], 30);
  assert.equal(h.N.length, 1);
  assert.equal(h.G.length, 1);
  assert.equal(h.N[0].v, 7);
});
