// Sets in Chrome the cookies that Firefox's half in ../firefox sends through
// the native host ../host.py, and removes the ones signed out of there. The
// host waits for Firefox while it is closed, so the port stays open and keeps
// this worker running; the alarm reconnects after the host stops.
// Proton's session cookies also go back to Firefox, and either way the copy
// that expires later wins, since Proton spends a refresh token on use.
// Each site's localStorage from Firefox waits in session storage for
// storage.js to put it into that site's pages.
// ../front-tab makes a tab the one its window shows, without raising Chrome.
// The archive-files mod ungroups tabs before closing them, since a saved group
// whose last tab is closed stays saved and one whose last tab leaves is deleted,
// and opens a New Tab page, the one page that shows the bookmarks bar's saved
// groups, since a tab opened through AppleScript brings Chrome to the front.
// ../close-tabs closes a session's tabs the same way, and loads about:blank in
// a window's last tab rather than closing it, so Chrome keeps running.
// Chrome keeps running its cached copy of this worker, through restarts and a
// new version in the manifest alike, until the Reload button of this extension
// on chrome://extensions is pressed. On macOS Chrome loads this folder's copy
// in ~/Applications/cookie-bridge-chrome, since its folder picker cannot open
// ~/.claude, so an edit here is copied there before that reload.

const HOST = "cookie_bridge";
const PROTON = /(^|\.)proton\.me$/;

let port = null;

function connect() {
  if (port) return;
  port = chrome.runtime.connectNative(HOST);
  port.onMessage.addListener(apply);
  port.onDisconnect.addListener(() => {
    console.error(chrome.runtime.lastError?.message);
    port = null;
  });
}

const url = (cookie) =>
  `${cookie.secure ? "https" : "http"}://${cookie.domain.replace(/^\./, "")}${cookie.path}`;

const protonSession = (cookie) => PROTON.test(cookie.domain) && /^(AUTH|REFRESH)-/.test(cookie.name);

const pick = ({ name, value, domain, hostOnly, path, secure, httpOnly, sameSite, session, expirationDate }) =>
  ({ name, value, domain, hostOnly, path, secure, httpOnly, sameSite, session, expirationDate });

function details(cookie) {
  const set = {
    url: url(cookie),
    name: cookie.name,
    value: cookie.value,
    path: cookie.path,
    secure: cookie.secure,
    httpOnly: cookie.httpOnly,
    // Chrome refuses SameSite=None on a cookie that is not Secure.
    sameSite: cookie.sameSite === "no_restriction" && !cookie.secure ? "unspecified" : cookie.sameSite,
  };
  if (!cookie.hostOnly) set.domain = cookie.domain;
  if (!cookie.session) set.expirationDate = cookie.expirationDate;
  return set;
}

async function newer(cookie) {
  const current = await chrome.cookies.get({ url: url(cookie), name: cookie.name }).catch(() => null);
  if (!current) return true;
  if (current.value === cookie.value) return false;
  return !(current.expirationDate && cookie.expirationDate && current.expirationDate > cookie.expirationDate);
}

async function keep({ origin, items }) {
  await chrome.storage.session.set({ [origin]: items }).catch(console.warn);
  // A match pattern cannot name a port, so tabs are matched by origin here.
  const { protocol, hostname } = new URL(origin);
  for (const tab of await chrome.tabs.query({ url: `${protocol}//${hostname}/*` }).catch(() => [])) {
    if (new URL(tab.url).origin === origin) chrome.tabs.sendMessage(tab.id, items).catch(() => null);
  }
}

async function sendProtonSessions() {
  const cookies = (await chrome.cookies.getAll({ domain: "proton.me" })).filter(protonSession);
  if (cookies.length) port?.postMessage({ set: cookies.map(pick) });
}

async function close(ids) {
  const tabs = (await Promise.all(ids.map((id) => chrome.tabs.get(id).catch(() => null)))).filter(Boolean);
  await Promise.all(tabs.map((tab) => chrome.tabs.ungroup(tab.id).catch(() => null)));
  const kept = [];
  for (const windowId of new Set(tabs.map((tab) => tab.windowId))) {
    const open = await chrome.tabs.query({ windowId }).catch(() => []);
    if (open.length && open.every((tab) => ids.includes(tab.id))) kept.push(open[0].id);
  }
  await Promise.all(kept.map((id) => chrome.tabs.update(id, { url: "about:blank" }).catch(() => null)));
  const closing = tabs.map((tab) => tab.id).filter((id) => !kept.includes(id));
  if (closing.length) await chrome.tabs.remove(closing).catch(() => null);
}

async function apply(message) {
  if (message.front) return chrome.tabs.update(message.front, { active: true }).catch(() => null);
  if (message.ungroup) return Promise.all(message.ungroup.map((id) => chrome.tabs.ungroup(id).catch(() => null)));
  if (message.close) return close(message.close);
  if (message.newtab) return chrome.tabs.create({ windowId: message.newtab, active: true }).catch(() => null);
  if (message.synced) return sendProtonSessions();
  if (message.storage) return keep(message.storage);
  let refused = 0;
  for (const cookie of message.set ?? []) {
    if (protonSession(cookie) && !(await newer(cookie))) continue;
    if (!(await chrome.cookies.set(details(cookie)).catch(() => null))) refused++;
  }
  for (const cookie of message.remove ?? []) {
    await chrome.cookies.remove({ url: url(cookie), name: cookie.name }).catch(() => null);
  }
  if (refused) console.warn(`${refused} of ${message.set.length} cookies refused`);
}

chrome.cookies.onChanged.addListener(({ removed, cookie }) => {
  if (!removed && protonSession(cookie)) port?.postMessage({ set: [pick(cookie)] });
});

chrome.runtime.onMessage.addListener((message, sender, reply) => {
  chrome.storage.session.get(sender.origin).then((kept) => reply(kept[sender.origin] ?? null));
  return true;
});

chrome.alarms.create("reconnect", { periodInMinutes: 1 });
chrome.alarms.onAlarm.addListener(connect);
chrome.runtime.onStartup.addListener(connect);
connect();
