---
name: chrome
description: Browser work in Claude in Chrome: starting the extension, the cookie bridge (also "the bridge" or "the proton bridge"), reading before each click, local files, rendering a page to a file, Google APIs and sign-ins. Load before the first browser step of a turn.
---

# Browser work

- Browser work runs in Claude in Chrome, the extension in the user's own Chrome, which the user also
  calls Chrome and is signed in to, never in the desktop app's built-in browser pane, whose user
  agent cannot be changed. A page, a file or an upload is tried there before a reply calls it out of
  reach, and an address that WebFetch or another fetch could not reach is tried there next and with
  plain curl from the user's machine, its public API included, before any question or other route.
  A page of a site that Chrome is signed in to under more than one account, such as Google's, that
  shows no access or no data is loaded again under each of them, as Google's `authuser=<n>`
  parameter picks one, with the account the page used read from its avatar's tooltip, before a
  reply calls it out of reach or gives the user a step to request access.
  When the extension is not connected, the session runs `~/.claude/hooks/chrome-background.sh`
  without asking, which gives the extension the window it needs and keeps Chrome hidden, and never
  opens Chrome another way, since Chrome then puts its window on top. Nor does a session open a
  tab or load a page in Chrome through AppleScript, which brings Chrome to the front as well.
  Claude in Chrome's own tools leave Chrome behind the app the user is in, but the tab they open or
  load can become the one the user's Chrome window shows. Starting Chrome for browser work, and a
  tab or window that Claude in Chrome's own tools open, are not a window of its own that
  `~/.claude/CLAUDE.md` asks about first. The session then calls
  `list_connected_browsers` for up to a minute until it lists a browser, and tries before that are
  no failures. On Linux Claude in Chrome keeps its sign-in only while the browser runs and signs
  in again about 3 minutes after each start, raised window or not, so there a session that started
  the browser first runs `sleep 180` with the Bash tool's `run_in_background` and calls
  `list_connected_browsers` once it ends. A screenshot that times out on Linux while the page still
  runs scripts means KWin has stopped the hidden window: `chrome-background.sh`, run again, loads
  the KWin script that keeps it drawing. When the extension is still not connected, the reply
  gives its install page and the step to sign in to it from Chrome's side panel, and the browser
  step waits for that, never moving to the pane. A local file reaches a page through the extension's `file_upload`, up to 10 MB a
  call, and a larger one through `~/.claude/hooks/pane-bridge.mjs`, driven as its header says.
  Rendering is browser work too: no session starts a Chrome of its own, headless or with another
  profile, also not to turn a page into an image or a PDF. Playwright's own Chromium, which a
  project's tests and the `pull-requests` skill's screenshots run on, is not that app. A page that
  has to become a file draws it on a canvas in a Chrome tab, an HTML layout through an SVG
  `foreignObject` with each font named by its installed family or inlined as a data URL, never a
  keyword such as `-apple-system` or a linked web font, and posts the blob to the bridge's `/save`
  from a page the bridge serves. A job Chrome cannot do this way is asked about first. Google
  Workspace data, such as Calendar, Gmail or Drive, is read through Google's own MCP connector for
  that product, never through the OAuth 2.0 Playground or another call to a Workspace REST API,
  since Google's terms for AI tools hold an agent to Google's MCP servers and let Google cut off an
  account that goes around them. A product with no such connector, such as Meet, is read on its own
  page in Chrome, or the reply names it as not read. The bridge never carries Google's or YouTube's
  cookies or local storage, since a Google session copied into Chrome ends there and signs Firefox
  out of Google too, as the header of `~/.claude/cookie-bridge/host.py` says, so a step that hands
  the user a sign-in on such a site says so beside it. A site stays out of the bridge on a given
  machine only once a test with that machine's browser showed the harm: when a task first needs a
  site that the bridge leaves out on a reason no test there showed, the session runs that test,
  copying the site's cookies and watching both browsers' sign-ins, and the result decides. A sign-in page in a Chrome tab for another
  site the user is signed in to in Firefox means the copy fell short, so before that sign-in
  goes to the user the session checks that Firefox runs and has loaded a page of the site since it
  started, since the bridge's script runs only in a loaded page and a tab Firefox restored but
  nobody opened sends no local storage, that the site's cookies and local storage reached the tab,
  whose key `cookie-bridge-written` lists the items the bridge wrote, and that the Chrome tab runs
  the same app as Firefox's tab, since two apps on one origin, such as Telegram Web's `/a/` and
  `/k/`, keep a login under different keys. It reads the page's own code for signed-in state kept
  elsewhere, such as in IndexedDB or session storage, which the bridge does not carry, and names the
  cause in the reply. When only an unloaded Firefox tab stands in the way, the step for the user is
  to open that tab in Firefox, never the sign-in. The bridge copies sign-ins from Firefox to Chrome
  and, apart from Proton's, never back, so a sign-in the user makes in Chrome leaves Firefox signed
  out and they sign in twice. For a site the bridge carries, the step is therefore to open the
  site's sign-in address, given in a `text` block, in Firefox and sign in there, and the session
  reloads its Chrome tab once the user says done. A step that has the user only look at such a site
  in Firefox waits until the session's own work on it in Chrome is done, since a site such as
  addons.mozilla.org gives a signed-out Firefox a new session cookie, which the bridge copies over
  Chrome's sign-in. The user signs in in Chrome only on a site the
  bridge leaves out, which is Google, YouTube or one that `~/.claude/cookie-bridge/run/keep-out.txt`
  lists on that machine, or when the reload after a sign-in in Firefox still shows Chrome signed
  out, and the step says which of the two it is. The user calls the cookie bridge the bridge or the
  proton bridge too, so those words mean it, never Proton Mail Bridge or another program of that
  name.
  On a machine where it is not set up, with no `run/` folder in `~/.claude/cookie-bridge`,
  setting it up is the step before any sign-in: `install-host.sh` registers the host for both
  browsers, and the user adds each half. When a step needs the user in Chrome, such as a
  sign-in that has to be made there, personal data to type or a click the session may not make, the
  session opens the page that step happens on in a tab of its group, leaves that tab open, selects it with
  `~/.claude/cookie-bridge/front-tab <tab id>`, puts the cursor in the field to fill and names the
  tab in the reply, and the turn ends with `wrap_up` and `blocked`, so the sidebar marks the session
  as waiting on the user. Chrome usually runs hidden there, so the step gives `open -a "Google Chrome"`
  in a `bash` block of its own before it names the page. A value a page shows only once, such as a
  new API token, is made only in a turn that finds the app it goes into running, such as 1Password,
  and the reply says that a restart of Chrome or of the Mac loses it, so it is copied right away. A source behind the user's sign-in, such as Apple's developer downloads,
  is such a step, never one left unread or called not checked. A step that hands the user input to
  type in the browser names the button that saves it, and the session reads that page as it stands
  before its first navigate, reload or click away from it, saves what is still unsaved and leaves
  only once the input is saved.
- A page that may hold the answer to what the user asked is opened and read in Chrome before the
  reply, never offered or asked about there, also when the site shows its owner who visited, as
  LinkedIn does with a profile. Reading is all this covers: a message, a follow or a connection
  request goes out in the user's name and waits for their words. LinkedIn can sign Chrome out seconds
  after a page of it loads, a profile, its `/details/` page or the feed itself, so a profile's main
  page is read before its `/details/` one. Loading `https://www.linkedin.com/feed/` gets a
  signed-out tab back in, at times only on the second load, so no reply calls Chrome signed out of
  LinkedIn, or hands the user a sign-in there, before the feed has loaded twice. The work history a
  main page leaves out is at `/in/<name>/details/experience/`.
- A file the user needs from a site, such as an invoice or a receipt for an expense claim, is the
  session's to fetch: it downloads the file in Chrome into the work's `~/Downloads` folder and files
  it where it goes, such as an expense app's web page, leaving the user only the sign-in and the yes
  to submit. When the site has not issued the file yet, the reply says so with the address of the
  page that will hold it, and the fetch stays the session's step, never one handed to the user.
- Slack is read in Chrome only at an `https://app.slack.com/client/<team id>/<channel id>` address,
  which loads the web client in the tab and nothing else. A workspace link, such as
  `https://<workspace>.slack.com/archives/<channel id>` or `/messages/<channel id>`, opens a
  redirect page that switches the user's Slack app to that channel while they work there, so no
  session or subagent loads one, a message's permalink included: it reads the team id from an
  earlier `app.slack.com/client` address or the one that loading `https://app.slack.com/client` ends
  on, and opens a thread by adding `/thread/<channel id>-<seconds>.<micros>` to the channel's. The
  `PreToolUse` hook `~/.claude/hooks/no-slack-app-jump.sh` refuses such a link and gives the address
  to load in its place.
- A file that a member of another organisation posted in a shared channel, such as a Slack Connect
  channel, lives in that organisation's workspace, which the connector's token cannot reach, so the
  retry fails too and file search does not list it. Open such a file where the user is signed in:
  the message in the web client at its `app.slack.com/client` address, then the app's own
  viewer, read page by page from zoomed screenshots, since the viewer's frame blocks scripts.
- A reply calls a file unreadable only after both routes fail, and says how many tries each took.
- An answer the user waits for by mail is looked for in the mailbox's view of all mail, such as
  Proton Mail's All mail, never in the inbox alone, since the user or another session may have
  archived it. A reply that names who has still to answer reads that view in the same turn, never
  only another session's notes, or gives the time the mailbox was last read.
- While the user is in a call in a Chrome tab, such as Google Meet, no session opens, loads or
  closes a tab in Chrome, since its tab can take the call's place on the screen. The `PreToolUse`
  hook `~/.claude/hooks/no-tab-during-call.sh` reads from macOS's log whether Chrome holds the
  camera or the microphone and refuses such a call of Claude in Chrome's tools while it does, so the
  session runs no check of its own. A refused step waits until the call ends, and so do `close-tabs`
  and quitting Chrome, which the hook does not see. When a page the session opened holds them, such
  as a Teams join form, and the user is in no call, the session turns the camera and microphone off
  on that page, and when that does not free them, asks the user to close that tab. That turning them
  off there frees Chrome is not tested.
- Claude in Chrome reaches only the tabs of its own group and opens no `chrome://` page: its
  `navigate` turns `chrome://webrtc-internals` into `https://chrome//webrtc-internals`. Such a page,
  like a tab of the user's outside the group, is a step for the user: the reply gives its address in
  a `text` block, the session reads it with `screencapture -x -o -l <window id>` of the Chrome
  window, whose id `CGWindowListCopyWindowInfo` gives, and figures below what the window shows come
  from the page's own download, such as the dump `chrome://webrtc-internals` saves.
- A click on a page's own control that opens a new tab or window, such as a link with
  `target="_blank"` or a button marked as opening in a new tab, whose code calls `window.open`,
  brings Chrome to the front over the user's work, while a download started in the page does not.
  So before such a click the session reads where the control leads and loads that address in a tab
  of its group instead. A file the page builds in the browser, such as a PDF it opens as a blob, it
  saves from the same tab: before the click it replaces `window.open` with a stub that returns a
  stand-in window, and wraps `URL.createObjectURL` so the blob downloads through an `<a download>`
  link.
- Before each click in a Chrome tab, the session reads the page as it is at that moment, a fresh
  screenshot or an element's ref from `find`, never coordinates from an earlier screenshot, since
  the user may have scrolled, typed or clicked there since. A click that submits, sends or posts
  first checks that the page still holds what the user approved, and a change the user made is named
  in the reply before it asks again.
- Before a navigate to, or a click on, a link on a page that offers files, such as a download, save
  or mod site, the session reads where the link goes: its address from `find` or the page's code,
  and its headers from `curl -sI`, or from `fetch(<address>, {method: "HEAD"})` run in the page
  when the site refuses curl. A target that answers with `Content-Disposition: attachment` or a
  type other than HTML is a download, which Chrome saves to `~/Downloads` without a prompt, so it
  is fetched only when the task needs that file, with no ask first, and moved to where the work
  keeps its files, as Running things in `~/.claude/CLAUDE.md` says.
- No reply suggests storing a password in Chrome: not in Chrome's own password manager or through
  its offer to save one, not by importing passwords from Firefox, and not in a password manager's
  Chrome extension that fills logins there. A sign-in in Chrome is the user's to type or paste each
  time a site asks, from the password manager they keep outside Chrome.
- A Chrome tab stays open while a step still needs it, such as a sign-in left to the user. Once
  the session needs no tab, it closes every tab of its own with
  `~/.claude/cookie-bridge/close-tabs <tab id>...`, which takes each out of its group before it
  closes it, since Chrome saves a group on the bookmarks bar when its last tab closes and deletes
  it when its last tab leaves it, and loads `about:blank` in a tab that is its window's last one
  rather than closing it, so Chrome keeps running. The browser runs only while a session needs it,
  and nothing starts it at login: when no other open session names a tab either, as their
  transcripts show it, the way the `archive-files` mod reads them, and no other session is running
  a turn, as `list_sessions` called right before the quit shows, since a turn that started after
  the last read can be driving Chrome, the session then also quits the browser wholly before the
  reply, and `chrome-background.sh` starts it again for the next browser step. On macOS the quit is
  `osascript -e 'quit app "Google Chrome"'`, which leaves Chrome behind. On Linux the session
  ungroups its tabs the same way and sends SIGTERM to the browser process, Chrome's or Chromium's,
  the one without `--type=`, which Chromium records as a session end and so shows no restore bar.
  A session that must restart the browser there, such as for a setting it reads only at start,
  quits it that way, then runs `chrome-background.sh`. Archiving a session closes every Chrome
  tab no open session names, the user's own too, through the app and the `archive-files` mod, which
  first takes those tabs out of their tab groups so Chrome deletes the saved groups, and deletes
  groups closed earlier while Chrome is out of sight. That mod works on macOS alone. On Linux the
  app's own close at archive leaves the group saved and nothing deletes it, so
  `chrome-background.sh` turns off the tab groups on the browser's bookmarks bar before each start.
  `close-tabs` and `front-tab` each run bare, in a Bash call with no other command, pipe or
  redirect, since only then do they leave the sandbox, which refuses the bridge's socket.
- Chrome opens its next window at the size of the last one, so a session that resized a Chrome
  window, with `resize_window` or otherwise, makes it fill the screen less the menu bar and the
  Dock again before the reply, never only the size it read before its first resize: other sessions
  resize the same window, so that reading can be a check size another session left, and copying it
  back keeps Chrome small. This command does it:
  `osascript -l JavaScript -e 'ObjC.import("AppKit"); const s=$.NSScreen.mainScreen, f=s.frame,
  v=s.visibleFrame; Application("Google Chrome").windows[0].bounds={x:v.origin.x,
  y:f.size.height-v.origin.y-v.size.height, width:v.size.width, height:v.size.height}'`
