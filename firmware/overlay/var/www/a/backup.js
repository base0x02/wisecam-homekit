// WiseCam: save the settings to a file or the SD card, and put them back.
"use strict";
const API = "/x/json-backup.cgi";
const buttons = () => document.querySelectorAll("button");
let card = false;

function busy(on) {
  buttons().forEach((b) => { b.disabled = on; });
  if (!on) $("save").disabled = !card;
}

const about = (b) => (b.name || "Camera") + (b.date ? ", saved " + b.date.replace("T", " at ") : "");

function render(d) {
  card = d.card;
  $("save").disabled = !card;
  $("list").replaceChildren(...d.backups.map((b) => {
    const row = document.createElement("div");
    row.className = "switch";
    row.innerHTML = "<div><b></b><br><small></small></div><button type=button class=second>Restore</button>";
    row.querySelector("b").textContent = about(b);
    row.querySelector("small").textContent = b.same ? "From this camera, on the SD card" : "From another camera, on the SD card";
    row.querySelector("button").onclick = () => restore(b, b.file);
    return row;
  }));
  $("list").hidden = !d.backups.length;
}

async function restore(b, file) {
  const text = b.same
    ? "Settings, Wi-Fi, password and Apple Home pairing go back to how they were in this backup."
    : "This backup is from another camera. Its name, Wi-Fi, password and settings are copied. Its Apple Home pairing and network address are not.";
  if (!(await ask("Restore " + about(b) + "?", text + "\n\nThe camera restarts. Log in with the password from the backup.", "Restore"))) return;
  busy(true);
  say($("n-restore"), "Restoring…");
  try {
    await call(API, { do: "restore", file });
    location.href = "/wait.html?moved";
  } catch (e) {
    busy(false);
    say($("n-restore"), e.message, true);
  }
}

$("download").onclick = async () => {
  busy(true);
  say($("n-save"), "Making the backup…");
  try {
    const r = await fetch(API + "?download", { cache: "no-store" });
    if (r.status === 401) { location.href = LOGIN; return; }
    if (!r.ok) throw new Error((await r.json()).error.message);
    const a = document.createElement("a");
    a.href = URL.createObjectURL(await r.blob());
    a.download = (/filename="([^"]+)"/.exec(r.headers.get("Content-Disposition")) || [])[1] || "camera.wiser";
    a.click();
    setTimeout(() => URL.revokeObjectURL(a.href), 60000);
    say($("n-save"), "Downloaded " + a.download + ".");
  } catch (e) {
    say($("n-save"), e instanceof TypeError ? "The camera didn't answer. Check that it's on, then try again." : e.message, true);
  }
  busy(false);
};

$("save").onclick = async () => {
  busy(true);
  say($("n-save"), "Saving to the SD card…");
  try {
    render(await call(API, { do: "save" }));
    say($("n-save"), "Saved to the SD card and checked.");
  } catch (e) {
    say($("n-save"), e.message, true);
  }
  busy(false);
};

$("choose").onclick = () => $("file").click();
$("file").onchange = async () => {
  const f = $("file").files[0];
  $("file").value = "";
  if (!f) return;
  busy(true);
  say($("n-restore"), "Checking the file…");
  let b;
  try {
    if (f.size > 262144) throw new Error("This isn't a camera backup.");
    const r = await fetch(API, { method: "POST", headers: { Accept: "application/json", "Content-Type": "application/x-wisecam" }, body: f });
    if (r.status === 401) { location.href = LOGIN; return; }
    b = await r.json();
    if (b.error) throw new Error(b.error.message);
    say($("n-restore"), "");
  } catch (e) {
    say($("n-restore"), e instanceof TypeError ? "The camera didn't answer. Check that it's on, then try again." : e.message, true);
  }
  busy(false);
  if (b && !b.error) restore(b, "upload");
};

if (location.protocol === "http:") {
  $("secure").hidden = false;
  $("secure").querySelector("a").href = "https://" + location.hostname + "/backup.html";
}
call(API).then((d) => {
  render(d);
  say($("n-save"), d.card ? "" : "No SD card found. The camera reads cards formatted as FAT32.");
}, (e) => say($("n-save"), e.message, true));
