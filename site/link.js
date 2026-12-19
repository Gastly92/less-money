// Less Money's Plaid setup page: links,
// reconnects and removes banks through
// the backend's Plaid routes
// (docs/BACKEND.md). Text goes on the
// page only as text, never as HTML.
"use strict";

const tab = sessionStorage;
const $ = (id) =>
  document.getElementById(id);
// The Plaid environment the page shows
// and warns for, from the last list:
// null until one comes back.
let shown = null;

// The app's address and token. The app
// can pass them as #api=…&token=…: a
// fragment never reaches a server. They
// move to this tab's storage and out of
// the address at once.
function settings() {
  const hash = new URLSearchParams(
    location.hash.slice(1));
  const api = address(hash.get("api"));
  if (api && hash.get("token")) {
    tab.setItem("api", api);
    tab.setItem("token", hash.get("token"));
  }
  if (location.hash) {
    history.replaceState(null, "",
      location.pathname + location.search);
  }
  return {
    api: tab.getItem("api"),
    token: tab.getItem("token"),
  };
}

// Only an https origin, nothing after it.
function address(text) {
  try {
    const url = new URL(text);
    return url.protocol === "https:"
      ? url.origin : null;
  } catch {
    return null;
  }
}

function say(text) {
  $("status").textContent = text;
}

// What an error code means to the reader.
const WHY = {
  NOT_CONFIGURED: "Plaid's keys aren't " +
    "set yet: run plaid.sh in Cloud Shell.",
  vault: "The app couldn't open its Key " +
    "Vault. Try again in a few minutes.",
  INVALID_FIELD: "Plaid refused the " +
    "request. Check that this page's " +
    "address is in Plaid's Allowed " +
    "redirect URIs.",
  UNREACHABLE: "The app couldn't reach " +
    "Plaid. Try again later.",
  env: "The app has switched Plaid " +
    "environments. Read the note below, " +
    "then tap again.",
};

async function post(path, body) {
  const { api, token } = settings();
  let res;
  try {
    // A token in the body and a text/plain
    // type keep this a simple request:
    // Azure answers a CORS preflight
    // itself, without the headers Safari
    // needs (docs/BACKEND.md).
    // The token is in the body, which a
    // 307 or 308 would carry to wherever
    // it points: follow no redirect.
    res = await fetch(`${api}/api/${path}`, {
      method: "POST",
      cache: "no-store",
      redirect: "error",
      headers: { "Content-Type": "text/plain" },
      body: JSON.stringify({ ...body, token }),
    });
  } catch {
    throw new Error("Couldn't reach the " +
      "app. Check its address.");
  }
  const data = await res.json()
    .catch(() => ({}));
  if (res.status === 401) {
    forget();
    throw new Error("The app refused " +
      "the token. Enter it again.");
  }
  if (!res.ok) {
    const code = data.error || res.status;
    const err = new Error(WHY[code] ||
      `Something went wrong (${code}).`);
    err.code = code;
    throw err;
  }
  return data;
}

// Runs a step, showing what went wrong.
async function step(work) {
  try {
    await work();
  } catch (err) {
    say(err.message);
  }
}

function forget() {
  tab.clear();
  show();
}

// Opens Plaid Link. `back` is this page's
// address when a bank's own sign-in sent
// the browser back here (OAuth).
function launch(token, back) {
  const item = tab.getItem("linkItem");
  const link = Plaid.create({
    token,
    receivedRedirectUri: back || undefined,
    onSuccess: (pub, meta) => step(
      async () => {
        done();
        if (!item) {
          await post("link/exchange", {
            public_token: pub,
            institution:
              meta.institution?.name,
          });
        }
        say(item ? "Reconnected."
          : "Linked.");
        await list();
      }),
    onExit: (err) => {
      done();
      say(err
        ? "Linking didn't finish: " +
          (err.display_message ||
            err.error_code)
        : "Cancelled: nothing changed.");
    },
  });
  link.open();
}

// Forgets the Link session, and the OAuth
// return's details in the address.
function done() {
  tab.removeItem("link");
  tab.removeItem("linkItem");
  if (location.search) {
    history.replaceState(null, "",
      location.pathname);
  }
}

// A new bank, or with `item` that one's
// sign-in again (Plaid's update mode).
// The page sends the environment it
// shows: the app makes no token for
// another, so a stale page can't open
// real banks without its warning. Then
// the list and note update, and it waits
// for another tap.
async function start(item) {
  if (!shown) {
    throw new Error("Still checking the " +
      "app. Try again in a moment.");
  }
  const body = item
    ? { item, env: shown }
    : { env: shown };
  let res;
  try {
    res = await post("link/token", body);
  } catch (err) {
    if (err.code === "env") await list();
    throw err;
  }
  tab.setItem("link", res.link_token);
  tab.setItem("linkItem", item || "");
  launch(res.link_token);
}

function button(text, quiet, work) {
  const b =
    document.createElement("button");
  b.textContent = text;
  if (quiet) b.className = "quiet";
  b.addEventListener("click",
    () => step(work));
  return b;
}

// `live`: real banks, where Plaid has no
// Test reconnecting.
function row(entry, live) {
  const make = (tag) =>
    document.createElement(tag);
  const li = make("li");
  const name = make("div");
  name.textContent = entry.institution ||
    "A linked bank";
  const state = make("div");
  state.className = "state";
  state.textContent = entry.error
    ? "Couldn't check it just now."
    : entry.reconnect
      ? "Needs you to sign in again."
      : "Connected.";
  li.append(name, state);
  if (entry.reconnect) {
    li.append(button("Reconnect", false,
      () => start(entry.item)));
  } else if (!live) {
    // Sandbox only: makes the bank ask
    // for its sign-in again.
    li.append(button("Test reconnecting",
      true, async () => {
        await post("items/reset",
          { item: entry.item });
        await list();
      }));
  }
  li.append(button("Remove", true,
    async () => {
      if (!confirm("Remove this bank? " +
        "The app stops getting its data.")) {
        return;
      }
      await post("items/remove",
        { item: entry.item });
      say("Removed.");
      await list();
    }));
  return li;
}

async function list() {
  const res = await post("items");
  shown = res.env;
  $("add").disabled = false;
  const live = res.env === "production";
  $("items").replaceChildren(
    ...res.items.map(
      (entry) => row(entry, live)));
  $("none").hidden = res.items.length > 0;
  $("sandbox").hidden = live;
  $("live").hidden = !live;
}

// Signed in or not; and if a bank's
// sign-in just sent the browser back,
// pick up Link where it left off.
function show() {
  const { api, token } = settings();
  const ready = Boolean(api && token);
  shown = null;
  $("add").disabled = true;
  $("signin").hidden = ready;
  $("linked").hidden = !ready;
  if (!ready) return;
  const back = new URLSearchParams(
    location.search).has("oauth_state_id");
  const link = tab.getItem("link");
  if (back && link) {
    launch(link, location.href);
  }
  step(list);
}

$("settings").addEventListener("submit",
  (event) => {
    event.preventDefault();
    const api = address($("api").value);
    if (!api) {
      say("The app address must start " +
        "with https://.");
      return;
    }
    tab.setItem("api", api);
    tab.setItem("token",
      $("token").value.trim());
    $("token").value = "";
    say("");
    show();
  });
$("add").addEventListener("click",
  () => step(() => start()));
$("forget").addEventListener("click",
  () => {
    forget();
    say("Forgotten.");
  });

show();
