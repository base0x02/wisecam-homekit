// First setup: name, password and Wi-Fi. The camera's side is x/api.cgi.
"use strict";
const API = "/x/api.cgi";
const $ = (id) => document.getElementById(id);
const make = (tag, text, cls) => Object.assign(document.createElement(tag), { textContent: text, className: cls || "" });
const say = (el, text, bad) => { el.textContent = text; el.classList.toggle("bad", !!bad); };
const LOST = "The camera didn't answer. Stay on its Wi-Fi network and try again.";
let mac = "", late;

async function ask(query, body) {
  let r;
  try {
    r = await fetch(API + "?" + query, body ? { method: "POST", body: new URLSearchParams(body) } : { cache: "no-store" });
    if (r.ok) return await r.json();
  } catch (e) { /* the same answer for every way it can fail */ }
  throw new Error(LOST);
}

function timer() {
  clearTimeout(late);
  $("late").hidden = true;
  late = setTimeout(() => { $("late").hidden = false; }, 540000);
}

function show(id) {
  for (const x of ["config-form", "review", "done"]) $(x).hidden = x !== id;
  scrollTo(0, 0);
}

/* Networks nearby. A plain list: phones don't open <datalist> reliably. */
function networks(list) {
  const best = new Map();
  for (const n of list || []) if (n && n.ssid && !(best.has(n.ssid) && best.get(n.ssid) >= n.signal)) best.set(n.ssid, n.signal);
  $("nearby").replaceChildren(...[...best].sort((a, b) => b[1] - a[1]).map(([name, signal]) => {
    const b = make("button", "");
    b.type = "button";
    b.append(make("b", name), make("span", signal >= -67 ? "Good signal" : signal >= -75 ? "Fair signal" : "Weak signal"));
    b.onclick = () => {
      $("wlan_ssid").value = name;
      $("nearby").querySelectorAll("button").forEach((o) => o.setAttribute("aria-pressed", o === b));
      $("wlan_pass").focus();
    };
    return b;
  }));
  $("nearby").hidden = !best.size;
  return best.size;
}

$("scan").onclick = async () => {
  const note = $("scan-note");
  $("scan").disabled = true;
  say(note, "Looking for networks…");
  try {
    if ((await ask("action=scan_start")).error) throw new Error("The camera couldn't look for networks. Try again, or type the name.");
    let found = null;
    for (let i = 0; i < 11 && !found; i++) {
      await new Promise((ok) => setTimeout(ok, 2000));
      const d = await ask("action=scan_status");
      if (!d.scanning && d.networks) found = d.networks;
    }
    say(note, networks(found) ? "" : "No networks found. Type the name instead.");
  } catch (e) {
    say(note, e.message, true);
  }
  $("scan").disabled = false;
};

const values = () => ({
  hostname: $("hostname").value, rootpass: $("rootpass").value, rootpkey: $("rootpkey").value.trim(),
  timezone: Intl.DateTimeFormat().resolvedOptions().timeZone.replace(/_/g, " "),
  wlan_ssid: $("wlan_ssid").value, wlan_pass: $("wlan_pass").value, wlan_ap: String($("wlan_ap").checked),
});

$("config-form").onsubmit = (e) => {
  e.preventDefault();
  const d = values();
  const own = d.wlan_ap === "true";
  const facts = [["Camera name", d.hostname], ["Camera password", d.rootpass], [own ? "Its own Wi-Fi network" : "Wi-Fi network", d.wlan_ssid], ["Wi-Fi password", d.wlan_pass], ["Time zone", d.timezone]];
  if (d.rootpkey) facts.push(["SSH key", d.rootpkey]);
  $("facts").replaceChildren(...facts.flatMap(([k, v]) => [make("dt", k), make("dd", v)]));
  $("title").textContent = "Is this right?";
  $("intro").textContent = "Write down the camera password. You need it to change settings later.";
  say($("save-note"), "");
  show("review");
  timer();
};
$("edit").onclick = () => {
  $("title").textContent = "Set up your camera";
  $("intro").textContent = "Give it a name and connect it to your Wi-Fi.";
  show("config-form");
  timer();
};

$("save").onclick = async () => {
  const d = values();
  $("save").disabled = $("edit").disabled = true;
  say($("save-note"), "Saving…");
  try {
    const r = await ask("action=save", d);
    if (!r.success) throw new Error(r.error || "The camera couldn't save this. Try again.");
  } catch (e) {
    say($("save-note"), e.message, true);
    $("save").disabled = $("edit").disabled = false;
    return;
  }
  clearTimeout(late);
  $("late").hidden = true;
  $("title").textContent = "Your camera is restarting";
  const own = d.wlan_ap === "true";
  $("intro").textContent = own ? "It makes its own Wi-Fi network in about a minute." : "It joins your Wi-Fi in about a minute.";
  const page = "http://" + (own ? "{{name}}".toLowerCase() : d.hostname) + ".local/";
  $("done").replaceChildren(
    make("p", "1. Connect this device to “" + d.wlan_ssid + "”."),
    make("p", "2. Open " + page + " and log in as root with the camera password."),
    make("p", "3. Choose Apple Home there to add the camera to the Home app."),
    make("p", "If the page doesn't open, look up the camera's address in your router" + (mac ? " (hardware address " + mac + ")" : "") + ".", "soft"));
  if (!own) $("done").append(make("p", "If it never appears, the Wi-Fi password may be wrong. Hold the SETUP button on the camera for 5 seconds and set it up again.", "soft"));
  show("done");
};

ask("action=get_info").then((d) => { $("hostname").value = $("hostname").value || d.hostname || ""; mac = d.wlan_mac || ""; }).catch((e) => say($("note"), e.message, true));
ask("action=scan_cached").then((d) => networks(d.networks)).catch(() => {});
timer();
