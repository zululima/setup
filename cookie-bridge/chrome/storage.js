// Puts the localStorage items that Firefox has for this origin into this page,
// and removes the ones the bridge put here that Firefox no longer has. Pages
// read their storage as they start, often before the items arrive, so a page
// that gains a key while it loads reloads once; a later update only writes,
// so no page reloads under someone working in it.

const WRITTEN = "cookie-bridge-written";
const RELOADED = "cookie-bridge-reloaded";

function restore(items, loading) {
  if (!items) return;
  const added = [];
  try {
    const written = JSON.parse(localStorage.getItem(WRITTEN) ?? "[]");
    for (const key of written) {
      if (!(key in items)) localStorage.removeItem(key);
    }
    for (const [key, value] of Object.entries(items)) {
      if (localStorage.getItem(key) === null) added.push(key);
      if (localStorage.getItem(key) !== value) localStorage.setItem(key, value);
    }
    localStorage.setItem(WRITTEN, JSON.stringify(Object.keys(items)));
  } catch (error) {
    console.warn("cookie bridge:", error);
  }
  // A key the page removes itself would otherwise reload it on every visit.
  const signature = JSON.stringify(added.sort());
  if (loading && added.length && sessionStorage.getItem(RELOADED) !== signature) {
    sessionStorage.setItem(RELOADED, signature);
    location.reload();
  }
}

chrome.runtime.sendMessage({}).then((items) => restore(items, true)).catch(() => null);
chrome.runtime.onMessage.addListener((items) => restore(items, false));
