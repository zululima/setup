---
trigger: tool :: ^(Bash|Write|Edit)$ :: ion-dist :: context
---

# The Claude app's window is not ion-dist.asar

- Signed in to claude.ai, the Claude desktop app loads its window, the sidebar included, from
  https://claude.ai. Its `main.log`, in `~/Library/Logs/Claude` on macOS and
  `~/.config/Claude/logs` on Linux, has a `Loaded https://claude.ai` line for each load, and the web
  commit that line names changes between two updates of the app. The app serves its bundled copy of
  that page, `ion-dist.asar`, only when it is set up for a third-party model provider.
- So no session patches `ion-dist.asar` or offers to: that changes nothing the user sees. A reply
  that cites it says that it read the bundled copy, which can differ from the window, and checks the
  claim in the running app where it can. `app.asar`, the app's code outside that page, does run from
  disk.
