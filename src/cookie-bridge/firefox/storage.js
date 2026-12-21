// Sends this origin's localStorage to background.js now and every minute, so
// a sign-in or a sign-out here reaches Chrome. An origin holding more than
// LIMIT characters stays here; host.py checks the exact size, since Chrome
// takes at most 1 MB in one message from it.

const LIMIT = 512 * 1024;

function send() {
  const items = {};
  let size = 0;
  for (let i = 0; i < localStorage.length; i++) {
    const key = localStorage.key(i);
    const value = localStorage.getItem(key);
    size += key.length + value.length;
    if (size > LIMIT) return;
    items[key] = value;
  }
  browser.runtime.sendMessage({ items }).catch(() => null);
}

send();
setInterval(send, 60_000);
