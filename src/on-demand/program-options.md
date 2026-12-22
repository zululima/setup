---
trigger: tool :: ^Bash$ :: (^|\\n|[^[:alnum:]_.-])((git|gh|cargo|rustup|docker|claude|npm|uv|go|xcrun|brew)([[:space:]]+[a-z][a-z-]*){0,2}|node|python3?|pip3?|deno|tsc|jq|g?awk|sed|grep|bash|zsh|perl|curl|swiftc?|xcodebuild|rustc|rustfmt|gcc|clang|make|cmake|yt-dlp|ffmpeg|ffprobe|gifsicle|gifski|pacman|ollama|sqlite3|openssl)[[:space:]]+--(help|version)([^a-z-]|$)|CLAUDE_CODE_EXECPATH[^[:space:]]*[[:space:]]+--(help|version)|/claude/versions/[0-9.]+[[:space:]]+--version :: context
trigger: tool :: ^Bash$ :: --(help|version)([^a-z-]|$) :: block
---

# A program's options

- Running a graphical program's binary starts the program, with `--help` or `--version` too, so the
  rule in `~/.claude/CLAUDE.md` on windows and dialogs asks about it first: such a program can draw
  its window or ask for a password before it reads its arguments. A program is graphical when a
  `.desktop` file in `/usr/share/applications` or `~/.local/share/applications` names its binary,
  when it sits in an app bundle under `/Applications`, or when it links Qt, GTK or AppKit. Its
  options come from its man page, its docs or `strings` on its binary instead.
- A command-line program's `--help` runs as before.
