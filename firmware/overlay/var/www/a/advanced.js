// WiseCam Advanced page: one switch per service.
"use strict";
const API = "/x/json-services.cgi";
const SERVICES = [
  ["preview", "Live preview", "Watch live video in this web page."],
  ["rtsp", "Video for other apps (RTSP)", "For VLC or a recorder on your network. It needs a password, but the video itself isn't encrypted."],
  ["onvif", "Recorder support (ONVIF)", "Helps recorders find the camera. Also turns on RTSP."],
  ["ssh", "Command line (SSH)", "Full control, for experts. Uses the same password as this page."],
  ["web", "This web page", "Turn this off last. Hold SETUP for 5 seconds to get it back, then set up Wi-Fi again. HomeKit stays paired."],
];
let state = null;

SERVICES.forEach(([id, name, text]) => {
  const row = document.createElement("div");
  row.className = "switch";
  row.innerHTML = '<div><label></label><br><small></small><small class="note"></small></div><input type="checkbox" role="switch">';
  const [small, extra] = row.querySelectorAll("small");
  const input = row.querySelector("input");
  const label = row.querySelector("label");
  label.textContent = name;
  label.htmlFor = input.id = id;
  small.textContent = text;
  small.id = "t-" + id;
  extra.id = "x-" + id;
  extra.style.display = "block";
  extra.setAttribute("role", "status");
  input.setAttribute("aria-describedby", small.id);
  input.onchange = () => change(id, input);
  $("list").append(row);
});

function render(d) {
  state = d;
  say($("n-list"), "");
  $("list").hidden = false;
  SERVICES.forEach(([id]) => {
    const v = d[id];
    const x = $("x-" + id);
    $(id).checked = v.on;
    $(id).disabled = false;
    say(x, "");
    if (v.on !== v.running) {
      say(x, (v.on ? "On, but not running." : "Off, but still running.") + " Try restarting the camera.", true);
    } else if (id === "preview" && v.on) {
      const a = document.createElement("a");
      a.href = "/preview.html";
      a.textContent = "Open live preview";
      x.append(a);
    } else if (id === "rtsp" && v.on) {
      const b = document.createElement("button");
      b.type = "button";
      b.className = "text";
      b.textContent = "Show password";
      b.onclick = () => b.replaceWith(v.password);
      x.append("Address: rtsp://" + location.hostname + ":" + v.port + "/" + v.path, document.createElement("br"), "Username: " + v.username + ". Password: ", b);
    } else if (id === "onvif" && v.on) {
      x.textContent = "Address: http://" + location.hostname + "/onvif/device_service. Use the RTSP username and password.";
    }
  });
}

async function question(id, on) {
  if (id === "ssh" && on)
    return ask("Turn on SSH?", "Anyone on your network with this camera's password will be able to control it completely.", "Turn on");
  if (id === "rtsp" && !on && state.onvif.on) return ask("Turn off RTSP?", "This turns off ONVIF too.", "Turn off");
  if (id === "web" && !on) {
    let text = "You won't be able to change settings here. To get this page back, hold the SETUP button on the camera for 5 seconds, then set up Wi-Fi again. HomeKit stays paired.";
    const hk = await call("/x/json-everyday.cgi").catch(() => null);
    if (hk && !hk.homekit.paired) text += "\n\nThe camera isn't paired with Apple Home yet. Pair it first.";
    return ask("Turn off this web page?", text, "Turn off");
  }
  return true;
}

async function change(id, input) {
  const on = input.checked;
  if (!(await question(id, on))) {
    input.checked = !on;
    return;
  }
  SERVICES.forEach(([x]) => { $(x).disabled = true; });
  say($("x-" + id), on ? "Turning on…" : "Turning off…");
  try {
    const d = await call(API, { service: id, on });
    if (id === "web" && !on) {
      say($("x-web"), "");
      say($("n-list"), "The web page is now off. HomeKit keeps working. You can close this window.");
      return;
    }
    render(d);
  } catch (e) {
    await load();
    say($("x-" + id), e.message, true);
  }
}

async function load() {
  try {
    render(await call(API));
  } catch (e) {
    say($("n-list"), e.message, true);
  }
}
load();
