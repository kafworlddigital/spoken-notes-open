"use strict";

// All times are integer milliseconds. A segment contains its first instant only
// through the final millisecond before its end. There is a deliberate gap.
const duration = 60000;
const segments = [
  { start: 0, end: 20000, title: "Across the valley" },
  { start: 30000, end: duration, title: "Into the forest" }
];

function playingAt(ms, running) {
  if (running !== true || !Number.isSafeInteger(ms)) return null;
  const segment = segments.find(s => s.start <= ms && ms < s.end);
  return segment ? { title: segment.title, position: ms - segment.start } : null;
}

function clock(ms) {
  const two = n => String(n).padStart(2, "0");
  return two(Math.floor(ms / 60000)) + ":" + two(Math.floor(ms / 1000) % 60)
    + "." + String(ms % 1000).padStart(3, "0");
}

function noteAt(ms, running) {
  const clip = playingAt(ms, running);
  if (!clip) return { href: null, context: "No match · " + (running ? "playback gap" : "paused") };
  return { href: "#t=" + ms, context: clip.title + " · " + clock(clip.position) + " into sample" };
}

function readMoment(hash) {
  const match = /^#t=(\d{1,5})$/.exec(hash);
  return match && Number(match[1]) <= duration ? Number(match[1]) : null;
}

if (typeof module !== "undefined") module.exports = { playingAt, clock, readMoment, noteAt };
