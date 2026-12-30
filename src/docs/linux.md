# My Linux desktop

The desktop beside my Mac, read from the machine itself on 7 December 2026. It shares `~/.claude`
with the Mac through Syncthing, and Claude Code there loads the
[`cachyos`](../skills/cachyos/SKILL.md) skill. It leaves out what I work on.

It runs CachyOS, an Arch Linux build, with Linux 7.3.7 and KDE Plasma 6.8.4, on an Intel Core
i5-11600K with 32 GB of memory and an NVIDIA GeForce RTX 3060. It drives three displays, one
2560x1440 at 144 Hz and two 1920x1080. It boots from an NVMe drive and keeps photos on a hard disk.
The shell is bash in Konsole.

## Apps

Steam, the Claude app, Chromium for Claude in Chrome, Firefox and VLC from the CachyOS and Arch
repositories, and as Flatpaks: RetroArch, PCSX2, melonDS, 86Box, GIMP, digiKam, Kamoso, Nicotine+,
qBittorrent and RustDesk.

## In the background

User services and timers that Claude set up, and what each does:

| What | Runs as | Does |
| --- | --- | --- |
| prompt spawner | `claude-prompts.path` | starts a Claude Code session in tmux for each batch of prompt files the Mac puts in `~/Misc/claude-prompts/pending`, and the session ends itself once each file has its report in `done/` |
| dream timers | `dream-eve.timer`, `dream-final.timer` | queue a [`/dream`](../workflows/dream.js) run as a prompt file on Thursdays at 16:30 and Fridays at 06:50 |
| Remote Control | `claude-remote-control.service` | keeps Claude's Remote Control server running from boot, so claude.ai/code and the Claude app can start sessions here |
| phone sessions | `phone-sessions.service` | after a restart, reopens the sessions I had started from my phone, each in tmux and at the claude.ai address it had, from [phone-sessions](../phone-sessions/phone-sessions.sh) |
| Claude Code updates | `claude-update.timer` | runs `claude update` at boot, before the Remote Control server starts, and every hour, since neither that server nor the Claude app's sessions update Claude Code in the terminal |
| lock listener | `claude-presence.service` | keeps a file while the screen is unlocked and I am home, from [presence](../presence/lock-listener-kde.sh) |
| presence share | `claude-presence-share.service` | tells the Mac through a synced folder whether I am at this desktop, and Claude Code sessions here whether I am at either, from [presence](../presence/share-presence.sh) |
| archive banners | `close-archive-banners.service` | closes the Claude app's "Claude archived" banners as they arrive, from [archive-banners](../archive-banners/close-archive-banners.sh) |
| project keys | `claude-project-keys.path` | links Claude Code's project folders here to the Mac's, from [machine-sync](../machine-sync/link-project-keys.sh) |
| Syncthing | `syncthing.service` | keeps `~/.claude` and two other folders the same as on the Mac |
| upgrades | `arch-autoupdate.timer`, a system timer | 15 minutes after boot and every 6 hours scores the pending pacman upgrade against the news and known breakages, stages it for the next boot when it passes, updates Flatpaks and builds AUR updates, which install at that boot too, apart from the Claude app, which installs as soon as it is built; its `arch-autoupdate-aur-now.service` also looks for a newer Claude app at each boot and installs it before the app opens at login, which the login script waits for, 2 minutes at most |
| photo copy | `proton-photos-sync.timer` | copies new photos from Proton Drive to the hard disk every 6 hours, by month with a folder per album |
| light strip | `hue-arrival.service` | turns a Hue light strip off when my iPhone leaves the home Wi-Fi and on when it comes back, unless [`gn`](../skills/gn/SKILL.md) runs a night, has `gn.sh away` darken the RAM lights and the screens until then, and marks me away for the lock listener meanwhile |
| light strip at boot | `hue-strip.service`, a system unit | turns the strip on at boot and off at a power-off, and leaves it as it is at a restart |
| RAM lights | `ram-lights-off.service`, `ram-lights-on.service`, system units | set the lights on the RAM sticks to black through OpenRGB, or to a slow rainbow through a script on `i2c-tools` that tells each stick its place in the row, which OpenRGB 1.1 does not, so its sticks drift apart; only [`gn.sh`](../skills/gn/gn.sh) starts them, and a polkit rule lets my user start these two without a password |
| undim | `undim-on-unlock.service` | undoes KWin's dimming when the screens wake or unlock |
| Steam menu | `steam-menu-sync.service` | adds a Plasma menu entry for each Steam game and shortcut |
| RustDesk | `rustdesk-server.service`, `rustdesk-peer-sync` | lets the Mac control this desktop, and adds each device the Mac's RustDesk saves |
| GTA IV triggers | `gta-iv-triggers.socket` | sets the DualSense's adaptive triggers while GTA IV runs, from [https://github.com/zululima/gta-iv-ps3-ds5-mod](https://github.com/zululima/gta-iv-ps3-ds5-mod) |

At login, autostart entries open the Claude app full screen on the right display, Signal on the left
one and Firefox on the middle one, Steam's library and friends list once Steam has signed in, a tray
icon while Steam processes shaders
([https://github.com/zululima/steam-shader-tray](https://github.com/zululima/steam-shader-tray)),
Easy Effects and GPU Screen Recorder. Nothing starts Chrome at login: a session that needs it runs
[`chrome-background.sh`](../hooks/chrome-background.sh), and Claude in Chrome signs in about 3
minutes later. A KWin script puts Steam's main window in the centre tile, and a PipeWire loopback
turns the USB sound card's left-channel mic into a mono source for the recorder.

## Commands

| Command | What it does |
| --- | --- |
| `update` | runs the upgrade check now and prints its score |
| `myhelp` | lists the programs Claude made for me on this machine |
| `pw` | copies an easy-to-type password until Enter, a screen lock or a restart |
| `ytsig URL...` | downloads videos as H.264 and AAC mp4 files, which Signal plays |
| `hue-strip on`, `hue-strip off` | turns the light strip on or off |
| `daydream` | darkens the lights and the screens as [`gn`](../skills/gn/SKILL.md) does and leaves the computer on |
| `bitcoin` | starts or stops two Bitcoin miners, on the processor and the graphics card, that heat the room |
| `gta-connected` | starts GTA IV multiplayer in its Proton prefix inside gamescope |
