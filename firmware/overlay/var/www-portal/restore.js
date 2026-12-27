// WiseCam: during first setup, offer the backups on the SD card, or a file.
(function () {
  "use strict";
  const API = "/x/backup.cgi";
  const form = document.getElementById("config-form");
  const box = document.createElement("section");
  box.className = "panel plain";
  box.style.cssText = "padding: 18px; display: grid; gap: 12px";
  form.before(box);
  // The form's review step hides the form. Hide this with it.
  new MutationObserver(() => { box.hidden = form.hidden; })
    .observe(form, { attributes: true, attributeFilter: ["hidden"] });

  function add(tag, text, cls) {
    const el = document.createElement(tag);
    el.textContent = text;
    if (cls) el.className = cls;
    box.append(el);
    return el;
  }
  function button(text, act, cls) {
    const row = add("div", "", "actions");
    const b = document.createElement("button");
    b.textContent = text;
    b.className = cls || "";
    b.type = "button";
    b.onclick = act;
    row.append(b);
    return b;
  }
  const about = (b) => (b.name || "a camera") + (b.date ? ", saved " + b.date.replace("T", " at ") : "");

  async function send(type, body) {
    let r, d;
    try {
      r = await fetch(API, body ? { method: "POST", headers: { "Content-Type": type }, body } : { cache: "no-store" });
      d = await r.json();
    } catch (e) {
      throw new Error("The camera didn't answer. Stay on its Wi-Fi network and try again.");
    }
    if (d.error) throw new Error(d.error.message);
    return d;
  }

  function confirmRestore(b, file) {
    box.replaceChildren();
    add("b", "Restore " + about(b) + "?");
    add("p", b.same
      ? "Everything comes back: Wi-Fi, password, settings and the Apple Home pairing."
      : "This backup is from another camera. Its name, Wi-Fi, password and settings are copied. Add this camera to Apple Home yourself.");
    const note = add("p", "");
    const yes = button("Restore and restart", async () => {
      yes.disabled = no.disabled = true;
      note.textContent = "Restoring…";
      try {
        await send("application/json", JSON.stringify({ do: "restore", file }));
        box.replaceChildren();
        add("b", "Restored");
        add("p", "The camera is restarting and joins the Wi-Fi network from the backup. Log in with the password from the backup.");
        form.hidden = true;
        setTimeout(() => { box.hidden = false; }, 0); // after the watcher above
      } catch (e) {
        yes.disabled = no.disabled = false;
        note.textContent = e.message;
      }
    });
    const no = button("Back", () => start(), "second");
  }

  function chooseFile(problem) {
    const input = document.createElement("input");
    input.type = "file";
    input.hidden = true;
    box.append(input);
    if (location.protocol !== "https:") {
      // This setup network is open, and a backup holds keys. Only send one encrypted.
      const p = add("p", "To restore from a file, open ", "soft");
      const a = document.createElement("a");
      // A phone's sign-in window can be on another name, such as captive.apple.com
      a.href = "https://" + (/^[0-9.]+$/.test(location.hostname) ? location.hostname : "172.16.0.1") + "/";
      a.textContent = a.href;
      p.append(a, " in your normal browser. It warns about the camera's own certificate, which is expected.");
      return;
    }
    const b = button("Choose a backup file", () => input.click(), "second");
    const note = add("p", problem || "", "soft");
    input.onchange = async () => {
      const f = input.files[0];
      if (!f) return;
      b.disabled = true;
      note.textContent = "Checking the file…";
      try {
        if (f.size > 262144) throw new Error("This isn't a camera backup.");
        confirmRestore(await send("application/x-wisecam", f), "upload");
      } catch (e) {
        b.disabled = false;
        input.value = "";
        note.textContent = e.message;
      }
    };
  }

  async function start() {
    let d = { backups: [] };
    try { d = await send(); } catch (e) { /* the form below still works */ }
    box.replaceChildren();
    // This camera's own backups first, newest first
    d.backups.sort((a, b) => b.same - a.same || (b.date > a.date ? 1 : -1));
    add("b", d.backups.length ? "Found a backup on the SD card" : "Have a backup?");
    d.backups.forEach((b) => {
      add("p", about(b) + (b.same ? "" : " (another camera)"));
      button("Use this backup", () => confirmRestore(b, b.file));
    });
    chooseFile();
    if (d.backups.length) add("p", "Or set up the camera from scratch below.", "soft");
  }
  start();
})();
