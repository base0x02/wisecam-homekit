// WiseCam Home page: HomeKit status, what is reachable, and the service switches.
(function () {
  "use strict";
  const API = "/x/json-services.cgi";
  const el = (id) => document.getElementById(id);
  const SERVICES = [
    { id: "preview", name: "Live preview", short: "live preview",
      text: "Watch live video in this web page. Useful while you adjust the picture." },
    { id: "rtsp", name: "Video for other apps (RTSP)", short: "RTSP video",
      text: "Lets a recorder or an app such as VLC on your network show the video, with a password. The video itself isn't encrypted." },
    { id: "onvif", name: "Recorder support (ONVIF)", short: "ONVIF",
      text: "Helps network video recorders find and set up the camera. Also turns on RTSP." },
    { id: "ssh", name: "Command line (SSH)", short: "SSH",
      text: "Full control of the camera for experts, with the same password as this page." },
    { id: "web", name: "This web page", short: "this web page",
      text: "Turn this off last, once everything is set up. To get it back, hold the camera's SETUP button for 5 seconds, then set up Wi-Fi again. HomeKit stays paired." },
  ];
  let state = null;
  let homekit = null;

  async function call(url, body) {
    const r = await fetch(url, {
      method: body ? "POST" : "GET",
      headers: { Accept: "application/json", "Content-Type": "application/json" },
      body: body ? JSON.stringify(body) : undefined,
      cache: "no-store",
    });
    const d = await r.json();
    if (!r.ok || d.error) throw new Error((d.error && d.error.message) || "HTTP " + r.status);
    return d;
  }

  function buildList() {
    SERVICES.forEach((s) => {
      const row = document.createElement("div");
      row.className = "wc-row";
      row.innerHTML =
        '<div><label class="fw-bold"></label><div class="text-body-secondary small"></div>' +
        '<div class="small mt-1 wc-extra"></div></div>' +
        '<div class="form-check form-switch p-0 m-0"><input class="form-check-input" type="checkbox" role="switch" disabled></div>';
      const label = row.querySelector("label");
      const input = row.querySelector("input");
      const text = row.querySelector(".text-body-secondary");
      label.textContent = s.name;
      label.htmlFor = input.id = "wc-" + s.id;
      text.textContent = s.text;
      text.id = "wc-text-" + s.id;
      input.setAttribute("aria-describedby", text.id);
      input.addEventListener("change", () => change(s, input));
      row.querySelector(".wc-extra").id = "wc-extra-" + s.id;
      el("wc-list").appendChild(row);
    });
  }

  function render() {
    const on = SERVICES.filter((s) => s.id !== "web" && (state[s.id].on || state[s.id].running));
    const names = ["HomeKit", "this web page", ...on.map((s) => s.short)];
    el("wc-summary").textContent = "On your network, the camera offers " + (on.length ? "" : "only ") +
      names.slice(0, -1).join(", ") + " and " + names[names.length - 1] + ". It doesn't use the internet.";
    SERVICES.forEach((s) => {
      const input = el("wc-" + s.id);
      const extra = el("wc-extra-" + s.id);
      const v = state[s.id];
      input.checked = v.on;
      input.disabled = false;
      extra.textContent = "";
      if (v.on !== v.running) {
        extra.textContent = (v.on ? "On, but not running." : "Off, but still running.") + " Try restarting the camera.";
      } else if (s.id === "preview" && v.on) {
        const a = document.createElement("a");
        a.href = "/preview.html";
        a.textContent = "Open live preview";
        extra.appendChild(a);
      } else if (s.id === "rtsp" && v.on) {
        const url = document.createElement("code");
        url.textContent = "rtsp://" + location.hostname + ":" + v.port + "/" + v.path;
        const show = document.createElement("button");
        show.type = "button";
        show.className = "btn btn-link btn-sm p-0 align-baseline";
        show.textContent = "Show password";
        show.addEventListener("click", () => show.replaceWith(document.createTextNode(v.password)));
        extra.append("Address: ", url, document.createElement("br"), "Username: " + v.username + " · Password: ", show);
      } else if (s.id === "onvif" && v.on) {
        extra.textContent = "Address: http://" + location.hostname + "/onvif/device_service. Use the RTSP username and password.";
      }
    });
  }

  async function change(s, input) {
    const on = input.checked;
    const ask = {
      "ssh:true": "Turn on SSH?\n\nAnyone on your network with this camera's password will be able to control it completely.",
      "rtsp:false": state.onvif.on ? "Turn off RTSP?\n\nThis turns off ONVIF too." : "",
      "web:false": "Turn off this web page?\n\nYou won't be able to change settings here. To get it back, hold the SETUP button on the camera for 5 seconds, then set up Wi-Fi again. HomeKit stays paired." +
        (homekit && homekit.paired ? "" : "\n\nThe camera isn't paired with Apple Home yet. Pair it first."),
    }[s.id + ":" + on];
    // The web UI replaces confirm() with its own dialog, which returns a promise.
    if (ask && !(await confirm(ask))) {
      input.checked = !on;
      return;
    }
    SERVICES.forEach((x) => { el("wc-" + x.id).disabled = true; });
    el("wc-extra-" + s.id).textContent = on ? "Turning on…" : "Turning off…";
    try {
      const d = await call(API, { service: s.id, on });
      if (s.id === "web" && !on) {
        el("wc-summary").textContent = "The web page is now off. HomeKit keeps working. You can close this window.";
        el("wc-extra-web").textContent = "Off.";
        return;
      }
      state = d;
      render();
    } catch (e) {
      showAlert("danger", "That didn't work: " + e.message);
      load();
    }
  }

  function renderHomeKit(d) {
    homekit = d;
    el("wc-hk").textContent = !d.running
      ? "HomeKit isn't running. Open HomeKit settings to restart it."
      : d.paired ? "Paired and running as “" + (d.name || "camera") + "”." : "Ready to add to the Home app.";
    el("wc-pair").classList.toggle("d-none", !d.running || !!d.paired);
    el("wc-show").classList.toggle("d-none", !!d.paired);
    el("wc-code").textContent = d.setup_code || "";
    if (d.setup_payload && typeof qrcode === "function") {
      const qr = qrcode(0, "Q");
      qr.addData(d.setup_payload, "Alphanumeric");
      qr.make();
      el("wc-qr").innerHTML = qr.createSvgTag({ cellSize: 6, margin: 0, scalable: true });
    }
  }

  async function load() {
    try {
      state = await call(API);
      render();
    } catch (e) {
      el("wc-summary").textContent = "Couldn't read the camera's settings: " + e.message;
    }
  }

  el("wc-show").addEventListener("click", () => {
    const hidden = el("wc-setup").classList.toggle("d-none");
    el("wc-show").textContent = hidden ? "Show setup code" : "Hide setup code";
    el("wc-show").setAttribute("aria-expanded", String(!hidden));
  });

  const openAdvanced = () => { if (location.hash === "#advanced") el("advanced").open = true; };
  window.addEventListener("hashchange", openAdvanced);
  openAdvanced();
  buildList();
  load();
  call("/x/json-homekit.cgi").then(renderHomeKit).catch((e) => {
    el("wc-hk").textContent = "Couldn't read the HomeKit status: " + e.message;
  });
})();
