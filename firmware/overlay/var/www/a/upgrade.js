// WiserCam: send a new version to the camera and wait until it is back.
"use strict";
const API = "/x/upgrade.cgi";
const HEAD = 4096;
const pause = (ms) => new Promise((done) => setTimeout(done, ms));
let camera;

// The file starts with a description: version, build, and where each sensor's parts are.
async function read(f) {
  const lines = (await f.slice(0, HEAD).text()).split("\n");
  if (lines[0] !== "WISERCAM-UPGRADE 1") {
    throw new Error("This isn't a WiserCam upgrade file. Choose the one whose name ends in upgrade.bin.");
  }
  const word = (k) => (lines.find((l) => l.startsWith(k + " ")) || "").slice(k.length + 1);
  const part = (name) => {
    const p = lines.map((l) => l.split(" ")).find((l) => l[0] === camera.sensor && l[1] === name);
    if (!p) throw new Error("This file has nothing for this camera.");
    const from = +p[2], to = from + +p[3];
    if (!(to <= f.size)) throw new Error("The file is incomplete. Download it again.");
    return f.slice(from, to);
  };
  return { version: word("version"), build: word("build"), body: new Blob([f.slice(0, HEAD), part("kernel"), part("rootfs")]) };
}

// fetch can't tell how far an upload is, this can
function send(body) {
  return new Promise((done, fail) => {
    const r = new XMLHttpRequest();
    r.open("POST", API);
    r.setRequestHeader("Accept", "application/json");
    r.setRequestHeader("Content-Type", "application/x-wisercam-upgrade");
    r.upload.onprogress = (e) => {
      $("bar").value = 100 * e.loaded / e.total;
      if (e.loaded === e.total) say($("note"), "Checking the file…");
    };
    r.onload = () => {
      if (r.status === 401) { location.href = LOGIN; return; }
      let d = {};
      try { d = JSON.parse(r.responseText); } catch (e) { /* handled below */ }
      if (d.state === "writing") done();
      else fail(new Error((d.error && d.error.message) || "The camera answered with error " + r.status + ". Nothing was changed."));
    };
    r.onerror = () => fail(new Error("The connection to the camera broke off. Nothing was changed. Try again."));
    r.send(body);
  });
}

async function get(url) {
  const stop = new AbortController();
  const timer = setTimeout(() => stop.abort(), 5000);
  try { return await fetch(url, { cache: "no-store", signal: stop.signal }); }
  catch (e) { return null; }
  finally { clearTimeout(timer); }
}

// The login ends with the restart, so look at the About page: it shows the build to anyone.
async function wait(build) {
  let gone = false;
  for (const end = Date.now() + 8 * 60000; Date.now() < end; await pause(3000)) {
    if (!gone) {
      const r = await get(API);
      if (!r) gone = true;
      else if (r.ok && (await r.json()).state === "failed") {
        throw new Error("The camera couldn't store the new version. Leave it plugged in and try again.");
      }
      continue;
    }
    const r = await get("/about.html");
    const now = r && r.ok && /<dt>Build<\/dt><dd>(\d+)</.exec(await r.text().catch(() => ""));
    if (now) return now[1] === build;
  }
  throw new Error("The camera isn't back yet. Wait a few minutes. If it stays away, unplug it, plug it in and look again.");
}

$("choose").onclick = () => $("file").click();
$("file").onchange = async () => {
  const f = $("file").files[0];
  $("file").value = "";
  if (!f) return;
  say($("note"), "");
  try {
    const v = await read(f);
    const step = +v.build > +camera.build ? "" : +v.build === +camera.build ? "This is the version the camera already has.\n\n" : "This is an older version than the camera has.\n\n";
    if (!(await ask("Install " + v.version + " (build " + v.build + ")?", step + "It takes about 3 minutes and the camera restarts. Until then there is no video, and Apple Home shows no response.\n\nKeep the camera plugged in until this page says it's done.", "Install"))) return;
    $("choose").disabled = true;
    $("bar").hidden = false;
    $("bar").value = 0;
    window.onbeforeunload = () => true;
    say($("note"), "Sending the file to the camera…");
    await send(v.body);
    window.onbeforeunload = null;
    $("bar").removeAttribute("value");
    say($("note"), "Installing. Keep the camera plugged in.");
    const good = await wait(v.build);
    $("bar").hidden = true;
    if (!good) throw new Error("The camera is back, but with the version it had before. Try again.");
    $("now").textContent = "This camera has version " + v.version + " (build " + v.build + ").";
    say($("note"), "Done. The camera has the new version and your settings. ");
    const a = document.createElement("a");
    a.href = LOGIN;
    a.textContent = "Log in";
    $("note").append(a);
  } catch (e) {
    window.onbeforeunload = null;
    $("bar").hidden = true;
    $("choose").disabled = false;
    say($("note"), e.message, true);
  }
};

call(API).then((d) => {
  camera = d;
  $("now").textContent = "This camera has version " + d.version + " (build " + d.build + ").";
  $("choose").disabled = d.state === "writing";
  if (d.state === "writing") say($("note"), "An upgrade is running. Keep the camera plugged in.");
}, (e) => say($("now"), e.message, true));
