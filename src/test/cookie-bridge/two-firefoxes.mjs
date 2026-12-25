// Runs two headless Firefoxes with the bridge's Firefox half, each with its own
// profile, home and host.py, on one shared folder, and checks that sign-ins move
// between them. Each part stands alone, so they can run side by side.
// Usage: node two-firefoxes.mjs <firefox binary> <bridge folder> <work folder> <part>
// with a part of meet, change, tamper, restart or upgrade. It needs Playwright's
// Firefox, and no command sandbox around it, which would stop Firefox's child
// processes. sync-1-5.js is the script of the add-on's version 1.5, unchanged, for
// the upgrade part.

import { spawn } from "node:child_process";
import { chmodSync, cpSync, existsSync, mkdirSync, readFileSync, readdirSync, statSync, writeFileSync } from "node:fs";
import { createConnection } from "node:net";
import { join } from "node:path";

const [binary, bridge, base, part] = process.argv.slice(2);
const work = join(base, part);
const shared = join(work, "misc", ".cookie-bridge");
mkdirSync(join(work, "misc"), { recursive: true });
const sleep = (ms) => new Promise((done) => setTimeout(done, ms));
const YEAR = Math.floor(Date.now() / 1000) + 300 * 86400;

class Firefox {
  constructor(name) {
    this.name = name;
    this.home = join(work, name);
    this.run = join(this.home, "run");
    this.addon = join(bridge, "firefox");
    const hosts = join(this.home, "Library/Application Support/Mozilla/NativeMessagingHosts");
    for (const dir of [hosts, this.run, join(this.home, "profile")]) mkdirSync(dir, { recursive: true });
    writeFileSync(join(this.run, "device"), `${name}\n`);
    chmodSync(join(bridge, "host.py"), 0o755);
    writeFileSync(join(hosts, "cookie_bridge.json"), JSON.stringify({
      name: "cookie_bridge", description: "test", path: join(bridge, "host.py"), type: "stdio",
      allowed_extensions: ["@cookie-bridge-4"],
    }));
    writeFileSync(join(this.home, "profile", "user.js"), [
      'user_pref("remote.prefs.recommended", true);',
      'user_pref("xpinstall.signatures.required", false);',
      'user_pref("browser.shell.checkDefaultBrowser", false);',
      'user_pref("extensions.webextensions.keepStorageOnUninstall", true);',
      'user_pref("extensions.webextensions.keepUuidOnUninstall", true);',
      'user_pref("devtools.console.stdout.content", true);',
    ].join("\n"));
  }

  async start() {
    this.process = spawn(binary, ["-headless", "-no-remote", "-profile", join(this.home, "profile"), "--remote-debugging-port", "0"], {
      env: { ...process.env, HOME: this.home, CFFIXED_USER_HOME: this.home, MOZ_HEADLESS: "1", MOZ_DISABLE_CONTENT_SANDBOX: "1",
        MOZ_CRASHREPORTER_DISABLE: "1", COOKIE_BRIDGE_SOCKET: join(this.run, "bridge.sock"), COOKIE_BRIDGE_SYNC: shared },
    });
    this.output = "";
    const address = await new Promise((resolve, reject) => {
      const read = (data) => {
        this.output += data;
        const found = this.output.match(/WebDriver BiDi listening on (ws:\S+)/);
        if (found) resolve(found[1]);
      };
      this.process.stderr.on("data", read);
      this.process.stdout.on("data", read);
      this.process.on("exit", (code) => reject(new Error(`${this.name} exited ${code}: ${this.output.slice(-1500)}`)));
      setTimeout(() => reject(new Error(`${this.name} gave no address: ${this.output.slice(-1500)}`)), 60_000).unref();
    });
    this.socket = new WebSocket(`${address}/session`);
    await new Promise((resolve, reject) => { this.socket.onopen = resolve; this.socket.onerror = reject; });
    this.calls = new Map();
    this.socket.onmessage = ({ data }) => {
      const message = JSON.parse(data);
      const call = this.calls.get(message.id);
      if (!call) return;
      this.calls.delete(message.id);
      message.type === "error" ? call.reject(new Error(`${message.error}: ${message.message}`)) : call.resolve(message.result);
    };
    await this.call("session.new", { capabilities: {} });
    if (!this.bare) await this.install();
  }

  // Loaded for this run only, since it is unsigned; user.js keeps its storage.
  install() {
    return this.call("webExtension.install", { extensionData: { type: "path", path: this.addon } });
  }

  call(method, params) {
    const id = (this.last = (this.last ?? 0) + 1);
    this.socket.send(JSON.stringify({ id, method, params }));
    return new Promise((resolve, reject) => this.calls.set(id, { resolve, reject }));
  }

  set(domain, name, value, { httpOnly = true, expiry = YEAR } = {}) {
    const cookie = { domain, name, value: { type: "string", value }, httpOnly, secure: true, path: "/", sameSite: "lax" };
    if (expiry) cookie.expiry = expiry;
    return this.call("storage.setCookie", { cookie });
  }

  remove(domain, name) {
    return this.call("storage.deleteCookies", { filter: { domain, name } });
  }

  async get(domain, name) {
    const { cookies } = await this.call("storage.getCookies", { filter: { domain, name } });
    return cookies[0]?.value.value ?? null;
  }

  async stop() {
    const ended = new Promise((done) => this.process.once("exit", done));
    this.call("browser.close", {}).catch(() => {});
    await Promise.race([ended, sleep(10_000)]);
    if (this.process.exitCode === null) this.process.kill("SIGKILL");
    this.process = null;
  }

  log() {
    const path = join(this.run, "sync.log");
    return existsSync(path) ? readFileSync(path, "utf8") : "(no sync.log)";
  }
}

let failed = 0;
const check = (what, got, want) => {
  const ok = got === want;
  if (!ok) failed++;
  console.log(`${ok ? "ok  " : "FAIL"} ${what}${ok ? "" : `: got ${got}, want ${want}`}`);
};
const until = async (read, want, ms = 20_000) => {
  const end = Date.now() + ms;
  let got;
  while ((got = await read()) !== want && Date.now() < end) await sleep(500);
  return got;
};
const settle = () => sleep(8_000);

const mac = new Firefox("mac");
const pc = new Firefox("pc");
const all = [mac, pc];
process.on("exit", () => all.forEach((one) => one.process?.kill("SIGKILL")));

const files = (name) => readdirSync(join(shared, name)).filter((file) => file !== "key");
const stamps = () => JSON.stringify(["mac", "pc"].map((name) => files(name).map((file) => statSync(join(shared, name, file)).mtimeMs)));

// The cookies one of the two lacks or holds with another value, as "domain name".
async function missing(one, cookies) {
  const wrong = [];
  for (const [at, value] of Object.entries(cookies)) if ((await one.get(...at.split(" "))) !== value) wrong.push(at);
  return wrong.join();
}

// Both running and paired, with one sign-in each has taken from the other.
async function pair() {
  await Promise.all([mac.start(), pc.start()]);
  await Promise.all([mac.set(".from-mac.com", "session", "m1"), pc.set(".from-pc.co.uk", "session", "c1")]);
  check("a sign-in only the Mac had reaches the desktop", await until(() => pc.get(".from-mac.com", "session"), "m1"), "m1");
  check("a sign-in only the desktop had reaches the Mac", await until(() => mac.get(".from-pc.co.uk", "session"), "c1"), "c1");
}

const parts = {
  // Two computers with sign-ins of their own see each other for the first time.
  async meet() {
    await mac.start();
    await mac.set(".only-mac.com", "session", "m1");
    await mac.set(".only-mac.com", "cf_clearance", "bot");
    await mac.set(".only-mac.com", "until-close", "s1", { expiry: 0 });
    await mac.set(".both-in.com", "session", "mac-own");
    await mac.set(".anon-on-pc.com", "session", "m-in");
    await mac.set(".anon-on-pc.com", "user", "m-user");
    await mac.set("accounts.google.com", "SID", "g1");
    await mac.set("mail.proton.me", "AUTH-x", "p1");
    await mac.set("localhost", "dev", "d1");
    await mac.set("one.apart.com", "session", "one-1");
    await mac.set("one.fewer-on-mac.com", "session", "m1");
    for (const name of ["session", "user"]) await mac.set(".fewer-on-pc.com", name, "m1");
    await mac.set(".parent.com", "session", "mac-own");
    await mac.set("one.parent.com", "session", "m1");
    await mac.set(".lacks.com", "mac-session", "m1");
    for (const at of [".span.com user", ".span.com session", "www.span.com session"]) await mac.set(...at.split(" "), "m-in");
    for (const at of [".split.com user", ".split.com session", "www.split.com session"]) await mac.set(...at.split(" "), "mac-own");
    await mac.set(".theme.com", "theme", "mac-own", { httpOnly: false });
    await mac.set(".left.com", "session", "mac-own");
    await settle();
    check("nothing but the key is written before they meet", readdirSync(join(shared, "mac")).join(), "key");
    // The desktop's sign-ins are there before its add-on is.
    pc.bare = true;
    await pc.start();
    await pc.set(".both-in.com", "session", "pc-own");
    await pc.set(".anon-on-pc.com", "session", "anonymous");
    await pc.set(".only-pc.co.uk", "session", "c1");
    await pc.set("two.apart.com", "session", "two-1");
    for (const name of ["session", "user"]) await pc.set(".fewer-on-mac.com", name, "c1");
    await pc.set("one.fewer-on-pc.com", "session", "c1");
    await pc.set(".parent.com", "session", "pc-own");
    await pc.set("two.parent.com", "session", "c1");
    for (const name of ["pc-session", "pc-user"]) await pc.set(".lacks.com", name, "c1");
    for (const at of [".span.com session", "www.span.com session"]) await pc.set(...at.split(" "), "anonymous");
    for (const at of [".split.com session", "www.split.com session", "www.split.com user", "www.split.com device"]) {
      await pc.set(...at.split(" "), "pc-own");
    }
    for (const name of ["theme", "banner"]) await pc.set(".theme.com", name, "pc-own", { httpOnly: false });
    await pc.set(".left.com", "session", "pc-own");
    await pc.install();
    check("a sign-in only the Mac had reaches the desktop", await until(() => pc.get(".only-mac.com", "session"), "m1"), "m1");
    check("a sign-in only the desktop had reaches the Mac", await until(() => mac.get(".only-pc.co.uk", "session"), "c1"), "c1");
    check("a signed-in jar replaces an anonymous one", await until(() => pc.get(".anon-on-pc.com", "session"), "m-in"), "m-in");
    check("and brings its other cookie", await pc.get(".anon-on-pc.com", "user"), "m-user");
    await settle();
    check("signed in on both, the Mac keeps its own", await mac.get(".both-in.com", "session"), "mac-own");
    check("signed in on both, the desktop keeps its own", await pc.get(".both-in.com", "session"), "pc-own");
    check("the signed-in jar stays on the Mac", await mac.get(".anon-on-pc.com", "session"), "m-in");
    check("Google stays", await pc.get("accounts.google.com", "SID"), null);
    check("Proton stays", await pc.get("mail.proton.me", "AUTH-x"), null);
    check("localhost stays", await pc.get("localhost", "dev"), null);
    check("a bot check stays", await pc.get(".only-mac.com", "cf_clearance"), null);
    check("a cookie that ends with the browser stays", await pc.get(".only-mac.com", "until-close"), null);

    const both = async (what, cookies) => {
      check(`${what}: the Mac holds both`, await missing(mac, cookies), "");
      check(`${what}: the desktop holds both`, await missing(pc, cookies), "");
    };
    await both("signed in on one subdomain each", { "one.apart.com session": "one-1", "two.apart.com session": "two-1" });
    await both("fewer sign-in cookies on the Mac", { "one.fewer-on-mac.com session": "m1", ".fewer-on-mac.com session": "c1" });
    await both("fewer sign-in cookies on the desktop", { ".fewer-on-pc.com session": "m1", "one.fewer-on-pc.com session": "c1" });
    await both("both signed in on the parent domain", { "one.parent.com session": "m1", "two.parent.com session": "c1" });
    check("there the Mac keeps its own on the parent", await mac.get(".parent.com", "session"), "mac-own");
    check("and the desktop its own", await pc.get(".parent.com", "session"), "pc-own");
    check("a sign-in cookie the fuller jar lacks is kept", await mac.get(".lacks.com", "mac-session"), "m1");
    const spanned = { ".span.com session": "m-in", ".span.com user": "m-in", "www.span.com session": "m-in" };
    check("a sign-in that spans two hosts arrives whole", await missing(pc, spanned), "");
    check("fuller on one host each, the Mac keeps its own", await mac.get(".split.com", "session"), "mac-own");
    check("fuller on one host each, the desktop keeps its own", await pc.get("www.split.com", "session"), "pc-own");
    const before = stamps();
    await sleep(10_000);
    check("no file is written once they have met", stamps() === before, true);

    await pc.remove(".theme.com", "banner");
    await pc.remove(".left.com", "session");
    await settle();
    await mac.set(".theme.com", "session", "m1");
    await mac.set(".left.com", "session", "m2");
    await mac.set("www.left.com", "session", "m1");
    await pc.set("one.apart.com", "session", "one-2");
    await mac.set("two.apart.com", "session", "two-2");
    check("a renewal on the desktop of the Mac's reaches the Mac", await until(() => mac.get("one.apart.com", "session"), "one-2"), "one-2");
    check("a renewal on the Mac of the desktop's reaches the desktop", await until(() => pc.get("two.apart.com", "session"), "two-2"), "two-2");
    check("removing another cookie than a sign-in's keeps no sign-in out", await until(() => pc.get(".theme.com", "session"), "m1"), "m1");
    check("signed out of one host, a sign-in on another still arrives", await until(() => pc.get("www.left.com", "session"), "m1"), "m1");
    check("and the one signed out of stays so", await pc.get(".left.com", "session"), null);
  },

  async change() {
    await pair();
    await pc.set(".from-mac.com", "session", "m2");
    check("a renewal on the desktop reaches the Mac", await until(() => mac.get(".from-mac.com", "session"), "m2"), "m2");
    await mac.set(".from-mac.com", "session", "m3");
    check("a renewal back reaches the desktop", await until(() => pc.get(".from-mac.com", "session"), "m3"), "m3");
    await settle();
    const before = stamps();
    await sleep(10_000);
    check("no file is written while nothing changes", stamps() === before, true);
    const all = ["mac", "pc"].flatMap((name) => files(name).map((file) => join(shared, name, file)));
    const readable = all.filter((file) => /from-mac|session|m3/.test(Buffer.from(readFileSync(file, "utf8"), "base64").toString("latin1") + file));
    check(`of the ${all.length} sealed files, those that show a site or a value`, readable.length, 0);
    await mac.remove(".from-pc.co.uk", "session");
    check("a sign-out on the Mac reaches the desktop", await until(() => pc.get(".from-pc.co.uk", "session"), null), null);
    writeFileSync(join(shared, "skip.txt"), "# sites to leave out\nfrom-mac.com\n");
    await sleep(6_000);
    await mac.set(".from-mac.com", "session", "m4");
    await settle();
    check("a site in skip.txt stays", await pc.get(".from-mac.com", "session"), "m3");
  },

  async tamper() {
    await pair();
    await pc.set(".second.com", "session", "c2");
    await until(async () => files("pc").length >= 2, true);
    const [one, two] = files("pc");
    const kept = readFileSync(join(shared, "pc", one), "utf8");
    writeFileSync(join(shared, "pc", one), readFileSync(join(shared, "pc", two), "utf8"));
    check("a file under another's name is refused", await until(async () => /refused a file/.test(mac.log()), true), true);
    writeFileSync(join(shared, "pc", one), kept);
    const key = readFileSync(join(shared, "pc", "key"), "utf8");
    writeFileSync(join(shared, "pc", "key"), readFileSync(join(shared, "mac", "key"), "utf8"));
    check("another key is refused", await until(async () => /refused another key/.test(mac.log()), true), true);
    writeFileSync(join(shared, "pc", "key"), key);
    await pc.set(".from-mac.com", "session", "m2");
    check("the sync goes on after both", await until(() => mac.get(".from-mac.com", "session"), "m2"), "m2");
  },

  // The desktop is off while the Mac goes on, and the other way round.
  async restart() {
    await pair();
    await settle();
    await pc.stop();
    await mac.set(".from-mac.com", "session", "m2");
    await mac.set(".while-off.com", "session", "w1");
    await mac.remove(".from-pc.co.uk", "session");
    await mac.set(".kept-out.com", "session", "k1");
    await mac.set(".www.kept-out.com", "session", "k2");
    await mac.set(".not-kept-out.com", "session", "n1");
    writeFileSync(join(pc.run, "keep-out.txt"), "kept-out.com\n");
    await settle();
    await pc.start();
    check("a renewal made while the desktop was off arrives", await until(() => pc.get(".from-mac.com", "session"), "m2"), "m2");
    check("a sign-in made while it was off arrives", await until(() => pc.get(".while-off.com", "session"), "w1"), "w1");
    check("a sign-out made while it was off arrives", await until(() => pc.get(".from-pc.co.uk", "session"), null), null);
    await pc.set(".from-mac.com", "session", "m3");
    check("the desktop's own renewals go out after a restart", await until(() => mac.get(".from-mac.com", "session"), "m3"), "m3");
    check("a site in keep-out.txt is in this Firefox", await until(() => pc.get(".www.kept-out.com", "session"), "k2"), "k2");
    check("and so is one with a longer name", await until(() => pc.get(".not-kept-out.com", "session"), "n1"), "n1");
    // Chrome's half of the bridge still gets what this Firefox holds.
    const line = await new Promise((resolve) => {
      const client = createConnection(join(pc.run, "bridge.sock"));
      let text = "";
      client.on("data", (data) => (text += data));
      client.on("error", (error) => resolve(String(error)));
      setTimeout(() => { client.destroy(); resolve(text); }, 1_500);
    });
    check("Chrome's half is still served, the synced cookie included", /"while-off\.com"|"\.while-off\.com"/.test(line) && /"synced":\s*true/.test(line), true);
    check("a site in keep-out.txt does not reach it", /"\.(www\.)?kept-out\.com"/.test(line), false);
    check("one with a longer name does", /"\.not-kept-out\.com"/.test(line), true);
    check("and gets no sync message", /"sync"/.test(line), false);
  },

  // Both have met on 1.5. The Mac gets the new version while its Firefox runs, the
  // desktop later, at a start of its own.
  async upgrade() {
    const old = join(work, "firefox-1-5");
    cpSync(join(bridge, "firefox"), old, { recursive: true });
    cpSync(join(import.meta.dirname, "sync-1-5.js"), join(old, "sync.js"));
    const manifest = JSON.parse(readFileSync(join(old, "manifest.json"), "utf8"));
    writeFileSync(join(old, "manifest.json"), JSON.stringify({ ...manifest, version: "1.5" }));
    for (const one of all) one.addon = old;
    await pair();
    await Promise.all([
      mac.set("one.blocked.com", "session", "one-1"), pc.set("two.blocked.com", "session", "two-1"),
      mac.set(".left.com", "session", "mac-own"), pc.set(".left.com", "session", "pc-own"),
      mac.set(".ended.com", "session", "e1"),
    ]);
    check("a third sign-in reaches the desktop on 1.5", await until(() => pc.get(".ended.com", "session"), "e1"), "e1");
    await settle();
    check("1.5 keeps the Mac's subdomain sign-in from the desktop", await pc.get("one.blocked.com", "session"), null);
    check("and the desktop's from the Mac", await mac.get("two.blocked.com", "session"), null);
    await pc.remove(".left.com", "session");
    await settle();

    const sealed = () => Object.fromEntries(files("mac").map((file) => [file, readFileSync(join(shared, "mac", file), "utf8")]));
    const first = sealed();
    mac.addon = join(bridge, "firefox");
    await mac.install();
    await settle();
    const second = sealed();
    check("the upgraded Mac writes no file under a new name", Object.keys(second).sort().join(), Object.keys(first).sort().join());
    check("and each of its files again", Object.keys(first).filter((file) => first[file] === second[file]).length, 0);
    await mac.set(".from-pc.co.uk", "session", "c2");
    await mac.set(".from-mac.com", "user", "u1");
    await mac.remove(".ended.com", "session");
    await pc.set(".from-mac.com", "session", "m2");
    await settle();
    check("the desktop on 1.5 refuses the Mac's files", /refused a file/.test(pc.log()), true);
    const onPc = { ".from-mac.com session": "m2", ".from-mac.com user": null, ".from-pc.co.uk session": "c1", ".ended.com session": "e1",
      "two.blocked.com session": "two-1" };
    check("and keeps what it had", await missing(pc, onPc), "");
    const onMac = { ".from-mac.com session": "m1", ".from-pc.co.uk session": "c2", "one.blocked.com session": "one-1", ".left.com session": "mac-own" };
    check("the upgraded Mac keeps what it had", await missing(mac, onMac), "");

    await pc.stop();
    pc.addon = join(bridge, "firefox");
    await pc.start();
    check("the desktop upgraded too, the Mac's subdomain sign-in arrives", await until(() => pc.get("one.blocked.com", "session"), "one-1"), "one-1");
    check("and the desktop's on the Mac", await until(() => mac.get("two.blocked.com", "session"), "two-1"), "two-1");
    check("a renewal the Mac made in between arrives", await until(() => pc.get(".from-pc.co.uk", "session"), "c2"), "c2");
    check("and one the desktop made", await until(() => mac.get(".from-mac.com", "session"), "m2"), "m2");
    check("and a cookie new in between", await until(() => pc.get(".from-mac.com", "user"), "u1"), "u1");
    check("and a sign-out", await until(() => pc.get(".ended.com", "session"), null), null);
    await settle();
    const held = { ".from-mac.com session": "m2", ".from-mac.com user": "u1", ".from-pc.co.uk session": "c2", "one.blocked.com session": "one-1",
      "two.blocked.com session": "two-1" };
    check("nothing is lost on the Mac", await missing(mac, { ...held, ".left.com session": "mac-own" }), "");
    check("nor on the desktop, and what it left on 1.5 stays so", await missing(pc, { ...held, ".left.com session": null }), "");

    await Promise.all([
      pc.set("one.blocked.com", "session", "one-2"), mac.set("two.blocked.com", "session", "two-2"),
      pc.set(".from-pc.co.uk", "session", "c3"), mac.set(".from-mac.com", "session", "m3"),
    ]);
    await settle();
    const renewed = { ".from-mac.com session": "m3", ".from-pc.co.uk session": "c3", "one.blocked.com session": "one-2", "two.blocked.com session": "two-2" };
    check("later renewals reach the Mac", await until(() => missing(mac, renewed), ""), "");
    check("and the desktop", await until(() => missing(pc, renewed), ""), "");
    check("neither paired again", all.map((one) => one.log().match(/paired with/g)?.length).join(), "1,1");
    await settle();
    const before = stamps();
    await mac.stop();
    await mac.start();
    await settle();
    check("a restart after the upgrade writes no file again", stamps() === before, true);
  },
};

try {
  await parts[part]();
} catch (error) {
  failed++;
  console.log("FAIL", error.message);
} finally {
  console.log("--- mac sync.log\n" + mac.log() + "--- pc sync.log\n" + pc.log());
  for (const one of all) {
    const lines = (one.output ?? "").split("\n").filter((line) => /cookie.?(sync|bridge)|sync\.js|background\.js|cookie_bridge/i.test(line));
    if (lines.length) console.log(`--- ${one.name} console\n${lines.slice(0, 20).join("\n")}`);
  }
}
console.log(failed ? `${part}: ${failed} failed` : `${part}: all passed`);
process.exit(failed ? 1 : 0);
