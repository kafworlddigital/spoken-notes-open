"use strict";
const test = require("node:test");
const assert = require("node:assert/strict");
const { playingAt, clock, readMoment, noteAt } = require("./timeline");

test("only notes saved during available playback get a jump link", () => {
  assert.equal(noteAt(19999, true).href, "#t=19999");
  for (const ms of [20000, 24500, 29999])
    assert.deepEqual(noteAt(ms, true), { href: null, context: "No match · playback gap" });
  assert.equal(noteAt(30000, true).href, "#t=30000");
  assert.deepEqual(noteAt(30000, false), { href: null, context: "No match · paused" });
  assert.equal(noteAt(60000, false).href, null);
});

test("positions are relative to the active sample", () => {
  assert.deepEqual(playingAt(6250, true), { title: "Across the valley", position: 6250 });
  assert.deepEqual(playingAt(38400, true), { title: "Into the forest", position: 8400 });
});
test("a paused clock never matches, including the first and last instants", () => {
  for (const t of [0, 1200, 19999, 20000, 25000, 30000, 59999, 60000])
    assert.equal(playingAt(t, false), null);
  for (const state of [undefined, null, "true", 1]) assert.equal(playingAt(5, state), null);
});
test("every millisecond of the gap is empty, with strict edges", () => {
  assert.equal(playingAt(0, true).position, 0);
  assert.equal(playingAt(19999, true).position, 19999);
  for (let t = 20000; t < 30000; t++) assert.equal(playingAt(t, true), null);
  assert.equal(playingAt(30000, true).position, 0);
  assert.equal(playingAt(59999, true).position, 29999);
});
test("reject malformed and out-of-bounds instants", () => {
  for (const t of [-1, 60000, 60001, null, "50", NaN, Infinity, 1.5])
    assert.equal(playingAt(t, true), null);
});
test("numeric local links round-trip and format precisely", () => {
  for (const ms of [0, 1, 999, 20121, 59999, 60000]) assert.equal(readMoment("#t=" + ms), ms);
  for (const s of ["", "#t=-1", "#t=60001", "#t=12.5", "#t=30&text=x"]) assert.equal(readMoment(s), null);
  assert.equal(clock(1), "00:00.001");
  assert.equal(clock(32109), "00:32.109");
  assert.equal(clock(60000), "01:00.000");
});
