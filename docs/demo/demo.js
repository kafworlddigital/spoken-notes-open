"use strict";
const get = id => document.getElementById(id);
const seek = get("seek"), toggle = get("toggle"), draft = get("draft");
const search = get("search"), entries = get("entries");
let time = readMoment(location.hash) ?? 0;
let origin = null;
let frame;
const notes = [];

function remember(text, ms, running) {
  notes.unshift({ text, ms, ...noteAt(ms, running) });
}
remember("The orange engine stands out against the pines.", 6250, true);
remember("Try a closer angle on the wheels.", 24500, true);
remember("Keep the overhead shot for the river crossing.", 38400, true);

function draw(running = origin !== null) {
  const clip = playingAt(time, true);
  const gap = !clip && time < duration;
  get("views").classList.toggle("in-gap", gap);
  get("gap").hidden = !gap;
  if (!gap) {
    railway(get("side"),false,time);
    railway(get("above"),true,time);
  }
  const state = running ? "Playing" : "Paused";
  if (get("state").textContent !== state) get("state").textContent = state;
  toggle.textContent = running ? "Pause" : time === duration ? "Replay" : "Play";
  get("chapter").textContent = clip?.title ?? (time === duration ? "End of sample" : "Playback gap");
  get("elapsed").textContent = clock(time);
  seek.value = time;
  seek.setAttribute("aria-valuetext", clock(time));
}
function renderAt(ms, running=true) {
  if (!Number.isSafeInteger(ms) || ms < 0 || ms > duration) return;
  origin = null;
  cancelAnimationFrame(frame);
  time = ms;
  draw(running && ms < duration);
}
function update() {
  if (origin === null) return;
  time = Math.min(duration, Math.floor(performance.now() - origin));
  if (time === duration) origin = null;
}
function tick() {
  update();
  draw();
  if (origin !== null) frame = requestAnimationFrame(tick);
}
function stopAt(ms) {
  origin = null;
  cancelAnimationFrame(frame);
  time = ms;
  draw();
}
toggle.addEventListener("click", () => {
  if (origin !== null) {
    update();
    stopAt(time);
  } else {
    origin = performance.now() - (time === duration ? 0 : time);
    tick();
  }
});
seek.addEventListener("input", () => stopAt(seek.valueAsNumber));
function jump(ms) {
  stopAt(ms);
  get("player").focus();
  get("player").scrollIntoView({ block: "nearest" });
}
window.addEventListener("hashchange", () => jump(readMoment(location.hash) ?? 0));

function render() {
  entries.replaceChildren();
  const term = search.value.toLowerCase().trim();
  for (const { text, ms, context, href } of notes) {
    if (![text, context, clock(ms)].some(s => s.toLowerCase().includes(term))) continue;
    const li = document.createElement("li");
    const stamp = document.createElement(href ? "a" : "time");
    stamp.textContent = clock(ms);
    if (href) {
      stamp.href = href;
      stamp.setAttribute("aria-label", "Jump to " + clock(ms));
      stamp.addEventListener("click", e => {
        if (!e.ctrlKey && !e.metaKey && !e.shiftKey && !e.altKey) jump(ms);
      });
    } else {
      stamp.dateTime = "PT" + ms / 1000 + "S";
    }
    const body = document.createElement("div");
    body.textContent = text;
    const detail = document.createElement("small");
    detail.textContent = context;
    body.append(detail);
    li.append(stamp, body);
    entries.append(li);
  }
  get("feedback").textContent = entries.children.length ? "" : "No notes match this search.";
}
search.addEventListener("input", render);
draft.addEventListener("input", () => { get("add").disabled = !draft.value.trim(); });
document.querySelector("form").addEventListener("submit", e => {
  e.preventDefault();
  if (!draft.value.trim()) return;
  update();
  remember(draft.value.trim(), time, origin !== null);
  draft.value = search.value = "";
  get("add").disabled = true;
  render();
  get("feedback").textContent = "Added at " + clock(time) + " · " + notes[0].context;
  draft.focus();
});
draw();
render();
