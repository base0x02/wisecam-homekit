// WiseCam Home page. One request fills every row; anything bigger (the picture,
// the setup code, the network and time zone lists) loads when its row opens.
"use strict";
const API = "/x/json-everyday.cgi";
const NIGHT = { auto: "automatic", on: "always on", off: "always off" };
const PAUSE = "Video will stop for a short while, also in the Home app.";
let state = null;

function render(d) {
  state = d;
  const hk = d.homekit;
  document.title = $("title").textContent = d.name;
  say($("state"), !hk.running ? "Apple Home isn't running." : hk.paired ? "Working in Apple Home." : "Ready to add to Apple Home.");
  $("v-homekit").textContent = !hk.running ? "Not running" : hk.paired ? "Paired" : "Not set up yet";
  $("v-name").textContent = d.name;
  $("v-wifi").textContent = d.ssid ? d.ssid + (d.signal === null ? "" : d.signal >= -67 ? ", good signal" : d.signal >= -75 ? ", fair signal" : ", weak signal") : "Not set up";
  $("v-picture").textContent = "Night vision " + NIGHT[d.night];
  $("v-sound").textContent = d.busy ? "Restarting…" : d.mic ? "Microphone " + (d.speaker ? "and speaker on" : "on") : "Off";
  $("v-recording").textContent = { off: "Off", motion: "When something moves", always: "All the time" }[d.recording];
  $("v-time").textContent = d.timezone || "Not set";
  document.querySelector(`#night [value=${d.night}]`).checked = true;
  $("flip").checked = d.flip;
  $("logo").checked = d.logo;
  $("mic").checked = d.mic;
  $("speaker").checked = d.mic && d.speaker;
  $("mic").disabled = d.busy;
  $("speaker").disabled = d.busy || !d.mic;
  $("rows").hidden = false;
  $("reload").hidden = true;
}

async function load() {
  try {
    render(await call(API));
  } catch (e) {
    say($("state"), e.message, true);
    $("reload").hidden = false;
  }
}
$("reload").onclick = load;

// Send one change, with its controls locked and its answer next to them.
async function save(row, note, body, wait, done) {
  const controls = [...$(row).querySelectorAll("input, select, button")].filter((c) => !c.disabled);
  controls.forEach((c) => { c.disabled = true; });
  say(note, wait);
  let d;
  try {
    d = await call(API, body);
    say(note, done);
  } catch (e) {
    say(note, e.message, true);
  }
  controls.forEach((c) => { c.disabled = false; });
  if (d && d.name) render(d); else if (!d) await load();
  return d;
}

/* Only one row is open at a time, also in older browsers. */
const rows = [...document.querySelectorAll("details")];
const onOpen = {};
rows.forEach((r) => r.addEventListener("toggle", () => {
  if (!r.open) return;
  rows.forEach((o) => { if (o !== r) o.open = false; });
  if (onOpen[r.id]) onOpen[r.id]();
}));
function openFromLink() {
  const r = rows.find((x) => "#" + x.id === location.hash);
  if (r) r.open = true;
}

document.querySelectorAll("[data-show]").forEach((c) => {
  c.onchange = () => c.dataset.show.split(" ").forEach((id) => { $(id).type = c.checked ? "text" : "password"; });
});

/* Apple Home */
const HK = "/x/json-homekit.cgi";
const el = (tag, props, ...kids) => { const e = Object.assign(document.createElement(tag), props); e.append(...kids); return e; };

function script(src) {
  return new Promise((ok, bad) => document.head.append(el("script", { src, onload: ok, onerror: () => bad(new Error("The setup code picture didn't load.")) })));
}

async function showHomeKit(d) {
  const box = $("hk-body");
  const note = $("n-homekit");
  const more = el("a", { href: "/config-homekit.html", textContent: "More HomeKit settings" });
  const act = (label, cls, fn) => el("button", { type: "button", className: cls, textContent: label, onclick: fn });
  if (!d.running) {
    box.replaceChildren(el("p", { textContent: "HomeKit isn't running, so the camera won't answer in the Home app." }),
      note, el("div", { className: "actions" }, act("Start HomeKit", "", () => hkAction("restart", "Starting…"))));
  } else if (d.paired) {
    box.replaceChildren(el("p", { textContent: "This camera is in your home. To let someone else use it, share your home in the Home app." }),
      note, el("div", { className: "actions" }, act("Unpair", "second", unpair), more));
  } else {
    const steps = el("ol", {}, ...["Open the Home app on your iPhone or iPad.", "Tap +, then Add Accessory.", "Scan this code, or type the numbers."].map((t) => el("li", { textContent: t })));
    const qr = el("div", { className: "qr", hidden: true });
    qr.setAttribute("role", "img");
    qr.setAttribute("aria-label", "HomeKit setup code");
    box.replaceChildren(steps, qr, el("p", { className: "code", textContent: d.setup_code || "No setup code" }), note, el("div", { className: "actions" }, more));
    if (d.setup_payload) {
      try {
        if (typeof qrcode !== "function") await script("/a/vendor/qrcode.js");
        const q = qrcode(0, "Q");
        q.addData(d.setup_payload, "Alphanumeric");
        q.make();
        qr.innerHTML = q.createSvgTag({ cellSize: 6, margin: 0, scalable: true });
        qr.hidden = false;
      } catch (e) {
        say(note, "The code picture didn't load. Type the numbers instead.");
      }
    }
  }
}
async function hkAction(action, wait) {
  const note = $("n-homekit");
  $("hk-body").querySelectorAll("button").forEach((b) => { b.disabled = true; });
  say(note, wait);
  try {
    if (action) await call(HK, { action });
    const d = await call(HK);
    say(note, "");
    await showHomeKit(d);
    if (state) render({ ...state, homekit: { running: d.running, paired: d.paired } });
  } catch (e) {
    say(note, e.message, true);
    $("hk-body").querySelectorAll("button").forEach((b) => { b.disabled = false; });
  }
}
async function unpair() {
  if (await ask("Unpair from Apple Home?", "The camera stops working in the Home app for everyone. You'll have to add it again, and automations that use it are lost.\n\nRemove it in the Home app too.", "Unpair"))
    hkAction("unpair", "Unpairing…");
}
onOpen.homekit = () => hkAction("", "Checking…");

/* Name */
onOpen.name = () => { $("i-name").value = state.name; say($("n-name"), ""); };
$("f-name").onsubmit = (e) => {
  e.preventDefault();
  save("name", $("n-name"), { set: "name", value64: b64($("i-name").value.trim()) }, "Saving…", "Saved.");
};

/* Wi-Fi */
function listNetworks(names) {
  const now = state.ssid;
  const all = [...new Set([...(now ? [now] : []), ...names])];
  const keep = $("i-ssid").value;
  $("i-ssid").replaceChildren(...all.map((n) => new Option(n, "=" + n)), new Option("Other network…", ""));
  if ([...$("i-ssid").options].some((o) => o.value === keep) && keep) $("i-ssid").value = keep;
  $("i-ssid").onchange();
}
$("i-ssid").onchange = () => {
  const other = !$("i-ssid").value;
  $("l-other").hidden = !other;
  $("i-other").required = other;
};
$("b-scan").onclick = async () => {
  const note = $("n-wifi");
  $("b-scan").disabled = true;
  say(note, "Looking for networks…");
  try {
    const d = await call("/x/wifi-scan.cgi");
    const found = (d.networks || []).filter((n) => /WPA/.test(n.security)).sort((a, b) => b.signal - a.signal).map((n) => n.ssid);
    listNetworks(found);
    say(note, found.length ? "The list now shows the networks nearby." : "No networks found. Choose “Other network” and type the name.");
  } catch (e) {
    say(note, e.message, true);
  }
  $("b-scan").disabled = false;
};
onOpen.wifi = () => { if (!$("i-ssid").options.length) listNetworks([]); };
$("f-wifi").onsubmit = async (e) => {
  e.preventDefault();
  const ssid = $("i-ssid").value ? $("i-ssid").value.slice(1) : $("i-other").value;
  if (!(await ask("Move the camera to “" + ssid + "”?", "The camera restarts and joins this network. If the password is wrong, you won't reach this page any more. Then hold the SETUP button on the camera for 5 seconds and set up Wi-Fi again. HomeKit stays paired.", "Save and restart"))) return;
  const d = await save("wifi", $("n-wifi"), { set: "wifi", ssid64: b64(ssid), value64: b64($("i-wpass").value) }, "Saving…", "Saved. Restarting…");
  if (d) location.href = "/wait.html?moved";
};

/* Password */
$("f-password").onsubmit = async (e) => {
  e.preventDefault();
  if ($("i-pass").value !== $("i-pass2").value) {
    say($("n-password"), "The two passwords aren't the same.", true);
    $("i-pass2").focus();
    return;
  }
  const d = await save("password", $("n-password"), { set: "password", value64: b64($("i-pass").value) }, "Saving…", "Password changed. Other browsers have to log in again.");
  if (d) $("f-password").reset();
};

/* Picture */
let shotUrl = "";
async function shoot() {
  const box = $("shot");
  $("b-shot").disabled = true;
  if (!shotUrl) box.replaceChildren(el("p", { className: "soft", textContent: "Taking a picture…" }));
  const stop = new AbortController();
  const timer = setTimeout(() => stop.abort(), 15000);
  try {
    const r = await fetch("/x/dl1.jpg?" + Date.now(), { cache: "no-store", headers: { Accept: "image/jpeg" }, signal: stop.signal });
    if (r.status === 401) { location.href = LOGIN; return; }
    if (!r.ok) throw 0;
    const url = URL.createObjectURL(await r.blob());
    const img = el("img", { src: url, alt: "What the camera sees now" });
    await img.decode();
    URL.revokeObjectURL(shotUrl);
    shotUrl = url;
    box.replaceChildren(img);
  } catch (e) {
    URL.revokeObjectURL(shotUrl);
    shotUrl = "";
    box.replaceChildren(el("p", { className: "soft", textContent: "No picture this time. The settings below still work. Wait a moment, then try again." }));
  } finally {
    clearTimeout(timer);
    $("b-shot").disabled = false;
  }
}
$("b-shot").onclick = shoot;
onOpen.picture = shoot;
async function picture(body) {
  if (await save("picture", $("n-picture"), body, "Changing…", "Saved.")) setTimeout(shoot, 1200);
}
$("night").onchange = (e) => picture({ set: "night", value: e.target.value });
$("flip").onchange = () => picture({ set: "flip", value: $("flip").checked ? "on" : "off" });
$("logo").onchange = () => picture({ set: "logo", value: $("logo").checked ? "on" : "off" });

/* Sound */
async function sound(id, label) {
  const box = $(id);
  const on = box.checked;
  const extra = id === "mic" && !on ? " The Home app then has no sound, and the speaker stops too." : "";
  if (!(await ask("Turn " + (on ? "on" : "off") + " the " + label + "?", PAUSE + extra, "Turn " + (on ? "on" : "off")))) {
    box.checked = !on;
    return;
  }
  if (!(await save("sound", $("n-sound"), { set: id, value: on ? "on" : "off" }, "Saving…", "Saved. Video is restarting…"))) return;
  for (let i = 0; i < 30 && state.busy; i++) {
    await new Promise((r) => setTimeout(r, 2000));
    await load();
  }
  say($("n-sound"), state.busy ? "Video is taking long to restart. Try restarting the camera." : "Saved.", state.busy);
}
$("mic").onchange = () => sound("mic", "microphone");
$("speaker").onchange = () => sound("speaker", "speaker");

/* Time zone */
onOpen.time = async () => {
  const list = $("i-time");
  if (list.options.length) return;
  try {
    const zones = (await call("/a/tz.json")).map((z) => z.n);
    if (state.timezone && !zones.includes(state.timezone)) zones.unshift(state.timezone);
    list.replaceChildren(...zones.map((z) => new Option(z)));
    list.value = state.timezone;
    const here = Intl.DateTimeFormat().resolvedOptions().timeZone.replace(/_/g, " ");
    if (zones.includes(here) && here !== state.timezone) {
      $("b-here").textContent = "Choose " + here;
      $("b-here").hidden = false;
      $("b-here").onclick = () => { list.value = here; };
    }
  } catch (e) {
    say($("n-time"), e.message, true);
  }
};
$("f-time").onsubmit = async (e) => {
  e.preventDefault();
  const note = $("n-time");
  say(note, "Saving…");
  try {
    await call("/x/json-config-time.cgi", { action: "update", tz_name: $("i-time").value });
    await load();
    say(note, "Saved.");
  } catch (err) {
    say(note, err.message, true);
  }
};

$("restart").onclick = async () => {
  if (!(await ask("Restart the camera?", "It will be back in about a minute.", "Restart"))) return;
  try {
    await fetch("/x/reboot.cgi", { method: "POST", headers: { Accept: "text/html" }, redirect: "manual" });
  } catch (e) { /* it may already be going down */ }
  location.href = "/wait.html";
};

load().then(() => {
  openFromLink();
  window.addEventListener("hashchange", openFromLink);
});
