// WiseCam: helpers shared by the Home and Advanced pages.
"use strict";
const $ = (id) => document.getElementById(id);
const LOGIN = "/login.html";

// Ask the camera. Goes to the login page when the login has run out.
async function call(url, body) {
  const stop = new AbortController();
  const timer = setTimeout(() => stop.abort(), 40000);
  let r, d;
  try {
    r = await fetch(url, {
      method: body ? "POST" : "GET",
      headers: { Accept: "application/json", "Content-Type": "application/json" },
      body: body ? JSON.stringify(body) : undefined,
      cache: "no-store",
      signal: stop.signal,
    });
    if (r.status !== 401) d = await r.json();
  } catch (e) {
    throw new Error("The camera didn't answer. Check that it's on, then try again.");
  } finally {
    clearTimeout(timer);
  }
  if (r.status === 401) {
    location.href = LOGIN;
    return new Promise(() => {});
  }
  if (!r.ok || d.error) throw new Error((d.error && d.error.message) || "The camera answered with error " + r.status + ".");
  return d;
}

// Text travels as base64, so any character is safe on the way.
const b64 = (s) => btoa(String.fromCharCode(...new TextEncoder().encode(s)));

function say(el, text, bad) {
  el.textContent = text || "";
  el.classList.toggle("bad", !!bad);
}

// A yes-or-no question. Nothing happens until the answer.
function ask(title, text, yes) {
  const d = document.createElement("dialog");
  d.innerHTML = '<h2 id="ask-title"></h2><p id="ask-text"></p><div class="actions"><button type="button" value="yes"></button><button type="button" class="second" value="">Cancel</button></div>';
  d.setAttribute("aria-labelledby", "ask-title");
  d.setAttribute("aria-describedby", "ask-text");
  d.querySelector("h2").textContent = title;
  d.querySelector("p").textContent = text;
  const [ok, cancel] = d.querySelectorAll("button");
  ok.textContent = yes;
  document.body.append(d);
  return new Promise((done) => {
    ok.onclick = () => d.close("yes");
    cancel.onclick = () => d.close("");
    d.onclose = () => { d.remove(); done(d.returnValue === "yes"); };
    d.showModal();
    cancel.focus();
  });
}
