// Recordings page: what the camera records to the SD card, and a player for it.
"use strict";
const API = "/x/recordings.cgi";
const MODES = { off: "Off", motion: "When something moves", always: "All the time" };
const ABOUT = {
  off: "Nothing is saved to the card. Recordings already on it stay.",
  motion: "Each recording starts a few seconds before the movement and ends 15 seconds after it.",
  always: "Saved in pieces of five minutes. This fills the card much sooner.",
};
const CARD = {
  none: "There's no SD card in the camera. Put in a microSD card to record.",
  unreadable: "The camera can't read this SD card. It may need to be formatted.",
  partial: "Most of this SD card can't be used yet, probably because it was used to install the camera. Format it to record. This erases what's on it.",
  small: "This SD card is too small. Recording needs at least 512 MB.",
  readonly: "This SD card can only be read. It may be damaged.",
};
let state = null;
let clips = [];
let current = null;

const size = (kb) => kb >= 1048576 ? (kb / 1048576).toFixed(kb < 10485760 ? 1 : 0) + " GB" : Math.max(1, Math.round(kb / 1024)) + " MB";
const seconds = (t) => { const [h, m, s] = t.split(/[-:]/).map(Number); return h * 3600 + m * 60 + s; };
const clock = (t) => t.replace(/-/g, ":");
const dayName = (d, long) => new Date(d + "T12:00").toLocaleDateString([], { weekday: long ? "long" : "short", day: "numeric", month: "long" });
function length(s) {
  return s < 60 ? s + " seconds" : s < 3600 ? Math.round(s / 60) + (s < 90 ? " minute" : " minutes") : (s / 3600).toFixed(1) + " hours";
}

function render(d) {
  state = d;
  const card = d.card.state;
  $("setup").hidden = false;
  $("reload").hidden = true;
  $("v-mode").textContent = d.busy ? "Changing…" : MODES[d.mode];
  document.querySelector(`#mode [value=${d.mode}]`).checked = true;
  $("about").textContent = ABOUT[d.mode] + (d.mode === "off" ? "" : " When the card is nearly full, the oldest recordings are deleted.");
  $("sensitivity").value = d.sensitivity;
  $("l-sensitivity").hidden = d.mode !== "motion";
  $("sound").checked = d.sound;
  [...document.querySelectorAll("#recording input, #recording select")].forEach((c) => { c.disabled = d.busy; });

  const s = $("state");
  s.className = "";
  s.replaceChildren();
  if (card !== "ready") {
    s.append(CARD[card]);
    if (card === "unreadable" || card === "readonly" || card === "partial") {
      const a = document.createElement("a");
      a.href = "/tool-sdcard.html";
      a.textContent = "Format the card";
      s.append(" ", a);
    }
  } else {
    const what = d.busy ? "Video is restarting."
      : d.mode === "off" ? "Not recording."
      : !d.running ? "Recording is on, but not running. Try restarting the camera."
      : d.recording ? "Recording now."
      : d.mode === "motion" ? "Waiting for something to move." : "Starting to record.";
    s.append(`${what} ${size(d.card.free)} of ${size(d.card.size)} free.`);
  }
  $("watch").hidden = !d.days.length;
}

function fillDays() {
  const was = $("day").value;
  $("day").replaceChildren(...state.days.map((d) => new Option(d === state.today ? "Today, " + dayName(d) : dayName(d, true), d)));
  if (state.days.includes(was)) $("day").value = was;
}

async function load(first) {
  try {
    render(await call(API));
  } catch (e) {
    say($("state"), e.message, true);
    $("reload").hidden = false;
    return;
  }
  if (first) $("recording").open = state.mode === "off";
  fillDays();
  if (state.days.length) await openDay();
}
$("reload").onclick = () => load(true);

/* One day */
async function openDay(keep) {
  const day = $("day").value;
  $("older").disabled = $("day").selectedIndex >= state.days.length - 1;
  $("newer").disabled = $("day").selectedIndex <= 0;
  let list;
  try {
    list = await call(API + "?day=" + day);
  } catch (e) {
    say($("n-video"), e.message, true);
    return;
  }
  if (day !== $("day").value) return; // another day was chosen meanwhile
  clips = list.sort((a, b) => (a.start < b.start ? 1 : -1));
  clips.forEach((c) => {
    c.from = seconds(c.start);
    c.secs = seconds(c.end) - c.from;
    if (c.secs < 0) c.secs += 86400;
  });
  $("strip").replaceChildren(...clips.map((c) => {
    const i = document.createElement("i");
    i.className = c.motion ? "motion" : "";
    i.style.left = c.from / 864 + "%";
    i.style.width = Math.min(c.secs, 86400 - c.from) / 864 + "%";
    c.mark = i;
    return i;
  }));
  $("clips").replaceChildren(...clips.map((c) => {
    const li = document.createElement("li");
    const b = document.createElement("button");
    const s = document.createElement("span");
    b.type = "button";
    b.append(clock(c.start), s);
    s.textContent = c.open ? "Recording now" : (c.motion ? "Movement, " : "") + length(c.secs);
    b.disabled = c.open;
    b.onclick = () => show(c, true);
    c.row = b;
    li.append(b);
    return li;
  }));
  say($("n-video"), clips.length ? "" : "No recordings on this day.");
  const again = keep && clips.find((c) => c.file === keep);
  if (again) mark(again); else show(clips.find((c) => !c.open) || null, false);
}
$("day").onchange = () => openDay();
$("older").onclick = () => { $("day").selectedIndex++; openDay(); };
$("newer").onclick = () => { $("day").selectedIndex--; openDay(); };

/* The player */
function mark(c) {
  current = c;
  clips.forEach((x) => {
    x.mark.classList.toggle("now", x === c);
    if (x === c) x.row.setAttribute("aria-current", "true"); else x.row.removeAttribute("aria-current");
  });
}
function show(c, play) {
  const v = $("video");
  mark(c);
  v.hidden = $("tools").hidden = !c;
  if (!c) {
    v.removeAttribute("src");
    v.load();
    return;
  }
  say($("n-video"), "");
  const f = encodeURIComponent(c.file);
  v.src = API + "?play=" + f;
  $("save").href = API + "?save=" + f;
  $("now").textContent = dayName($("day").value) + ", " + clock(c.start);
  if (play) {
    c.row.scrollIntoView({ block: "nearest" });
    v.play().catch(() => {});
  }
}
$("video").onerror = () => {
  if (current) say($("n-video"), "This recording can't be played. It may be cut short, or the SD card was taken out.", true);
};
// Carry on with the next recording, when it follows straight on
$("video").onended = () => {
  const next = clips[clips.indexOf(current) - 1];
  if (next && !next.open && next.from - (current.from + current.secs) < 5) show(next, true);
};
// The nearest recording to where the day was tapped, at that moment
$("strip").onclick = (e) => {
  const box = $("strip").getBoundingClientRect();
  const at = (e.clientX - box.left) / box.width * 86400;
  const gap = (c) => Math.max(c.from - at, at - c.from - c.secs, 0);
  const c = clips.filter((x) => !x.open).sort((a, b) => gap(a) - gap(b))[0];
  if (!c) return;
  show(c, true);
  if (at > c.from && !c.motion) $("video").currentTime = at - c.from;
};

async function remove(what, title, text) {
  if (!(await ask(title, text, "Delete"))) return;
  say($("n-video"), "Deleting…");
  try {
    render(await call(API, { delete: what }));
    say($("n-video"), "Deleted.");
  } catch (e) {
    say($("n-video"), e.message, true);
    return;
  }
  fillDays();
  if (state.days.length) await openDay();
}
$("delete").onclick = () => remove(current.file, "Delete this recording?", `${$("now").textContent}. You can't undo this.`);
$("delete-day").onclick = () => remove($("day").value, "Delete this day?", `All recordings of ${dayName($("day").value, true)} are deleted. You can't undo this.`);

/* Settings: each one is saved when it is changed */
async function save(set, value, wait, done) {
  const note = $("n-mode");
  document.querySelectorAll("#recording input, #recording select").forEach((c) => { c.disabled = true; });
  say(note, wait);
  let problem = "";
  try {
    render(await call(API, { set, value }));
    while (state.busy) {
      await new Promise((r) => setTimeout(r, 2000));
      render(await call(API));
    }
  } catch (e) {
    problem = e.message;
    render(await call(API).catch(() => state));
  }
  say(note, problem || done, !!problem);
}
document.querySelectorAll("[name=mode]").forEach((r) => {
  r.onchange = async () => {
    const card = state.card.state;
    if (!(await ask(r.value === "off" ? "Stop recording?" : "Record " + MODES[r.value].toLowerCase() + "?",
      "Video stops for about 20 seconds, also in the Home app." + (r.value !== "off" && card !== "ready" ? "\n\nRecording starts once there's a working SD card in the camera." : ""),
      r.value === "off" ? "Stop recording" : "Record"))) {
      render(state);
      return;
    }
    await save("mode", r.value, "Restarting video…", r.value === "off" ? "Recording is off." : "Recording is on.");
  };
});
$("sensitivity").onchange = () => save("sensitivity", $("sensitivity").value, "Saving…", "Saved.");
$("sound").onchange = async () => {
  const on = $("sound").checked;
  if (state.mode !== "off" && !(await ask(on ? "Record sound?" : "Record without sound?", "Video stops for about 20 seconds, also in the Home app.", on ? "Record sound" : "Leave out sound"))) {
    render(state);
    return;
  }
  await save("sound", on ? "on" : "off", "Restarting video…", on ? "Sound is recorded." : "Sound is left out.");
};

/* New recordings show up by themselves while the page is open */
setInterval(async () => {
  if (document.hidden || !state || state.busy || document.querySelector("dialog")) return;
  const d = await call(API).catch(() => null);
  if (!d || state.busy) return;
  const before = state.days.join();
  render(d);
  if (d.days.join() !== before) fillDays();
  if (d.days.length && ($("day").value === d.today || d.days.join() !== before)) openDay(current && current.file);
}, 20000);

load(true);
