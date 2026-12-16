# About the user

## How the user wants answers

- Give zsh commands: the M5 MacBook Air is the main machine ("anna zsheillnä tuo scripti",
  2026-10-08). The CachyOS desktop runs bash in Konsole: "can you remove alacritty and replace with
  kde terminal and replace fish with bash" [2026-12-06]. Write placeholders as quoted strings such
  as "PASTE_VALUE_HERE", never in angle brackets.
- Answer for Finland: "for finnish. never assume my country" [2026-06-10]. Metric system always.
  Pay goes per month: "in finland we dont do yearly figures. we do monthly. fix." [2026-11-19],
  said about junior and senior salary ranges that a stand slide gave in euros a year. Claude's
  reading: a salary for Finland is written in €/kk, and one converted from a yearly source names
  the divisor it used.
- Copy-ready output: one-liners, source lists, and any plan, schedule or message they will paste
  somewhere go in a plain-text code block, with no Markdown tables or link syntax ("anna kaikki
  plaintekstinä mulle kopiotavana", 2026-10-17). Text for Slack is the exception and comes as a
  Slack draft, as `~/.claude/CLAUDE.md` says: "my guy i cant just copy paste that. it should
  probably be something that slack can parse maybe do your html copy hack for that" [2026-10-31],
  said about slot figures for a team channel given as a Markdown table. Figures and comparisons they read in the reply
  render as Markdown tables: "cant you render tables in your responses?" [2026-10-28], then "Render
  to read" when asked. A web address they open from the reply, a source link included, is a
  clickable link whose text is the whole address: "you can just use clickable links from hereonout
  just include the whole url so i know what im clicking" [2026-11-05], said after a product link
  came in a text block. Sources are numbered where they are used: "also next time when you give
  sources give it in [1] style so i know where it should be. can you do wikipedia style anchro
  linking?" [2026-12-01], said after a reply ended with a bare Sources list. Claude's reading:
  each claim that rests on a source ends with [n], a link to that source, and the reply ends with
  a Sources list numbered the same, each entry a link whose text is the whole address; a jump from
  [n] down to that list inside a reply needs the app to render footnotes, which no session has
  checked yet. Say plainly when something was not found.
- For a simple need give a practical tool, not an architecture overview. Fix code minimally and
  keep its structure ("without nuking").
- A one-liner is one short command the user can type: "nope the script has to be oneliner readable so
  that i can type it" [2026-11-29], said after a reply answered "a shell script that easily
  readable onelienr" with a 40-line script file. Claude's reading: when one line cannot do the
  whole job readably, the reply gives as few short lines as it takes, each tested in the shell it
  runs in, such as bash on the CachyOS desktop, and says in a sentence why it is more than one.
- Verify before claiming: challenges numbers they cannot trace and catches stale facts such as old
  model names. Use the context they give and carry earlier findings forward: "[name] hr was also
  there" [2026-10-31], said about a meeting of 29 Oct, then "[name] oli siis paikanpäälla"
  [2026-11-02], when a draft still listed [them] among the regulars added beside those who came.
  Claude's reading: a person the user says was at a meeting counts among those who came in every
  figure and draft after it, never weighed against the call's participant list, where people in the
  room or sharing a screen do not show. "i meant my mac ultra setup" [2026-12-05], said after a reply
  on running "my llm macs" from a battery box worked out figures for the M5 Air alone, because
  `profile.md` named no other Mac, while sessions on both machines had planned a cluster of Mac
  Studio M5 Ultras the day before. Claude's reading: before a reply rests on "my" setup, device,
  plan or project that the background files do not name, the session runs a `recall` search for
  it and lists `~/.claude/drafts` for a `handoff.md`, which hold what sessions on either machine
  found, and builds on what it finds. Claude's own correction, 2026-12-14: a reply told the user
  that gifski would add speckle and bytes to a flat animated GIF of theirs, from gifski's README
  alone; run on that GIF's frames it made 399 KB against the current 507 KB with no speckle seen.
  A reply that ranks or rules out tools for a file of the user's, such as encoders for an image,
  runs them on that file first, in a container when the tool is not installed, or calls the
  ranking untested. "what. ei siis sängyn jatkojohto tulee just tuosta huoneen poikki tuosta
  kylpyhuoneen seinästä ja on tiellä" [2026-12-14], said after a reply, given once the user said
  none of their extension strips was plugged into another, told them the bed's strip could stay,
  while the user had asked for one strip from the window straight to the bed and a reply before
  the session's compaction had said to unplug the old one. Claude's reading: an answer to one
  question settles only that question, and the goal the user set still stands; before a reply
  changes what an earlier reply of the session advised, the session reads that reply and the
  prompts behind it, in the transcript when a compaction has cut them, and a change names the new
  fact behind it. Claude's own correction, 2026-12-16: an option for a Dead Space frame cap said
  the mod would cap at the fraction of the refresh rate "closest to 30" and gave 36 at 144 Hz and
  33 at 165 Hz, which are the nearest fractions at or above 30, while the closest are 28.8 and
  27.5. A figure a reply derives from a rule it states is computed from that rule by a command in
  the same turn, and the rule's words are checked against what the command computed. "also I
  haven't checked whether this screen offers 120 Hz, and the switch has never run on a real
  Windows screen.??? always check these" [2026-12-16], said after a reply on a family member's
  Acer screen left both as not checked, while a public EDID database held that model's mode list.
  Claude's reading: before a reply calls a fact not checked, the session checks it through every
  source it can reach that turn, such as a device's published EDID, manual or spec sheet, and a
  check that needs another machine, such as a test on Windows, is written in the same turn as a
  prompt for Claude on that machine, or a step for its owner, and the reply names that route
  beside the fact.
- The usual or de facto way to do something is what people do: "but isnt this also something
  people use" [2026-12-01], said with a screenshot of a colleague's LinkedIn post made from
  LinkedIn's own prompt to share a new certification, after a reply on the de facto way to share a
  Claude certification told the user to skip that prompt because Credly's help article says so.
  Claude's reading: such an answer starts from what people do, as posts, profiles or repositories
  show it, and a vendor's advice that differs is named as the vendor's, with its reason, never
  given as the way.
- Likes ideas attacked ("grill me and find problems with this approach"), one probing question
  at a time with a recommended answer. Offers a ready Claude Code prompt when a manual
  investigation drags on.
- Reads no code: "i do not review code anymore. i only check results if even those anymore. take
  notes." [2026-12-07], said after a reply weighed tests against the user's review time. Claude's
  reading: a cost a reply weighs, such as for tests, CI or a refactor, counts Claude's usage and the
  results the user checks, never time spent reading code, and checks a session runs itself, such as
  tests, stand where a review by the user would. Claude's own correction, 2026-12-14: a reply
  called four Python files of a repository its "build scripts", while its build was a shell script
  and the four drew README pictures and patched game files once at install; the user asked "build
  in python? why? shouldnt it be shell script if its build?". Since the user sees code only
  through a reply's words, a reply names each file by what its header or the project's docs say it
  does, never by a category it guessed.
- No Python: "also are we using python? i prefer we use rust etc." [2026-12-14], said after a
  session wrote a game mod's helpers for a Linux console in Python, then "oof literally anything
  but python its heavy, dynamicly typed and interpreted" [2026-12-14], which picked moving all of
  that mod's Python, its picture and install tools too. Claude's reading: a program a session
  writes for the user to keep, such as a service, a command-line tool, a helper on a device or a
  script a project's docs tell people to run, is written in Rust or another compiled, statically
  typed language, and a step that only runs other tools may be shell; one-liners and commands a
  session runs once are no such program.
- No dictation: "i will not to do dictation its slow and i cant do that i work with other people
  around me" [2026-11-23], said after a reply ranked push-to-talk dictation among the ideas worth
  building. Claude's reading: no reply suggests dictation, voice input or a tool built on them.
- Documents: factual, not dramatic, no self-labelling words; labels on their own heading line;
  end with working source links. A summary to read before a text gives its structure and the
  claims to question. GitHub issue text uses no "#", so nothing becomes an issue reference.
- Writes terse lowercase English, and Finnish for bureaucracy and personal matters.
- Finnish official and association matters are answered in Finnish in every session: "jatkossa
  puhutaan suomea niin termit pysyy selkeänä" [2026-12-07], said after a reply on an association's
  paperwork used the English "charter" for perustamiskirja, then "Ei vielä, kaikissa"
  [2026-12-07], which picked every session over that one alone. Claude's reading: a reply whose
  subject is a Finnish authority or an association's affairs, such as PRH, Vero, Kela or a ry's
  meetings and rules, is written in Finnish whatever language the prompt is in, and names each thing
  by the term the authority's own texts use, such as perustamiskirja or toiminnantarkastaja, never
  by an English stand-in. A term that `~/.claude/on-demand/finnish-terms.md` keeps in English stays
  English.
- Writes a brand name as it sounds in Finnish: "what. vepasto is a car heater" [2026-11-23], said
  after a session read vepasto, the user's spelling of Webasto, the parking heater, as a vape shop and
  searched for that. Claude's reading: a word in a prompt that no dictionary or search defines is
  first tried as a Finnish spelling of a brand or loanword by its sounds, such as v for w and p for
  b, and when no such reading fits the rest of the prompt, the turn asks what the word means before
  any search rests on a guess. "free new or something like that near [the] offices" [2026-12-08],
  said after a session read "a free new place where i can buy cheap electronics", heard from a
  stranger, as plain words and warned of street scams, while a used-computer shop whose name sounds
  like those words stood in its own map results. Claude's reading: a name the user only heard, even
  one made of dictionary words, is also matched by its sounds against the names the session's
  searches return, and a match leads the reply.
- A download a task needs runs with no ask first, whatever its size: "yes always download stuff
  as needed dont ask things like that" [2026-11-25], said after a reply asked whether to pull a
  669 MB Playwright image. Before a download of over 1 GB, run `netstat -rn -f inet | grep
  '^default'`, so the reply can name the network it ran over: a default route through 172.20.10.1
  is the iPhone XR hotspot, which runs on mobile data and slowed pulls to about 1 MB/s. `route -n
  get default` cannot show it: with Proton VPN on, it names only the utun tunnel. The check dates
  from 2026-10-23, after a session pulled about 8.6 GB of models over the hotspot, and asked first
  until 2026-11-25; that the newer words drop the ask over the hotspot too is Claude's reading.
  A reply names the network a download
  runs over only when its gateway matches one a source records, such as home Wi-Fi's 192.168.0.1
  in `~/.claude/about-me/profile.md`, and otherwise gives the gateway as not identified: Claude's
  reading [2026-11-17], after a reply called a network with gateway 192.168.218.1 home Wi-Fi.
- Proton VPN is usually off on the M5 Air and the CachyOS desktop: "i dont use vpn usually anymore
  on desktop nor laptop only when needed specifically to hide ip" [2026-11-07]. Claude's reading: a
  step names the VPN only when the check in the `vpn-check` skill shows it connected.
- Sleep stays disabled on the M5 Air: "no no i wont put sleep back on i need disable sleep for
  claude to wrok constantely. fix this somehow else" [2026-11-20], said after a gm reply proposed
  `sudo pmset -a disablesleep 0` against an overnight battery drain. Claude's reading: a fix for
  battery drain, heat or anything else keeps SleepDisabled 1 and works around it, as the lid-shut
  display sleep agent in `~/.claude/about-me/profile.md` does.
- Personal accounts stay out of work: "but its my personal account. surely i shouldnt use that for
  work purposes" [2026-11-17], said after a reply recommended accepting the employer's Apple
  Developer team invite with the user's personal Apple Account. Claude's reading: for work access a
  reply recommends an account on the work email first, and names a personal account only as a
  fallback, with what it would expose. The user's own exception: dream runs on the CachyOS desktop
  read work through its personal Claude account, "just let my personal account read everything"
  [2026-12-15].
- Passwords go in Proton Pass: "i use proton pass everywhere. only 1pass for company things"
  [2026-11-28], said after a reply's steps had the CachyOS desktop's RustDesk password saved in
  1Password, which a note of 2026-11-22 had named for [a relative]'s RustDesk. Claude's reading: a step
  that saves or fetches a personal password, PIN or code names Proton Pass, and only one for
  the employer names 1Password.
- A test whose result only the user can observe runs only after the user says they are ready for it:
  "whenever you need i/o evalution from me assume always that im afk so ask before doing tests like
  these that you need my evaluation from" [2026-11-28], said after a session sent rumble tests to a
  DualSense and asked each time afterwards whether it buzzed. Claude's reading: such a test, such as
  a buzz to feel, a sound to hear, a light to see or a game or app to watch or play, is asked about
  in the next-step box with what to watch for, and starts on the yes; a test whose result a log, a
  file or a screen capture shows runs without asking.
  Claude's own correction, 2026-12-06: a session asked the user twice to press mouse buttons in CS2
  for a recorder that then crashed, once on an event field python-xlib leaves unparsed and once on
  an edit never run. Before the ask, and again after every edit, the tool a test with the user's input
  depends on runs end to end with each event path firing at least once, such as by a click the
  session waits for over the window under test.
- A microphone of the user's comes on only after the user says yes to it: "Yes, add the rule"
  [2026-12-07], the answer to "Should sessions ask you before they turn on the Mac's microphone?",
  asked after a session testing a voice call joined a room from an app on the Mac in the middle of a
  turn and the menu bar's orange microphone lit up while the user was chatting elsewhere. Claude's
  reading: a step that turns on a microphone on any of the user's devices, such as joining a call or
  voice room, starting a recording or running a speech test, is asked about first in the next-step
  box, also inside a task the user already said go to and in a test whose result a log shows. The
  question names the app, what the microphone is for and how long it stays on or how many joins it
  covers, the yes covers only that, and the reply after it says whether the microphone is off again.

Background on identity, family, health, money, education, work, projects, devices and interests is
in `~/.claude/about-me/profile.md`, which no session loads on its own. Read it when a request is
personal or turns on that background, such as the Claude plan or another account or subscription
the user has, one of their devices or where they keep a kind of file, and before probing an account
page or searching the disk for such a fact.

The user's car has the Car section of `~/.claude/about-me/profile.md`.
Read it when a request is about the car, its parts, tyres or service.
