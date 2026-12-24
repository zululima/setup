// Sends every cookie of Firefox's default store to the native host
// ../host.py, then each change, so Chrome's half in ../chrome sets them too.
// A cookie removed by a sign-out goes as a removal; one that expired or was
// evicted does not, since Chrome drops its own copy then. Partitioned
// cookies, container tabs and private windows stay in Firefox.
// Each site's localStorage, which storage.js reads in the default store's
// tabs, goes along, and Proton's session cookies come back from Chrome, where
// the copy that expires later wins, since Proton spends a refresh token on use.
// sync.js shares the port, for the cookies of the user's other computer.

const HOST = "cookie_bridge";
const BATCH = 500;
const RETRY_MS = 60_000;
const PROTON = /(^|\.)proton\.me$/;

let port = null;
const storage = {};

const pick = ({ name, value, domain, hostOnly, path, secure, httpOnly, sameSite, session, expirationDate }) =>
  ({ name, value, domain, hostOnly, path, secure, httpOnly, sameSite, session, expirationDate });

const protonSession = (cookie) => PROTON.test(cookie.domain) && /^(AUTH|REFRESH)-/.test(cookie.name);

const url = (cookie) =>
  `${cookie.secure ? "https" : "http"}://${cookie.domain.replace(/^\./, "")}${cookie.path}`;

function details(cookie) {
  const set = {
    url: url(cookie),
    name: cookie.name,
    value: cookie.value,
    path: cookie.path,
    secure: cookie.secure,
    httpOnly: cookie.httpOnly,
  };
  if (cookie.sameSite !== "unspecified") set.sameSite = cookie.sameSite;
  if (!cookie.hostOnly) set.domain = cookie.domain;
  if (!cookie.session) set.expirationDate = cookie.expirationDate;
  return set;
}

async function newer(cookie) {
  const current = await browser.cookies.get({ url: url(cookie), name: cookie.name }).catch(() => null);
  if (!current) return true;
  if (current.value === cookie.value) return false;
  return !(current.expirationDate && cookie.expirationDate && current.expirationDate > cookie.expirationDate);
}

async function apply({ set = [] }) {
  for (const cookie of set) {
    if (!protonSession(cookie) || !(await newer(cookie))) continue;
    await browser.cookies.set(details(cookie)).catch(console.error);
  }
}

async function connect() {
  port = browser.runtime.connectNative(HOST);
  port.onMessage.addListener(apply);
  port.onDisconnect.addListener((gone) => {
    console.error(gone.error);
    port = null;
    setTimeout(connect, RETRY_MS);
  });
  syncOver(port);
  const cookies = await browser.cookies.getAll({});
  for (let i = 0; i < cookies.length; i += BATCH) {
    port?.postMessage({ set: cookies.slice(i, i + BATCH).map(pick) });
  }
  for (const [origin, items] of Object.entries(storage)) {
    port?.postMessage({ storage: { origin, items } });
  }
}

browser.cookies.onChanged.addListener(({ removed, cookie, cause }) => {
  if (!port || cookie.storeId !== "firefox-default" || cookie.partitionKey) return;
  if (!removed) port.postMessage({ set: [pick(cookie)] });
  else if (cause === "explicit") port.postMessage({ remove: [pick(cookie)] });
});

browser.runtime.onMessage.addListener(({ items }, sender) => {
  const { origin, protocol } = new URL(sender.url);
  if (sender.tab?.cookieStoreId !== "firefox-default" || !/^https?:$/.test(protocol)) return;
  if (JSON.stringify(storage[origin]) === JSON.stringify(items)) return;
  storage[origin] = items;
  port?.postMessage({ storage: { origin, items } });
});

connect();
