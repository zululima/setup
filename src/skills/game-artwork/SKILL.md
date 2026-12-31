---
name: game-artwork
description: Artwork and names for games added to Steam or a launcher: real scans of the release, the Steam sizes, where non-Steam shortcuts read them, and how long a name may be. Load before adding a game to Steam and before fetching or placing game art.
---

# Artwork for games in Steam and launchers

The user, 2026-11-07, about Steam art for a non-Steam shortcut: "its not too good maybe get some
scans now and in the future. i think mobygames has good and internet archive".

Art for a game the session adds to Steam or a launcher comes from real scans of the release the
user plays, its region included, at the highest resolution found: the Internet Archive's cover
collections and manual scans, and MobyGames. Each Steam size is cropped or padded from the scan,
never stretched: portrait 2:3 (600x900 or larger), wide capsule 920x430, hero 1920x620 with no
title text, logo as a transparent cutout. A size that no scan fills cleanly, usually the hero or
the logo, comes from SteamGridDB, and the reply names which pieces did.

The Internet Archive answers curl through `archive.org/metadata/<identifier>` and its download
links. MobyGames refuses curl with 403, so it is read in Chromium through Claude in Chrome.

Non-Steam shortcuts take their art from `~/.local/share/Steam/userdata/<id>/config/grid/` as
`<appid>p.jpg` (portrait), `<appid>.png` (wide), `<appid>_hero.png` and `<appid>_logo.png`, with
the app ID from `shortcuts.vdf`. Steam reads them at start, so it is restarted with
`steam -shutdown` and `steam -silent` once no game runs.

Steam shows a game in two places that read different files: the library's grid shows the portrait,
and the game's own page shows the hero with the logo on it. A change the user is to see, such as a
text drawn on the art, goes into both, or the reply says which place it leaves out. After the
restart the session looks at both in Steam before it calls the change done: Steam lays the day the
game was last played over the portrait's bottom and crops the hero with the window's width.
`steam steam://nav/games/details/<appid>` opens the page, also for a non-Steam shortcut.

The name a session gives an entry in Steam is at most 28 characters, since the library's sidebar and
the friends list cut a longer one off, and what tells two entries apart, such as a II or a mode,
comes before that point. After the restart the session looks at the names in the sidebar as well. A
rename in `shortcuts.vdf` changes `AppName` alone and leaves `appid` as it is, since the art, the
launch options and the Proton version hang on that ID.
