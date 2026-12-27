// The bar at the top of the detailed pages. The same three pages as on ours;
// everything else is a link on the Advanced page (/advanced.html).
(function () {
  "use strict";
  const PAGES = [["/home.html", "Settings"], ["/recordings.html", "Recordings"], ["/advanced.html", "Advanced"]];
  const ROUTER_KEY = "thingino-router";
  const tag = document.documentElement.dataset.assetTs;
  const asset = (url) => url + (tag ? "?ts=" + tag : "");

  function build() {
    const nav = document.createElement("nav");
    nav.className = "bar";
    nav.setAttribute("aria-label", "Pages");
    nav.dataset.generatedNav = "true";
    nav.innerHTML = '<a class="brand" href="/home.html"><img src="' + asset("/a/brand.svg") + '" alt="{{name}}"></a>' +
      PAGES.map(([url, name]) => '<a href="' + url + '">' + name + "</a>").join("");
    nav.lastElementChild.setAttribute("aria-current", "page");
    const place = document.querySelector("[data-app-nav], nav[data-generated-nav]");
    if (place) place.replaceWith(nav); else document.body.prepend(nav);
  }

  // Live video in web pages is a service that is off by default. Say so,
  // instead of showing a broken picture.
  function explainPreviewOff() {
    const img = document.getElementById("preview");
    if (!img) return;
    fetch("/x/json-services.cgi", { headers: { Accept: "application/json" } })
      .then((r) => (r.ok ? r.json() : null))
      .then((d) => {
        if (!d || !d.preview || d.preview.running) return;
        const note = document.createElement("div");
        note.className = "alert";
        note.id = "preview-off";
        note.innerHTML = 'Live preview is off. <a href="/advanced.html">Turn it on in Advanced settings</a>';
        img.classList.add("d-none");
        img.before(note);
      })
      .catch(() => {});
  }

  /* Switching pages without loading them again: a setting on the "Web page" page, off by default. */
  function remember(on) {
    try { localStorage.setItem(ROUTER_KEY, on ? "on" : "off"); } catch (e) { /* asked again next time */ }
  }
  function loadRouter() {
    if (document.querySelector("script[data-router-autoload]")) return;
    const s = document.createElement("script");
    s.src = asset("/a/router.js");
    s.dataset.routerAutoload = "true";
    document.head.append(s);
  }
  function router() {
    let stored = null;
    try { stored = localStorage.getItem(ROUTER_KEY); } catch (e) { /* no storage */ }
    if (stored === "on") loadRouter();
    if (stored) return;
    fetch("/x/json-config-webui.cgi", { headers: { Accept: "application/json" } })
      .then((r) => (r.ok ? r.json() : null))
      .then((d) => {
        if (!d) return;
        remember(d.router === true);
        if (d.router === true) loadRouter();
      })
      .catch(() => {});
  }

  function mount() {
    build();
    explainPreviewOff();
    const bar = window.thinginoControlBar;
    if (bar && document.querySelector("[data-app-controls]")) bar.rebuild();
    router();
  }
  if (document.readyState === "loading") document.addEventListener("DOMContentLoaded", mount, { once: true }); else mount();
  window.thinginoNav = { rebuild: build, refresh() {}, rememberRouter: remember, menu: [] };
})();
