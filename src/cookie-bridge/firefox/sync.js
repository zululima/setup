// Keeps this Firefox signed in to the sites the user's other computer is
// signed in to, and the other way round. Each site's cookies go, sealed, to
// the native host, which puts them in a folder a file sync carries between the
// two, and the other computer's come back the same way.
// Only a cookie that would outlive a restart of the browser for a day travels,
// so the other computer gets what a restarted browser starts from. Google's
// stay, since a copied session ends, and Proton's, which spends a refresh token
// on use. So do the cookies that show a bot check was passed, which hold for
// one browser only.
// The host adds the sites listed in skip.txt in that folder.
// Files are sealed with AES-256-GCM under a key both computers derive from
// their own key pair and the other's public key. The private key cannot leave
// this browser, and the first public key seen from the other computer is the
// only one trusted until the host is told to forget it.
// A site travels in one file, and each of its hosts has an id. Two computers
// that hold the same one keep the later write of each cookie there, a removal
// included. Two that signed in apart hold different ones, and there a host is
// taken from the other computer when only that one has HttpOnly cookies, the
// kind a sign-in sets, or any cookies at all. The hosts where both have some
// are taken together, since a sign-in can span several, and only from a
// computer that has each of this one's and more; else each keeps its own.

const DAY = 86_400;
const KEEP_REMOVED = 90 * DAY * 1000;
const PUBLISH_MS = 3_000;
const PUBLISH_MAX_MS = 15_000;
const FORMAT = 2;
const FILE = /^[0-9a-f]{32}$/;
const NEVER = /(^|\.)(google\.[a-z.]+|youtube\.com|proton\.me|protonvpn\.com)$/;
const BOT_CHECK =
  /^(cf_clearance|__cf_bm|_cfuvid|datadome|_abck|bm_s[a-z]|ak_bmsc|aws-waf-token|reese84|_px\w*|incap_ses_.*|visid_incap_.*)$/;

// site -> { hosts: { host: { id, out } }, marks: { key: [time, hash, expiry] } },
// hash 0 for a removal
const sites = new Map();
const expected = new Map();
const waiting = new Map();
let skipped = [];
let own = null;
let peer = null;
const unsent = new Set();
let host = null;
let queue = Promise.resolve();

const base64 = (bytes) => {
  let text = "";
  for (const byte of new Uint8Array(bytes)) text += String.fromCharCode(byte);
  return btoa(text);
};
const bytes = (text) => Uint8Array.from(atob(text), (char) => char.charCodeAt(0));
const utf8 = (text) => new TextEncoder().encode(text);

// One change at a time, so a jar is never read while another is written to it.
const inTurn = (work) => (queue = queue.then(work).catch((error) => console.error("cookie sync:", error)));

function siteOf(domain) {
  const site = browser.publicSuffix.getDomain(domain.replace(/^\./, ""));
  if (!site || NEVER.test(site) || skipped.includes(site)) return null;
  return site;
}

const keyOf = (cookie) => `${cookie.domain}|${cookie.path}|${cookie.name}`;
const hostOf = (key) => key.slice(0, key.indexOf("|")).replace(/^\./, "");

const lasts = (cookie) =>
  !cookie.session && cookie.expirationDate > Date.now() / 1000 + DAY && !BOT_CHECK.test(cookie.name);

// Tells a changed value from an unchanged one without storing the value.
function hash(value) {
  let a = 0xdeadbeef;
  let b = 0x41c6ce57;
  for (let i = 0; i < value.length; i++) {
    const code = value.charCodeAt(i);
    a = Math.imul(a ^ code, 2654435761);
    b = Math.imul(b ^ code, 1597334677);
  }
  a = Math.imul(a ^ (a >>> 16), 2246822507) ^ Math.imul(b ^ (b >>> 13), 3266489909);
  b = Math.imul(b ^ (b >>> 16), 2246822507) ^ Math.imul(a ^ (a >>> 13), 3266489909);
  return 4294967296 * (2097151 & b) + (a >>> 0) || 1;
}

async function jar(site) {
  const cookies = await browser.cookies.getAll({ domain: site, storeId: "firefox-default" });
  return cookies.filter((cookie) => lasts(cookie) && siteOf(cookie.domain) === site);
}

const signIns = (cookies) => cookies.filter((cookie) => cookie.httpOnly).map(keyOf);

const save = (site) => browser.storage.local.set({ [`site:${site}`]: sites.get(site) });

function record(site) {
  if (!sites.has(site)) sites.set(site, { hosts: {}, marks: {} });
  return sites.get(site);
}

function hostIn(site, key) {
  const { hosts } = record(site);
  return (hosts[hostOf(key)] ??= { id: crypto.randomUUID(), out: false });
}

function touch(site) {
  const now = Date.now();
  const wait = waiting.get(site) ?? { since: now };
  clearTimeout(wait.timer);
  const delay = Math.max(0, Math.min(PUBLISH_MS, wait.since + PUBLISH_MAX_MS - now));
  wait.timer = setTimeout(() => {
    waiting.delete(site);
    inTurn(() => publish(site));
  }, delay);
  waiting.set(site, wait);
}

// Records a cookie this browser holds; false when nothing about it is new.
function note(site, cookie, time) {
  const { marks } = record(site);
  const key = keyOf(cookie);
  const [, before, expiry] = marks[key] ?? [];
  const now = hash(cookie.value);
  if (before === now && Math.abs(expiry - cookie.expirationDate) < DAY) return false;
  marks[key] = [time, now, Math.floor(cookie.expirationDate)];
  return true;
}

function changed({ removed, cookie, cause }) {
  if (cookie.storeId !== "firefox-default" || cookie.partitionKey) return;
  const site = siteOf(cookie.domain);
  if (!site || (removed && cause !== "explicit")) return;
  const key = keyOf(cookie);
  if (expected.has(key) && expected.get(key) === (removed ? null : cookie.value)) {
    expected.delete(key);
    return;
  }
  if (removed) {
    const mark = sites.get(site)?.marks[key];
    if (!mark?.[1]) return;
    sites.get(site).marks[key] = [Date.now(), 0, 0];
    // Until publish finds another sign-in left on that host.
    if (cookie.httpOnly) hostIn(site, key).out = true;
  } else if (!lasts(cookie) || !note(site, cookie, Date.now())) {
    return;
  }
  touch(site);
}

async function ownKeys() {
  const db = await new Promise((resolve, reject) => {
    const request = indexedDB.open("cookie-sync", 1);
    request.onupgradeneeded = () => request.result.createObjectStore("keys");
    request.onsuccess = () => resolve(request.result);
    request.onerror = () => reject(request.error);
  });
  const store = (mode, use) =>
    new Promise((resolve, reject) => {
      const request = use(db.transaction("keys", mode).objectStore("keys"));
      request.onsuccess = () => resolve(request.result);
      request.onerror = () => reject(request.error);
    });
  let pair = await store("readonly", (keys) => keys.get("own"));
  if (!pair) {
    pair = await crypto.subtle.generateKey({ name: "ECDH", namedCurve: "P-256" }, false, ["deriveBits"]);
    await store("readwrite", (keys) => keys.put(pair, "own"));
  }
  return pair;
}

async function pairWith(device, publicKey) {
  const theirs = await crypto.subtle.importKey(
    "raw", bytes(publicKey), { name: "ECDH", namedCurve: "P-256" }, false, []);
  const bits = await crypto.subtle.deriveBits({ name: "ECDH", public: theirs }, own.pair.privateKey, 256);
  const master = await crypto.subtle.importKey("raw", bits, "HKDF", false, ["deriveKey"]);
  const derive = (info, algorithm, uses) =>
    crypto.subtle.deriveKey(
      { name: "HKDF", hash: "SHA-256", salt: new Uint8Array(32), info: utf8(`cookie-bridge 1 ${info}`) },
      master, algorithm, false, uses);
  peer = {
    device,
    seal: await derive("seal", { name: "AES-GCM", length: 256 }, ["encrypt", "decrypt"]),
    names: await derive("names", { name: "HMAC", hash: "SHA-256", length: 256 }, ["sign"]),
  };
}

// The sender and the file's name are sealed in, so no file can stand in for
// another, and the format, so no version opens a file it would misread.
const bound = (device, name) => utf8(`${FORMAT}/${device}/${name}`);

async function nameOf(site) {
  const mac = new Uint8Array(await crypto.subtle.sign("HMAC", peer.names, utf8(site)));
  return [...mac.slice(0, 16)].map((byte) => byte.toString(16).padStart(2, "0")).join("");
}

const log = (text) => host?.postMessage({ sync: { log: text } });

async function publish(site) {
  const here = sites.get(site);
  if (!here) return;
  const cookies = await jar(site);
  for (const cookie of cookies) {
    const entry = hostIn(site, keyOf(cookie));
    if (cookie.httpOnly) entry.out = false;
  }
  for (const [key, [time, value]] of Object.entries(here.marks)) {
    if (!value && time < Date.now() - KEEP_REMOVED) delete here.marks[key];
  }
  await save(site);
  if (!peer) return;
  if (!host) return unsent.add(site);
  unsent.delete(site);
  const removed = {};
  for (const [key, [time, value]] of Object.entries(here.marks)) if (!value) removed[key] = time;
  const content = {
    site,
    hosts: Object.fromEntries(Object.entries(here.hosts).map(([name, { id }]) => [name, id])),
    cookies: cookies.map((cookie) => ({ ...pick(cookie), time: here.marks[keyOf(cookie)]?.[0] ?? 0 })),
    removed,
  };
  const name = await nameOf(site);
  const iv = crypto.getRandomValues(new Uint8Array(12));
  const sealed = new Uint8Array(await crypto.subtle.encrypt(
    { name: "AES-GCM", iv, additionalData: bound(own.device, name) }, peer.seal, utf8(JSON.stringify(content))));
  const file = new Uint8Array(iv.length + sealed.length);
  file.set(iv);
  file.set(sealed, iv.length);
  host?.postMessage({ sync: { name, data: base64(file) } });
}

async function put(cookie) {
  const key = keyOf(cookie);
  expected.set(key, cookie.value);
  const done = await browser.cookies.set({ ...details(cookie), storeId: "firefox-default" }).catch(() => null);
  if (!done) expected.delete(key);
  return Boolean(done);
}

async function drop(cookie) {
  const key = keyOf(cookie);
  expected.set(key, null);
  const done = await browser.cookies
    .remove({ url: url(cookie), name: cookie.name, storeId: "firefox-default" })
    .catch(() => null);
  if (!done) expected.delete(key);
}

// The hosts whose cookies the other computer's replace here.
function toTake(here, hosts, mine, theirs) {
  const on = (cookies, name) => cookies.filter((cookie) => hostOf(keyOf(cookie)) === name);
  const apart = Object.keys(hosts).filter((name) => here.hosts[name]?.id !== hosts[name]);
  const contested = apart.filter((name) => signIns(on(mine, name)).length && signIns(on(theirs, name)).length);
  const held = contested.flatMap((name) => signIns(on(mine, name)));
  const offered = contested.flatMap((name) => signIns(on(theirs, name)));
  const more = offered.length > held.length && held.every((key) => offered.includes(key));
  return apart.filter((name) => {
    if (contested.includes(name)) return more;
    // A host signed out of here stays so until it is signed in to here again.
    if (here.hosts[name]?.out) return false;
    return signIns(on(theirs, name)).length || (on(theirs, name).length && !on(mine, name).length);
  });
}

async function merge({ site, hosts, cookies, removed }) {
  if (siteOf(site) !== site) return;
  const now = Date.now();
  const theirs = cookies.filter((cookie) => lasts(cookie) && siteOf(cookie.domain) === site);
  const mine = await jar(site);
  const here = sites.get(site) ?? { hosts: {}, marks: {} };
  const { marks } = here;
  const held = new Map(mine.map((cookie) => [keyOf(cookie), cookie]));
  const taken = new Set(toTake(here, hosts, mine, theirs));
  if (taken.size) {
    const kept = new Set(theirs.map(keyOf));
    for (const [key, cookie] of held) {
      if (!taken.has(hostOf(key))) continue;
      if (!kept.has(key)) await drop(cookie);
      held.delete(key);
    }
    for (const key of Object.keys(marks)) if (taken.has(hostOf(key))) delete marks[key];
    for (const name of taken) here.hosts[name] = { id: hosts[name], out: false };
    sites.set(site, here);
  }
  const shared = new Set(Object.keys(hosts).filter((name) => here.hosts[name]?.id === hosts[name]));
  // A change made here a moment ago, whose event still waits its turn, stands.
  const fresh = (key) => held.has(key) && hash(held.get(key).value) !== marks[key]?.[1];
  const stands = (key, at) => !shared.has(hostOf(key)) || at <= (marks[key]?.[0] ?? -1) || fresh(key);
  let written = 0;
  for (const { time, ...cookie } of theirs) {
    const key = keyOf(cookie);
    const at = Math.min(time, now);
    if (stands(key, at) || !(await put(cookie))) continue;
    marks[key] = [at, hash(cookie.value), Math.floor(cookie.expirationDate)];
    written++;
  }
  for (const [key, time] of Object.entries(removed)) {
    const at = Math.min(time, now);
    if (stands(key, at)) continue;
    marks[key] = [at, 0, 0];
    if (!held.has(key)) continue;
    await drop(held.get(key));
    written++;
  }
  if (!written && !taken.size) return;
  await save(site);
  log(`cookies taken for one site: ${written}`);
  // The other computer still holds this one's old cookies, which could win later.
  if (taken.size) await publish(site);
}

async function receive({ from, name, data }) {
  if (name === "key") {
    const pinned = (await browser.storage.local.get("peer")).peer;
    if (!pinned) {
      await pairWith(from, data);
      await browser.storage.local.set({ peer: { device: from, key: data } });
      log(`paired with ${from}`);
      for (const site of [...sites.keys()]) await publish(site);
    } else if (pinned.device !== from || pinned.key !== data) {
      log(`refused another key from ${from}`);
    }
    return;
  }
  if (!peer || from !== peer.device || !FILE.test(name)) return;
  const file = bytes(data);
  const opened = await crypto.subtle
    .decrypt({ name: "AES-GCM", iv: file.slice(0, 12), additionalData: bound(from, name) }, peer.seal, file.slice(12))
    .catch(() => null);
  if (!opened) return log("refused a file that does not open");
  const content = JSON.parse(new TextDecoder().decode(opened));
  if ((await nameOf(content.site)) === name) await merge(content);
}

async function restore(device) {
  own = { device, pair: await ownKeys() };
  const stored = await browser.storage.local.get(null);
  for (const [key, { id, out, hosts, marks }] of Object.entries(stored)) {
    if (!key.startsWith("site:")) continue;
    // 1.5 stored one id for all of a site.
    const old = () => Object.fromEntries(Object.keys(marks).map((mark) => [hostOf(mark), { id, out }]));
    sites.set(key.slice(5), { hosts: hosts ?? old(), marks });
  }
  if (stored.peer) await pairWith(stored.peer.device, stored.peer.key);
}

// Cookies that changed while this script was not running count as changed now;
// on the first run ever, every cookie is older than any change.
async function scan() {
  const { started } = await browser.storage.local.get("started");
  const time = started ? Date.now() : 0;
  const news = new Set();
  for (const cookie of await browser.cookies.getAll({ storeId: "firefox-default" })) {
    const site = lasts(cookie) && siteOf(cookie.domain);
    if (site && note(site, cookie, time)) news.add(site);
  }
  for (const site of news) await save(site);
  await browser.storage.local.set({ started: true });
  return news;
}

async function begin({ device, skip, have, forget }) {
  skipped = skip;
  if (!own) await restore(device);
  if (forget) {
    await browser.storage.local.remove("peer");
    peer = null;
  }
  for (const site of [...sites.keys()].filter((name) => !siteOf(name))) {
    // Leaves an empty jar in the file of a site added to skip.txt.
    await publish(site);
    sites.delete(site);
    await browser.storage.local.remove(`site:${site}`);
  }
  const news = await scan();
  const publicKey = await crypto.subtle.exportKey("raw", own.pair.publicKey);
  host?.postMessage({ sync: { name: "key", data: base64(publicKey) } });
  if (!peer) return;
  // Files of another format keep their names, so have does not tell them apart.
  const { format } = await browser.storage.local.get("format");
  const present = new Set(format === FORMAT ? have : []);
  for (const site of [...sites.keys()]) {
    if (news.has(site) || unsent.has(site) || !present.has(await nameOf(site))) await publish(site);
  }
  if (host) await browser.storage.local.set({ format: FORMAT });
}

// background.js calls this for each new port to the host.
function syncOver(port) {
  host = port;
  port.onMessage.addListener(({ sync }) => {
    if (sync?.device) inTurn(() => begin(sync));
    else if (sync?.from) inTurn(() => receive(sync));
  });
  port.onDisconnect.addListener(() => (host = null));
  port.postMessage({ sync: { hello: true } });
}

browser.cookies.onChanged.addListener((change) => inTurn(() => own && changed(change)));
