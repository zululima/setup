# My Mac

The Mac this setup runs on, read from the Mac itself on 13 November 2026: its menu bar, apps,
command-line tools, settings and what runs in the background. It leaves out what I work on. The
daily routine, battery and sleep are in [how I work](how-i-work.md).

It is a MacBook Air with an Apple M5 chip and 24 GB of memory, on macOS 27.2.1, with a 2560x1440
display beside it.

## Menu bar

Three items on the right:

- Overload's battery: the percentage over a bar as full as the battery, yellow at 20% and red at
  10%, with a bolt while it is plugged in. [Overload](../overload/install.sh) is a small menu bar
  app Claude wrote for me in Swift. It has a second item that shows only when something needs a
  look, one symbol for the first that applies: the CPU at 90% or more, critical memory pressure or
  heat, or a disk with under 10 GB free in red, no network or no internet in blue, a busy iPhone
  hotspot in orange and the hotspot itself in green. Its menu lists CPU, memory, swap, disk, heat,
  battery and network, and the processes using the most CPU and memory. [What you
  get](what-you-get.md) shows how to install it.
- Control Center.
- The clock.

Everything else is hidden: Wi-Fi, Battery, Spotlight, the keyboard layout menu and the icons of
Docker Desktop and the Claude app. Overload shows the network and the battery, and Cmd+Space in
macOS opens Spotlight.

## Apps

Pinned in the Dock, in this order:

| App | What it is | Installed from |
| --- | --- | --- |
| Terminal | Apple's own, where I run `gm` each morning | macOS |
| Claude | the desktop app, whose Code tab is where I work with Claude Code | the maker's site |
| Firefox | my default browser | the maker's site |
| Google Chrome | where Claude browses for me, through Claude in Chrome | Homebrew |
| Slack | chat | App Store |
| Signal | messages | the maker's site |
| System Settings | macOS settings | macOS |
| Visual Studio Code | code editor | Homebrew |
| Reminders | to-do lists | macOS |
| 1Password | passwords | the maker's site |
| Proton VPN | VPN, on only when I need it | the maker's site |
| Photo Booth | camera | macOS |
| Preview | PDFs and images | macOS |
| Xcode | Apple's developer tools, for apps for the Mac and the iPhone | App Store |
| Docker Desktop | containers for each project's local stack | the maker's site |
| LibreOffice | office suite, which Claude also runs headless to make PDFs | Homebrew |

Installed but not pinned:

| App | What it is | Installed from |
| --- | --- | --- |
| Draw Things | image generation that runs on the Mac | App Store |
| Developer | Apple's developer videos and documentation | App Store |
| Figma | design | the maker's site |
| GIMP | image editing | the maker's site |
| OBS | screen recording | Homebrew |
| Spotify | music, since 28 December 2026 | Homebrew |
| VLC | video player | Homebrew |

## Command-line tools

From Homebrew, which `gm` updates every morning:

| Tool | What it is for |
| --- | --- |
| `gh` | GitHub from the command line, which Claude uses for issues and pull requests |
| `terminal-notifier` | macOS notifications from the shell, see [Shell](#shell) |
| `syncthing` | keeps `~/.claude` the same on this Mac and a Linux desktop |
| `ollama` | runs language models on the Mac |
| `ffmpeg` | converts audio and video |
| `poppler` | reads and renders PDFs, such as `pdftotext` |
| `unar` | unpacks archives of most formats |
| `nmap` | scans a network's ports |
| `fastfetch` | prints the system's details |
| `xcodegen`, `xcbeautify` | Xcode projects from a spec file, and readable `xcodebuild` output |
| `gradle`, `temurin@21`, `android-commandlinetools` | Android builds from the command line |
| `eurkey-next` | the EurKEY Next keyboard layout, see [Settings](#settings) |

Node.js comes from nvm, and Claude Code itself from its native installer in `~/.local/bin`.

npm waits a week before it installs a new version, since a hijacked release is usually caught within
days. One line in `~/.npmrc` does it, checked with npm 11.19 and 11.20:

```ini
min-release-age=7
```

`npm ci` still installs what a project's lock file holds. An exact version newer than a week fails,
and `--min-release-age=0` lets it through for one command.

## Settings

The settings that shape how I use this Mac, each with the key that holds it:

| Setting | Value | Domain and key |
| --- | --- | --- |
| Appearance | Dark | `NSGlobalDomain AppleInterfaceStyle` |
| Languages | English (US), then Finnish | `NSGlobalDomain AppleLanguages` |
| Region | Finland, so dates, times and units follow it while menus stay English | `NSGlobalDomain AppleLocale` |
| Keyboard layouts | EurKEY Next, then Finnish | `com.apple.HIToolbox AppleEnabledInputSources` |
| Keyboard layout menu | hidden from the menu bar | `com.apple.TextInputMenu visible` |
| Correct spelling automatically | off | `NSGlobalDomain NSAutomaticSpellingCorrectionEnabled` |
| Two spaces type a full stop | off | `NSGlobalDomain NSAutomaticPeriodSubstitutionEnabled` |
| Finder view | columns | `com.apple.finder FXPreferredViewStyle` |
| New Finder window opens | Downloads | `com.apple.finder NewWindowTargetPath` |
| Screenshots go to | `~/Pictures/Screenshots` | `com.apple.screencapture location` |
| Hot corners | none | `com.apple.dock wvous-br-corner` |
| Margins between tiled windows | off | `com.apple.WindowManager EnableTiledWindowMargins` |
| Terminal profile | Clear Dark | `com.apple.Terminal "Default Window Settings"` |

`defaults read` followed by the domain and the key shows a value on your own Mac:

```zsh
defaults read com.apple.finder FXPreferredViewStyle
```

Spotlight runs two actions from a few letters: `sbcl` sets the battery's charge limit and `tbs`
turns Background Sounds on or off. In the Claude app the menu bar icon and the quick entry shortcut
are off, and keeping the computer awake is on, as [how I work](how-i-work.md#battery-and-sleep)
says.

## Shell

zsh in Terminal. `~/.zshrc` keeps 100,000 lines of history, each with the time the command started
and how long it ran:

```zsh
HISTSIZE=100000
SAVEHIST=100000
setopt EXTENDED_HISTORY INC_APPEND_HISTORY_TIME
```

When Claude Code runs the shell, an unmatched glob, a leading `=` and an unquoted variable act as in
bash, which is what Claude tends to write:

```zsh
if [[ -n $CLAUDECODE ]]; then
  setopt nonomatch noequals shwordsplit
fi
```

Loading nvm in every new shell is slow, and a session the Claude app starts right after it launches
can get every nvm version on its PATH, oldest first. So each shell puts nvm's default Node on PATH
itself, in place of any other version there, and nvm loads the first time it is typed:

```zsh
export NVM_DIR="$HOME/.nvm"
() {
  local -a found=("$NVM_DIR"/versions/node/v${1#v}(/Nn) "$NVM_DIR"/versions/node/v${1#v}.*(/Nn))
  if (( $#found )); then
    export NVM_BIN=$found[-1]/bin NVM_INC=$found[-1]/include/node
    path=("$NVM_BIN" ${path:#$NVM_DIR/versions/node/*})
    nvm() {
      unfunction nvm
      \. "$NVM_DIR/nvm.sh" --no-use
      nvm "$@"
    }
  elif [[ -s $NVM_DIR/nvm.sh ]]; then
    \. "$NVM_DIR/nvm.sh"
  fi
} "$(cat "$NVM_DIR/alias/default" 2>/dev/null)"
```

A long run that `long_command_notify` lists, such as a project's end to end tests, ends with a macOS
notification once it took a minute or more, unless Ctrl+C stopped it or the command posts its own.
Every other command stays quiet. A click on the notification brings back the app the shell runs in.
It needs `terminal-notifier`:

```zsh
if [[ -o interactive ]]; then
  zmodload zsh/datetime
  autoload -Uz add-zsh-hook
  long_command_seconds=60
  # pairs of a folder the command runs in or names, and a pattern the command matches
  long_command_notify=(my-project '*(playwright|npm run e2e)*')
  long_command_preexec() {
    long_command_line=$1
    long_command_start=$EPOCHSECONDS
  }
  long_command_precmd() {
    local exit_code=$? seconds title message folder pattern listed=
    [[ -n $long_command_start ]] || return 0
    seconds=$(( EPOCHSECONDS - long_command_start ))
    unset long_command_start
    (( seconds >= long_command_seconds && exit_code != 130 )) || return 0
    [[ $long_command_line == *terminal-notifier* ]] && return 0
    for folder pattern in $long_command_notify; do
      [[ $PWD == *$folder* || $long_command_line == *$folder* ]] &&
        [[ $long_command_line == ${~pattern} ]] && listed=1
    done
    [[ -n $listed ]] || return 0
    title="Done after $(( seconds / 60 )) min $(( seconds % 60 )) s"
    (( exit_code )) && title="Failed, exit code $exit_code, after $(( seconds / 60 )) min $(( seconds % 60 )) s"
    # terminal-notifier reads a message that starts with [ or - as an option unless escaped
    message=$long_command_line
    [[ $message == [\[-]* ]] && message="\\$message"
    ( terminal-notifier -title "$title" -message "$message" -sound Glass \
        -activate "${__CFBundleIdentifier:-com.apple.Terminal}" >/dev/null 2>&1 & )
  }
  add-zsh-hook preexec long_command_preexec
  add-zsh-hook precmd long_command_precmd
fi
```

The `gm` and `restart` aliases are in [how I work](how-i-work.md#start-of-day).

## In the background

LaunchAgents in `~/Library/LaunchAgents` start these at login:

- The Claude app, with `open -a Claude`.
- `claude remote-control --spawn same-dir --permission-mode auto --no-create-session-in-dir`, kept
  running, so I can start sessions on this Mac from claude.ai/code or the Claude mobile app.
- [`phone-sessions-mac.sh`](../phone-sessions/phone-sessions-mac.sh), which reopens those sessions
  after that server stopped, as it does after 10 minutes without a network.
- `claude update`, at login and every hour, since neither that server nor the Claude app updates
  Claude Code in the terminal.
- Firefox, once the network answers. Firefox here loads every tab it restores at launch, and a tab
  loaded before the Wi-Fi is up keeps its error page, so this script replaces Firefox's own Open at
  Login:

  ```zsh
  #!/bin/zsh
  probe=https://detectportal.firefox.com/success.txt
  max_wait_s=300

  note() { print "$(date '+%F %T') $*" }

  start=$(date +%s)
  until curl -fs -o /dev/null --max-time 3 $probe; do
    if (( $(date +%s) - start >= max_wait_s )); then
      note "no network after $max_wait_s s"
      break
    fi
    sleep 1
  done
  note "waited $(( $(date +%s) - start )) s"

  if pgrep -xq firefox; then
    note "Firefox already running"
  else
    open -a Firefox
  fi
  ```

- Syncthing, as a Homebrew service.
- RustDesk, with its window hidden, through [rustdesk-at-login](../rustdesk-at-login/install.sh)
  from this repository.
- The [energy sampler](../energy/install.sh), the [lock listener and presence
  share](../presence/install.sh) and the [security news fetcher](../security-news/install.sh) from
  this repository, which [what you get](what-you-get.md) explains.

Added on 7 December 2026 from the list of programs Claude made for me, which `myhelp` prints, not
read from the Mac itself:

- [lid-sleep](../lid-sleep/lid-sleep.sh), which turns the display off when the lid closes, with
  sleep kept off, and keeps it on but dimmed while a Claude session works, so the Mac does not lock.
  Since 26 December 2026 `display-black` beside it keeps it on until the battery is down to 30%, so
  that the Mac joins the iPhone's hotspot with the lid shut, and locks the Mac as the lid opens.
- [display-maximise](../display-maximise/install.sh) and [dock-gap](../dock-gap/install.sh) from
  this repository.
- [archive-banners](../archive-banners/install.sh), which closes the Claude app's "Claude archived"
  and "Claude moved to top level" banners and leaves its other notifications, added on 22 December
  2026.
- Local dreaming: while it is on, a local model with no internet reads Claude transcripts and
  transcribes recorded meetings, as [the local-dream skill](../skills/local-dream/SKILL.md) says.
- A training queue that runs queued model training one job at a time, lid open or shut, and says how
  much memory and time each job takes, from the earlier runs of its script and model, and
  `away-apps`, which quits Firefox, Chrome, Signal and Slack whenever the lid shuts while training
  or local dreaming runs and opens them again as the lid opens.
- A keeper of macOS's mic and camera log lines, which a check of my hours reads.
- A RustDesk helper that adds each device this Mac's RustDesk saves to the Linux desktop's RustDesk,
  without its password.
- [rustdesk-airdrop](../rustdesk-airdrop/install.sh), a root service in `/Library/LaunchDaemons`
  that turns AirDrop's link off while RustDesk is connected, added on 31 December 2026.
- An OpenCode plugin, `~/.config/opencode/plugins/ollama-on-demand.js`, which starts Ollama when I
  send a local model a message and stops it once no model is loaded or OpenCode closes, added on 30
  December 2026. The `ollama` provider in `opencode.jsonc` sets `baseURL` to
  `http://127.0.0.1:11436/v1` and lists the model:

  ```js
  // Starts Ollama when a session sends a local model a message, and stops it once it is unused.
  import { execFile, spawn } from "node:child_process"

  const HOST = "127.0.0.1:11436" // not 11434: recall stops the server it started there
  const CHECK_AFTER = 6 * 60_000 // Ollama unloads a model 5 minutes after its last answer

  // OpenCode loads a plugin once per folder, all in one process.
  const shared = (globalThis.ollamaOnDemand ??= { server: undefined, starting: undefined, timer: undefined })

  const get = (path) =>
    fetch(`http://${HOST}${path}`, { signal: AbortSignal.timeout(2000) }).then((r) => r.json(), () => undefined)

  function stop() {
    shared.server?.stdin.end()
    shared.server = undefined
  }

  async function start() {
    if (await get("/api/version")) return
    stop()
    // The shell ends Ollama when its input closes, so a crash of OpenCode stops it too.
    shared.server = spawn("/bin/sh", ["-c", "/opt/homebrew/bin/ollama serve & cat; kill $!; wait"], {
      stdio: ["pipe", "ignore", "ignore"],
      env: { ...process.env, OLLAMA_HOST: HOST, OLLAMA_FLASH_ATTENTION: "1", OLLAMA_KV_CACHE_TYPE: "q8_0" },
    })
    shared.server.unref()
    for (let i = 0; i < 100; i++) {
      await new Promise((done) => setTimeout(done, 100))
      if (await get("/api/version")) return
    }
    stop()
    throw new Error("Ollama did not start within 10 seconds")
  }

  // Ollama runs each model in a child process, from the start of loading until it unloads.
  const holdsModel = () =>
    new Promise((done) =>
      execFile("/bin/sh", ["-c", `pgrep -P "$(pgrep -P ${shared.server.pid} ollama)"`], (error) =>
        done(typeof error?.code !== "number"),
      ),
    )

  function stopWhenUnused() {
    clearTimeout(shared.timer)
    shared.timer = setTimeout(async () => {
      if (!shared.server) return
      if (await holdsModel()) return stopWhenUnused()
      stop()
    }, CHECK_AFTER)
    shared.timer.unref?.()
  }

  export default {
    id: "ollama-on-demand",
    async setup(ctx) {
      await ctx.session.hook(
        "http.request",
        async () => {
          shared.starting ??= start().finally(() => (shared.starting = undefined))
          await shared.starting
          stopWhenUnused()
        },
        { providerID: "ollama" },
      )
    },
  }
  ```

## Commands

Also from that list:

| Command | What it does |
| --- | --- |
| `hotspot`, `h` | joins the iPhone's hotspot through Control Center and holds it until I type `h` again; a helper then goes back to the office or home Wi-Fi once it is in range |
| `macbooks` | lists the MacBooks on the network I am on, with each model's name from Apple's pages |
| `pause`, `resume` | from this repository, see [what you get](what-you-get.md) |
| `pw` | copies an easy-to-type password until Enter, a screen lock or a restart |
| `myhelp` | lists the programs Claude made for me, on this Mac and on the [Linux desktop](linux.md) |
