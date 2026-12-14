#!/usr/bin/python3 -I

# Native messaging host cookie_bridge, for both halves of the bridge. Started
# by Firefox's half in firefox/, it keeps the cookies that half sends and
# serves them, then every change, to each client of a Unix socket. Started by
# Chrome's half in chrome/, it reads that socket, waiting for Firefox while it
# is not running, and passes each message on to Chrome. Messages are
# {"set": [cookies]}, {"remove": [cookies]} or {"storage": {origin, items}}.
# No cookie is written to disk.
# Chrome's half runs only while Chrome has a window, so removals made while no
# client is connected are kept and sent to the next one after the cookies.
# Google's cookies stay in Firefox: a Google session copied into Chrome ends,
# and Firefox is signed out of Google with it, whether Chrome itself is signed
# in to Google or not. While run/allow-google exists on a machine, which the file sync
# leaves out, they pass there for a test, and run/google.log gets each change
# to Google's session cookies, by name and without values.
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
# Chrome takes at most 1 MB in one message from a host.
LIMIT = 512 * 1024
GOOGLE = re.compile(r"(^|\.)(google\.[a-z.]+|youtube\.com)$")
PROTON = re.compile(r"(^|\.)proton\.me$")
ALLOW_GOOGLE = os.path.join(os.path.dirname(SOCKET), "allow-google")
GOOGLE_LOG = os.path.join(os.path.dirname(SOCKET), "google.log")
GOOGLE_SESSION = re.compile(r"^(__Secure-[13])?(L?SID|HSID|SSID|A?PSID|SAPISID|APISID|PSIDTS|SIDCC|PSIDCC)$")


def kept_out(host):
    return GOOGLE.search(host) and not os.path.exists(ALLOW_GOOGLE)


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
