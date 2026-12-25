#!/usr/bin/python3 -I

# Native messaging host cookie_bridge, for both halves of the bridge. Started
# by Firefox's half in firefox/, it keeps the cookies that half sends and
# serves them, then every change, to each client of a Unix socket. Started by
# Chrome's half in chrome/, it reads that socket, waiting for Firefox while it
# is not running, and passes each message on to Chrome. Messages are
# {"set": [cookies]}, {"remove": [cookies]} or {"storage": {origin, items}}.
# No cookie is written to disk, except sealed for the user's other computer:
# {"sync": ...} messages carry files that firefox/sync.js seals and opens
# between Firefox and SYNC, a folder a file sync carries between the two, where
# each computer writes only the folder of its own name. SYNC's parent has to
# exist for that. The host sees neither the key nor what is inside. skip.txt
# in SYNC lists sites to leave out, one a line. A key other than the first one
# seen is refused until run/forget-peer exists, which the host then removes.
# run/sync.log gets counts, never a site or a value.
# Chrome's half runs only while Chrome has a window, so removals made while no
# client is connected are kept and sent to the next one after the cookies.
# Google's cookies stay in Firefox: a Google session copied into Chrome ends,
# and Firefox is signed out of Google with it, whether Chrome itself is signed
# in to Google or not. While run/allow-google exists on a machine, which the file sync
# leaves out, they pass there for a test, and run/google.log gets each change
# to Google's session cookies, by name and without values.
# run/keep-out.txt lists more sites that stay in Firefox on its machine, one a
# line, subdomains included, read when Firefox starts the host.
# Proton's session cookies also go back from Chrome to Firefox: Proton spends
# a refresh token on use, so a refresh in Chrome has to reach Firefox before
# Firefox refreshes with the old one. After the full set a client gets
# {"synced": true} and answers with its Proton session cookies, and each half
# keeps whichever copy expires later. The "storage" messages carry each site's
# localStorage, Firefox to Chrome only, leaving out Google's like its cookies
# and any origin too large for one message to Chrome.
# The Chrome-mode host also takes {"front": <tab id>} from front-tab and has
# Chrome's half make that tab the one its window shows, and from the
# archive-files mod {"ungroup": [tab ids]}, which takes those tabs out of their
# group, and {"newtab": <window id>}, which opens a New Tab page in that window.

import contextlib
import json
import os
import platform
import re
import socket
import struct
import sys
import threading
import time
from urllib.parse import urlsplit

SOCKET = os.environ.get(
    "COOKIE_BRIDGE_SOCKET", os.path.expanduser("~/.claude/cookie-bridge/run/bridge.sock")
)
LOG = os.path.join(os.path.dirname(SOCKET), "proton.log")
CONTROL = os.path.join(os.path.dirname(SOCKET), "chrome.sock")
SYNC = os.environ.get("COOKIE_BRIDGE_SYNC", os.path.expanduser("~/Misc/.cookie-bridge"))
SYNC_LOG = os.path.join(os.path.dirname(SOCKET), "sync.log")
FORGET = os.path.join(os.path.dirname(SOCKET), "forget-peer")
DEVICE = re.compile(r"^[a-z0-9-]{1,64}$")
SEALED = re.compile(r"^(key|[0-9a-f]{32})$")
# Both browsers take at most 1 MB in one message from a host.
LIMIT = 512 * 1024
SEALED_LIMIT = 1000 * 1024
GOOGLE = re.compile(r"(^|\.)(google\.[a-z.]+|youtube\.com)$")
PROTON = re.compile(r"(^|\.)proton\.me$")
KEEP_OUT = os.path.join(os.path.dirname(SOCKET), "keep-out.txt")
ALLOW_GOOGLE = os.path.join(os.path.dirname(SOCKET), "allow-google")
GOOGLE_LOG = os.path.join(os.path.dirname(SOCKET), "google.log")
GOOGLE_SESSION = re.compile(r"^(__Secure-[13])?(L?SID|HSID|SSID|A?PSID|SAPISID|APISID|PSIDTS|SIDCC|PSIDCC)$")


def listed(path):
    try:
        with open(path) as file:
            return [line.strip().lower() for line in file if line.strip() and not line.startswith("#")]
    except FileNotFoundError:
        return []


KEPT_OUT = listed(KEEP_OUT)


def kept_out(host):
    if GOOGLE.search(host):
        return not os.path.exists(ALLOW_GOOGLE)
    return any(host == site or host.endswith(f".{site}") for site in KEPT_OUT)


def storage_host(message):
    return urlsplit(message["storage"]["origin"]).hostname or ""


def proton_session(cookie):
    return PROTON.search(cookie["domain"]) and cookie["name"].startswith(("AUTH-", "REFRESH-"))


def log(source, message):
    lines = [
        f"{source} set {c['domain']} {c['name'][:14]} expires {c.get('expirationDate')}"
        for c in message.get("set", [])
        if proton_session(c)
    ]
    if "storage" in message and PROTON.search(storage_host(message)):
        storage = message["storage"]
        lines.append(f"{source} storage {storage['origin']} {sorted(storage['items'])}")
    stamp = time.strftime("%Y-%m-%dT%H:%M:%S")
    if lines:
        with open(LOG, "a") as file:
            file.writelines(f"{stamp} {line}\n" for line in lines)
    if os.path.exists(ALLOW_GOOGLE):
        google = [
            f"{source} {kind} {c['domain']} {c['name']} expires {c.get('expirationDate')}"
            for kind in ("set", "remove")
            for c in message.get(kind, [])
            if GOOGLE.search(c["domain"]) and GOOGLE_SESSION.search(c["name"])
        ]
        if google:
            with open(GOOGLE_LOG, "a") as file:
                file.writelines(f"{stamp} {line}\n" for line in google)


def read_message(stream):
    header = stream.read(4)
    if len(header) < 4:
        return None
    (length,) = struct.unpack("=I", header)
    return json.loads(stream.read(length))


def write_message(stream, message):
    data = json.dumps(message, separators=(",", ":")).encode()
    stream.write(struct.pack("=I", len(data)) + data)
    stream.flush()


def batches(kind, cookies):
    batch, size = [], 0
    for cookie in cookies:
        length = len(json.dumps(cookie, separators=(",", ":"))) + 1
        if batch and size + length > LIMIT:
            yield {kind: batch}
            batch, size = [], 0
        batch.append(cookie)
        size += length
    if batch:
        yield {kind: batch}


def key(cookie):
    return cookie["domain"], cookie["path"], cookie["name"]


def sync_log(text):
    with open(SYNC_LOG, "a") as file:
        file.write(f"{time.strftime('%Y-%m-%dT%H:%M:%S')} {text}\n")


def device_name():
    # Kept in run/, since a network can hand a computer another host name.
    path = os.path.join(os.path.dirname(SOCKET), "device")
    try:
        with open(path) as file:
            name = file.read().strip()
    except FileNotFoundError:
        name = re.sub(r"[^a-z0-9-]", "-", platform.node().split(".")[0].lower())
        with open(path, "w") as file:
            file.write(name + "\n")
    if not DEVICE.match(name):
        raise ValueError(f"no usable device name in {path}")
    return name


class Sync:
    """Files between SYNC and Firefox's half, once that half says hello."""

    def __init__(self, to_firefox):
        self.to_firefox = to_firefox
        self.device = device_name()
        self.folder = os.path.join(SYNC, self.device)
        self.started = False

    def take(self, message):
        if message.get("hello"):
            if not self.started and os.path.isdir(os.path.dirname(SYNC)):
                self.started = True
                os.makedirs(self.folder, mode=0o700, exist_ok=True)
                threading.Thread(target=self.watch, daemon=True).start()
        elif "log" in message:
            sync_log(message["log"])
        elif self.started and SEALED.match(message.get("name", "")):
            path = os.path.join(self.folder, message["name"])
            with contextlib.suppress(FileNotFoundError), open(path) as file:
                if file.read() == message["data"]:
                    return
            with open(path + ".tmp", "w") as file:
                file.write(message["data"])
            os.replace(path + ".tmp", path)

    def skipped(self):
        return listed(os.path.join(SYNC, "skip.txt"))

    def watch(self):
        skip, seen, folders = None, {}, {}
        while True:
            try:
                forget = os.path.exists(FORGET)
                if forget:
                    os.unlink(FORGET)
                if forget or self.skipped() != skip:
                    skip, seen, folders = self.skipped(), {}, {}
                    have = [name for name in os.listdir(self.folder) if SEALED.match(name)]
                    self.to_firefox({"device": self.device, "skip": skip, "have": have, "forget": forget})
                self.read_peers(seen, folders)
            except OSError as error:
                sync_log(f"{type(error).__name__}: {error.strerror}")
            time.sleep(3)

    def read_peers(self, seen, folders):
        for device in sorted(os.listdir(SYNC)):
            folder = os.path.join(SYNC, device)
            if device == self.device or not DEVICE.match(device) or not os.path.isdir(folder):
                continue
            # A replaced file changes its folder's time; a second change within
            # the clock's grain might not, so a fresh folder is read again.
            changed = os.stat(folder).st_mtime
            if folders.get(device) == changed and time.time() - changed > 10:
                continue
            folders[device] = changed
            names = [name for name in os.listdir(folder) if SEALED.match(name)]
            for name in sorted(names, key=lambda name: name != "key"):
                path = os.path.join(folder, name)
                with contextlib.suppress(FileNotFoundError):
                    state = os.stat(path)
                    stamp = state.st_mtime_ns, state.st_size, state.st_ino
                    if seen.get(path) == stamp:
                        continue
                    seen[path] = stamp
                    if state.st_size > SEALED_LIMIT:
                        sync_log("left out a file too large for one message")
                        continue
                    with open(path) as file:
                        self.to_firefox({"from": device, "name": name, "data": file.read()})


def send(client, message):
    client.sendall(json.dumps(message, separators=(",", ":")).encode() + b"\n")


def serve_firefox():
    os.makedirs(os.path.dirname(SOCKET), mode=0o700, exist_ok=True)
    try:
        os.unlink(SOCKET)
    except FileNotFoundError:
        pass
    server = socket.socket(socket.AF_UNIX)
    umask = os.umask(0o177)
    server.bind(SOCKET)
    os.umask(umask)
    server.listen()
    bound = os.stat(SOCKET).st_ino
    cookies, gone, storage, clients = {}, {}, {}, []
    lock, out = threading.Lock(), threading.Lock()

    def sync_to_firefox(message):
        with out:
            write_message(sys.stdout.buffer, {"sync": message})

    sync = Sync(sync_to_firefox)

    def to_firefox(client):
        try:
            for line in client.makefile("rb"):
                session = [c for c in json.loads(line).get("set", []) if proton_session(c)]
                if session:
                    log("chrome", {"set": session})
                    with out:
                        write_message(sys.stdout.buffer, {"set": session})
        except (OSError, ValueError):
            pass

    def accept():
        while True:
            client, _ = server.accept()
            with lock:
                try:
                    for kind, kept in (("set", cookies), ("remove", gone)):
                        for message in batches(kind, list(kept.values())):
                            send(client, message)
                    for origin, items in storage.items():
                        send(client, {"storage": {"origin": origin, "items": items}})
                    send(client, {"synced": True})
                    clients.append(client)
                    gone.clear()
                except OSError:
                    client.close()
                    continue
            threading.Thread(target=to_firefox, args=(client,), daemon=True).start()

    threading.Thread(target=accept, daemon=True).start()
    while (message := read_message(sys.stdin.buffer)) is not None:
        if "sync" in message:
            try:
                sync.take(message["sync"])
            except OSError as error:
                sync_log(f"{type(error).__name__}: {error.strerror}")
            continue
        log("firefox", message)
        with lock:
            if "storage" in message:
                size = len(json.dumps(message, separators=(",", ":")))
                if kept_out(storage_host(message)) or size > LIMIT:
                    continue
                storage[message["storage"]["origin"]] = message["storage"]["items"]
                parts = [message]
            else:
                message = {
                    kind: [c for c in message.get(kind, []) if not kept_out(c["domain"])]
                    for kind in ("set", "remove")
                }
                for cookie in message["set"]:
                    cookies[key(cookie)] = cookie
                    gone.pop(key(cookie), None)
                for cookie in message["remove"]:
                    cookies.pop(key(cookie), None)
                parts = [part for kind in ("set", "remove") for part in batches(kind, message[kind])]
            for client in list(clients):
                try:
                    for part in parts:
                        send(client, part)
                except OSError:
                    clients.remove(client)
                    client.close()
            if not clients and "remove" in message:
                gone.update((key(cookie), cookie) for cookie in message["remove"])
    # A newer host, started by another copy of Firefox's half, may hold the path now.
    with contextlib.suppress(FileNotFoundError):
        if os.stat(SOCKET).st_ino == bound:
            os.unlink(SOCKET)


def serve_chrome():
    # Chrome's messages reach Firefox only while the socket is connected; the
    # {"synced": true} of the next connection makes Chrome send them again.
    connection = {"socket": None}
    lock, out = threading.Lock(), threading.Lock()

    def to_chrome(message):
        with out:
            write_message(sys.stdout.buffer, message)

    def control():
        # One {"front": <tab id>}, {"ungroup": [tab ids]}, {"close": [tab ids]}
        # or {"newtab": <window id>} per connection.
        try:
            os.unlink(CONTROL)
        except FileNotFoundError:
            pass
        server = socket.socket(socket.AF_UNIX)
        umask = os.umask(0o177)
        server.bind(CONTROL)
        os.umask(umask)
        server.listen()
        while True:
            client, _ = server.accept()
            with client:
                try:
                    message = json.loads(client.makefile("rb").readline())
                    tab, tabs = message.get("front"), message.get("ungroup")
                    closing, window = message.get("close"), message.get("newtab")
                    if isinstance(tab, int):
                        to_chrome({"front": tab})
                    elif isinstance(tabs, list) and tabs and all(isinstance(t, int) for t in tabs):
                        to_chrome({"ungroup": tabs})
                    elif isinstance(closing, list) and closing and all(isinstance(t, int) for t in closing):
                        to_chrome({"close": closing})
                    elif isinstance(window, int):
                        to_chrome({"newtab": window})
                except (OSError, ValueError, AttributeError, TypeError):
                    pass

    threading.Thread(target=control, daemon=True).start()

    def from_chrome():
        while (message := read_message(sys.stdin.buffer)) is not None:
            with lock:
                if connection["socket"]:
                    try:
                        send(connection["socket"], message)
                    except OSError:
                        pass
        os._exit(0)

    threading.Thread(target=from_chrome, daemon=True).start()
    while True:
        try:
            with socket.socket(socket.AF_UNIX) as conn:
                conn.connect(SOCKET)
                with lock:
                    connection["socket"] = conn
                for line in conn.makefile("rb"):
                    to_chrome(json.loads(line))
        except OSError:
            pass
        with lock:
            connection["socket"] = None
        time.sleep(5)


if __name__ == "__main__":
    if any(arg.startswith("chrome-extension://") for arg in sys.argv[1:]):
        serve_chrome()
    else:
        serve_firefox()
