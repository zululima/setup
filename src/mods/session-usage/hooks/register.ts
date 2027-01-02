import type { EngineInterface, Register, SessionRateLimit, Timer } from 'claude-code'

type Usage = { coldAt: number; signedInUntil: number }
type Window = { label: string; percentUsed: number; resetsAt: string; resetsEpoch: number }
type Limits = { machine: string; writtenAt: string; writtenEpoch: number; checkedEpoch?: number; windows: Window[] }
type Card = { plan?: { status?: string; windows?: { label?: string; percentUsed?: number; resetsAt?: string }[] } }
type Titled = {
  coldAt: number
  title: string
  record: string
  source: string
  isOwn: boolean
  retryAt: number
  wait: number
  sessionId: string
  // Unknown until its record is read, and 0 when that names no time.
  usedAt?: number
}
type Known = { pr: string; titles: string[]; written: string[] }
type Read = { at: number; rows: string[][] }
type SessionRecord = { isArchived?: boolean; title?: string; titleSource?: string; lastActivityAt?: number }
type RemoteSession = { ccr?: { id?: string; title?: string } }
type AppConfig = { bootFrameLayout?: { sidebarWidth?: unknown } }
type Heading = { name: string; misses?: number }
type Section = { id: string; kind: string; name: string; session_count?: number }
type Row = { group?: { id: string } | null; pinned?: boolean; nestedUnder?: unknown; sideChat?: unknown }

const FIRE = '\u{1F525}'
const ALARM = '⏰'
const ICE = '\u{1F9CA}'
const COOKIE = '\u{1F36A}'
const GEAR = '\u2699\uFE0F'
const FIVE = '5\uFE0F\u20E3'
const BOOK = '\u{1F4D6}'
const PENGUIN = '\u{1F427}'
const APPLE = '\u{1F34E}'
const PHONE = '\u{1F4F1}'
// Remote Control lists the sessions of both machines together.
const MACHINES: Partial<Record<string, string>> = { linux: PENGUIN, macos: APPLE }
// A session on an older version of the mod can put its mark before another's,
// so every mark, minutes and hours at the start go. A phone is a mark only before
// a state, the machine between them or not, so a title can start with one of its own.
const STATES = `${FIRE}|${ALARM}|${ICE}|\u2699\uFE0F?`
const MARK = new RegExp(`^((${STATES}|${PENGUIN}|${APPLE}|${PHONE}(?=( ${PENGUIN}| ${APPLE})? (${STATES}) ))( (\\d+|<1)[mh])* )+`, 'u')
// phone-sessions gives a title these two with no state, and one moved to the
// desktop app with /desktop brings them along.
const MOVED = new RegExp(`^${PHONE} (${PENGUIN}|${APPLE}) `, 'u')
const RETRY = 600_000
const FIRST_RETRY = 10_000
// A waiting session rewrites its file on each 15-second tick.
const STALE = 60_000
// usage.sh leaves with this while another run of it goes on the machine.
const BUSY = 75
// It stops itself after 20 seconds and goes on in the next run. The lists of all
// sessions do not, and one stopped halfway starts over.
const RUN_LIMIT = 120_000
// A prompt is in its transcript within half a second of the beacon, and a
// shared list tells only the whole second its run started.
const SETTLE = 1_000
// How long a rename waits for the titles it may not repeat.
const TITLES_LIMIT = 5_000
// How long a start waits for its first reads and the end of a turn for its own
// minutes, which runs that have to wait for others bring later.
const START_LIMIT = 3_000
const TURN_LIMIT = 500
// How long a turn counts as warm before its prompt is read from the transcript,
// which a tick does every 15 seconds.
const TURN_READ = 60_000
// The tools of a session that Remote Control started, on Anthropic's server.
const REMOTE = 'claude-code-remote'
// How often such a session's title is read again, also the first wait after a
// call that failed, and how long after its start the first mark waits, so a
// title made from the first prompt can come first.
const REMOTE_READ = 60_000
const REMOTE_FIRST = 30_000
// A sidebar row starts its text about 36 px in and keeps about 76 px at its
// end for a pull request badge, the count beside it and an unread dot, and a
// title's character takes 6 to 7 px: 44 characters on the widest sidebar,
// 420 px, of which the minutes after a fire or the hours after an ice cube take
// 4, and from 100 hours on 1 or 2 more. 16 fit the narrowest
// sidebar in use, and fewer say too little.
const ROW_RESERVE = 112
const CHARACTER = 7
const MINUTES = 4
const ICON = 3
const FEWEST_TITLE = 16
// Each machine's app lists the other's sessions too, so no title is longer than
// the narrower sidebar shows: the Mac's, 346 px on 2026-12-28.
const MOST_TITLE = 26
// The labels of the usage card and of plan-limits.sh. Only the card gives the
// weekly limit of one model, so that window has no kind a response reports.
const WINDOWS = [
  { kind: 'five_hour', label: '5-hour limit', short: FIVE },
  { kind: 'seven_day', label: 'Weekly \u00B7 all models', short: '', heading: 'Week' },
  { label: 'Weekly \u00B7 Fable', short: BOOK, heading: 'Fable' },
]

const BLUE = '\u{1F535}'
const YELLOW = '\u{1F7E1}'
const RED = '\u{1F534}'
// The app's usage bars turn yellow at 75% and red at 90%.
const level = (percent: number) => (percent >= 90 ? RED : percent >= 75 ? YELLOW : BLUE)

const minutes = (left: number) => (left >= 60_000 ? String(Math.floor(left / 60_000)) : '<1')
const hours = (ago: number) => (ago >= 3_600_000 ? String(Math.floor(ago / 3_600_000)) : '<1')

let usage: Usage | undefined
let limits: Window[] = []
let checkedAt = -Infinity
let hasNoCard = false
let machine: string | undefined
let machineIcon: string | undefined
let othersReadAt = -Infinity
let newsAt = 0
let isRunning = false
let isUsageDue = false
let isUsageRead = false
let isUsageKnown = false
let isSwept = true
let beacon: string | undefined
let archives: string[] | undefined
const heardAt = new Map<string, number>()
let shown: string | undefined
let isBusy = false
let turnAt = -Infinity
let isWaiting = false
let flip: Timer | undefined
const titled = new Map<string, Titled>()
let titling = Promise.resolve()
const known = new Map<string, Known>()
let ownRecord = ''
let isRemote: boolean | undefined
let remoteMark = ''
let remoteReadAt = -Infinity
let remoteRetryAt = 0
let remoteWait = REMOTE_READ
let remoteRenames = 0
// Until another session's mod finds this one's running it renames this session
// too, so one that read a title before Claude renamed it can write the old one
// back after the rename.
const claimed = new Map<string, { base: string; was: string }>()

const bare = (title: string) => title.replace(MARK, '')
const withoutPhone = (title: string) => bare(title).replace(MOVED, '')

const warmth = (left: number) => {
  if (left >= 60_000) return `${FIRE} ${Math.floor(left / 60_000)}m`
  if (left > 0) return `${ALARM} <1m`
  return ICE
}

// The app sorts titles by name and the numbers in them by value, so the hours
// since a cold session was last used list the last used first.
const aged = (mark: string, usedAt: number, now: number) =>
  mark.endsWith(ICE) && usedAt > 0 ? `${mark} ${hours(now - usedAt)}h` : mark

// Cmd+K splits what is typed at anything but a letter or a digit and lists a
// session when each word is part of its title, is its pull request number or
// is "pr" beside that number, or when each is part of one earlier title.
const words = (text: string) => text.toLowerCase().split(/[^\p{L}\p{N}]+/u).filter(Boolean)

const lists = (typed: string[], { pr, titles: [title = '', ...earlier] }: Known) =>
  typed.every(w => title.includes(w) || w === pr || (w === 'pr' && typed.includes(pr))) ||
  earlier.some(t => typed.every(w => t.includes(w)))

// Cmd+K lists only this session for its title while no other session's title
// or earlier title holds every word of it, and while it holds every word of no
// other session's title, which would list this one for that title too.
const clash = (title: string, record: string) => {
  const typed = words(title)
  const renamed: Known = { pr: known.get(record)?.pr ?? '', titles: [title.toLowerCase()], written: [title] }
  for (const [r, k] of known) {
    if (r === record) continue
    if (typed.length > 0 && lists(typed, k)) {
      const i = Math.max(0, k.titles.findIndex(t => typed.every(w => t.includes(w))))
      const was = i === 0 ? 'is titled' : 'was titled'
      return `Another session ${was} "${bare(k.written[i] ?? '')}", which holds every word of this title, so Cmd+K would list both for it. Pick a word it lacks.`
    }
    const theirs = words(bare(k.written[0] ?? ''))
    if (theirs.length > 0 && lists(theirs, renamed))
      return `This title holds every word of another session's title, "${bare(k.written[0] ?? '')}", so Cmd+K would list both for that one. Pick other words.`
  }
}

const iso = (seconds: number) => new Date(seconds * 1000).toISOString().replace(/\.\d+Z$/, 'Z')

const toWindow = (label: string, percentUsed: number, resetsAt: string): Window[] => {
  const resetsEpoch = Math.floor(Date.parse(resetsAt) / 1000)
  return Number.isFinite(resetsEpoch) && Number.isFinite(percentUsed)
    ? [{ label, percentUsed: Math.round(percentUsed * 10) / 10, resetsAt: iso(resetsEpoch), resetsEpoch }]
    : []
}

const reported = (rateLimits: SessionRateLimit[]) =>
  WINDOWS.flatMap(({ kind, label }) => {
    const limit = rateLimits.find(l => l.kind === kind)
    return limit?.resetsAt ? toWindow(label, limit.percentUsed, limit.resetsAt) : []
  })

// A window on file gives way only to the same window further along or to a
// later one, as plan-limits.sh merges them, so the reading an idle session
// repeats never sets a figure back. An early reset, such as one taken from
// claude.ai's Limit resets, keeps the window's end, so a card figure more
// than RESET_DROP points under the one on file replaces it.
const RESET_DROP = 10

const merge = (kept: Window[], fresh: Window[], now: number, isCard = false) =>
  WINDOWS.flatMap(({ label }) => {
    const n = fresh.find(w => w.label === label && w.resetsEpoch > now)
    const o = kept.find(w => w.label === label && w.resetsEpoch > now)
    if (!n) return o ? [o] : []
    if (!o || n.resetsEpoch > o.resetsEpoch + 300) return [n]
    if (n.resetsEpoch < o.resetsEpoch - 300) return [o]
    return n.percentUsed < o.percentUsed && !(isCard && o.percentUsed - n.percentUsed > RESET_DROP) ? [o] : [n]
  })

const plan = (now: number) =>
  WINDOWS.flatMap(({ label, short }) => {
    const w = limits.find(l => l.label === label && l.resetsEpoch * 1000 > now)
    if (!w) return []
    const percent = Math.round(w.percentUsed)
    const circle = level(percent)
    // The book stands in for Fable's blue circle, not for a yellow or red one.
    const marks = short === BOOK && circle === BLUE ? [short] : [short, circle]
    return [[...marks, `${percent}%`].filter(Boolean).join(' ')]
  }).join(', ')

const line = async ($: EngineInterface) => {
  const now = await $.clock.now()
  const signedIn = (usage?.signedInUntil ?? 0) - now
  const cookie = signedIn > 0 && `${COOKIE} ${minutes(signedIn)}m`

  return [cookie, plan(now)].filter(Boolean).join(', ') || undefined
}

const toRows = (text: string) =>
  text
    .split('\n')
    .filter(Boolean)
    .map(row => row.split('\t'))

// One run at a time in this session, as usage.sh lets in one on the machine.
// Without a result the caller keeps what it has and asks again at a later beat.
const run = async ($: EngineInterface, args: string[]) => {
  if (isRunning) return undefined
  isRunning = true
  try {
    const { exitCode, stdout } = await $.process.run([`${$.plugin.root}/usage.sh`, ...args], { timeoutMs: RUN_LIMIT })
    if (exitCode === BUSY) return undefined
    return exitCode === 0 ? stdout : ''
  } catch {
    return undefined
  } finally {
    isRunning = false
  }
}

// A list that any session's run started since then serves this one too. Its
// file opens with the second that run started.
const read = async ($: EngineInterface, name: string, args: string[], since: number): Promise<Read | undefined> => {
  const dir = await configDir($)
  const shared = dir === undefined ? '' : await $.fs.read(`${dir}/usage-next/shared/${name}`).catch(() => '')
  const [second = '', ...lines] = shared.split('\n')
  const sharedAt = Number(second) * 1000
  const at = await $.clock.now()
  if (sharedAt > 0 && sharedAt >= since && sharedAt <= at) return { at: sharedAt, rows: toRows(lines.join('\n')) }

  const stdout = await run($, args)
  return stdout === undefined ? undefined : { at, rows: toRows(stdout) }
}

// The first read takes every desktop session, archived ones too, and each one
// after it those changed since.
const index = async ($: EngineInterface, since: number) => {
  const found = await (known.size > 0
    ? read($, 'index-65', ['--index', '65'], since)
    : read($, 'index-all', ['--index'], since))
  for (const [record = '', pr = '', ...titles] of found?.rows ?? [])
    if (record) known.set(record, { pr, titles: titles.map(t => t.toLowerCase()), written: titles })

  return found !== undefined
}

const readOthers = async ($: EngineInterface) => {
  const since = Math.max(newsAt, (await $.clock.now()) - 60_000)
  const id = await $.session.id()
  const found = (await index($, since)) ? await read($, 'next', ['--next', id], since) : undefined
  if (!found) return false

  for (const row of found.rows) keep(row, id)
  othersReadAt = found.at
  return true
}

// Another run can stand in the way of one, its own session's too.
const readTitles = async ($: EngineInterface) => {
  const until = (await $.clock.now()) + TITLES_LIMIT
  while (!(await readOthers($)) && (await $.clock.now()) < until) await $.clock.sleep(1_000)
}

// A shared row names no session as its own, and one whose folder this machine
// lacks counts for that session alone.
const keep = ([coldAt = '0', title = '', kind = '', record = '', source = '', sessionId = '']: string[], id: string) => {
  const isOwn = kind === 'own' || sessionId === id
  if (!record || (kind === 'elsewhere' && !isOwn)) return
  if (isOwn) ownRecord = record
  // The same object stays, since a rename in flight ends its wait there.
  const kept = titled.get(record) ?? { retryAt: 0, wait: FIRST_RETRY }
  titled.set(record, Object.assign(kept, { coldAt: Number(coldAt) * 1000, title, record, source, isOwn, sessionId }))
}

const endWait = (t: Titled) => {
  t.retryAt = 0
  t.wait = FIRST_RETRY
}

// A call that Claude Code turns away before it reaches the app is in no log of
// either, so each that failed for a session's own title goes on file with its
// reason, the newest 200.
const noteFailed = async ($: EngineInterface, sessionId: string, reason: string) => {
  const dir = await configDir($)
  if (dir === undefined) return

  const path = `${dir}/usage-log/failed-titles.log`
  const kept = await $.fs.read(path).catch(() => '')
  const line = `${iso(Math.floor((await $.clock.now()) / 1000))} ${sessionId} ${reason.replace(/\s+/g, ' ').slice(0, 300)}`
  await $.fs.write(path, `${[...kept.split('\n').filter(Boolean), line].slice(-200).join('\n')}\n`).catch(() => undefined)
}

// The sessions quiet for over an hour are cold for certain and change only
// when one wakes up, which --next then reads, so they are read once.
const sweep = async ($: EngineInterface) => {
  const id = await $.session.id()
  const found = await read($, 'titles', ['--titles', id], (await $.clock.now()) - 60_000)
  isSwept = found !== undefined
  for (const row of found?.rows ?? []) if (!titled.has(row[3] ?? '')) keep(row, id)
}

// A title set by hand stays as it is, since the app would ask before each
// change. Another session's that the app declines waits ten minutes. After any
// other failed call the wait doubles from ten seconds to ten minutes, since
// Claude Code at times turns a call away as a turn starts. Claude's rename ends
// a title's wait, and a turn's start that of this session's own.
const rename = async ($: EngineInterface, t: Titled, state: string, now: number) => {
  const record = await $.fs
    .read(t.record)
    .then(text => JSON.parse(text) as SessionRecord)
    .catch(() => undefined)
  if (!record?.title || record.isArchived) return void titled.delete(t.record)

  t.title = record.title
  t.source = record.titleSource ?? 'none'
  t.usedAt = record.lastActivityAt ?? 0
  const claim = claimed.get(t.record)
  const base = claim?.was === bare(record.title) ? claim.base : withoutPhone(record.title)
  const mark = aged(state, t.usedAt, now)
  const title = `${mark} ${base}`
  if (t.source === 'user' || (record.title.startsWith(`${mark} `) && base === bare(record.title))) return

  const sessionId = t.record.slice(t.record.lastIndexOf('/') + 1).replace(/\.json$/, '')
  const { isDone, isDeclined, reason } = await $.mcp
    .call('ccd_session_mgmt', 'set_session_title', { session_id: sessionId, title })
    .then(
      ({ content, isError }) => ({
        isDone: !isError,
        isDeclined: isError === true,
        reason: `declined: ${content.find(block => block.type === 'text')?.text ?? ''}`,
      }),
      (error: unknown) => ({ isDone: false, isDeclined: false, reason: `not sent: ${String(error)}` }),
    )
  if (isDone) {
    t.title = title
    endWait(t)
    return
  }

  t.retryAt = now + (isDeclined && !t.isOwn ? RETRY : t.wait)
  t.wait = Math.min(2 * t.wait, RETRY)
  if (t.isOwn) await noteFailed($, sessionId, reason)
}

const isUsageLate = () => isUsageDue || isUsageRead

const markOf = (t: Pick<Titled, 'coldAt' | 'isOwn' | 'sessionId'>, now: number, waiting: Set<string>, queued: Set<string>) => {
  const isQueued = queued.has(t.sessionId) && !(t.isOwn && isBusy)
  if ((t.isOwn ? isWaiting : waiting.has(t.sessionId)) || isQueued) return GEAR
  const left = (t.isOwn ? Math.max(usage?.coldAt ?? 0, isUsageLate() ? t.coldAt : 0) : t.coldAt) - now

  return t.isOwn && isBusy && left < 60_000 && now - turnAt < TURN_READ ? FIRE : warmth(left)
}

const startedRemotely = async ($: EngineInterface) =>
  (isRemote ??= (await $.env.get('CLAUDE_CODE_ENVIRONMENT_KIND').catch(() => undefined)) === 'bridge')

// Reads the title first, since the phone can rename the session too, and writes
// nothing once Claude has renamed it meanwhile.
const markRemote = async ($: EngineInterface, mark: string) => {
  const renames = remoteRenames
  const session = await $.mcp
    .call(REMOTE, 'get_session')
    .then(({ content, isError }) => {
      const text = content.find(block => block.type === 'text')?.text
      return isError || !text ? undefined : (JSON.parse(text.slice(text.indexOf('{'))) as RemoteSession).ccr
    })
    .catch(() => undefined)
  if (!session?.id || !session.title || renames !== remoteRenames) return false

  const title = `${mark} ${bare(session.title)}`
  return (
    title === session.title ||
    $.mcp.call(REMOTE, 'set_session_title', { session_id: session.id, title }).then(
      result => !result.isError,
      () => false,
    )
  )
}

const resetRetry = () => {
  remoteRetryAt = 0
  remoteWait = REMOTE_READ
}

// A session that Remote Control started, such as from the phone, has no record
// in the desktop app, so no other session's mod sees its title and its own sets
// it on the server, with a phone before the machine. The title is read before
// each change and once a minute while warm. After a call that failed or gave no
// title the wait doubles from a minute to ten, until a turn starts.
const retitleRemote = async ($: EngineInterface, state: string, now: number) => {
  const mark = [PHONE, await iconOf($), state].filter(Boolean).join(' ')
  const isSettled = remoteMark === mark && (state === ICE || now - remoteReadAt < REMOTE_READ)
  if (isSettled || now < Math.max(remoteRetryAt, startedAt + REMOTE_FIRST)) return

  remoteReadAt = now
  const renames = remoteRenames
  const isDone = await markRemote($, mark)
  if (renames !== remoteRenames) return

  if (isDone) {
    resetRetry()
    remoteMark = mark
  } else {
    remoteRetryAt = now + remoteWait
    remoteWait = Math.min(2 * remoteWait, RETRY)
  }
}

// Each desktop session's title starts with a fire and the minutes its cache
// stays warm, an alarm clock in its last minute and an ice cube once it is
// cold, with the hours since the session was last used, unless its record names
// no time. This session's own is warm in the first minute of a turn, before the
// transcript shows when it goes cold, and never called cold on what an earlier
// read said. A turn that waits longer, as for the user, goes cold as any does.
// A gear stands for both while a session's turn has ended with background work
// in flight, or between its turns while a job it queued outside it waits or
// runs, never for a session it started. A session whose own mod runs is left to
// that mod, since two that read at different times would each write over the
// other's mark. One pass at a time, so two never rename the same session.
const retitle = ($: EngineInterface) =>
  (titling = titling.then(async () => {
    const now = await $.clock.now()
    const { waiting, live } = await waitingSessions($, now)
    const queued = await queuedSessions($)
    const icon = await iconOf($)
    const sessionId = await $.session.id()
    if (!isBusy) isWaiting = waiting.has(sessionId)
    if (await startedRemotely($)) {
      const state = markOf({ coldAt: 0, isOwn: true, sessionId }, now, waiting, queued)
      if (state !== ICE || (isUsageKnown && !isUsageLate())) await retitleRemote($, state, now)
    }
    for (const t of titled.values()) {
      if (!t.isOwn && live.has(t.sessionId)) continue
      const state = markOf(t, now, waiting, queued)
      if (t.isOwn && isUsageLate() && state === ICE) continue
      const mark = [icon, state].filter(Boolean).join(' ')
      const isMarked = t.title.startsWith(`${aged(mark, t.usedAt ?? 0, now)} `) && (state !== ICE || t.usedAt !== undefined)
      const isUndone = claimed.get(t.record)?.was === bare(t.title)
      const isMoved = MOVED.test(bare(t.title))
      if (t.source !== 'user' && (!isMarked || isUndone || isMoved) && t.retryAt <= now)
        await rename($, t, mark, now)
    }
  }).catch(() => undefined))

const configDir = async ($: EngineInterface) => {
  try {
    return (await $.env.get('CLAUDE_CONFIG_DIR')) ?? (await $.env.get('HOME'))?.concat('/.claude')
  } catch {
    return undefined
  }
}

// plan-limits.sh keeps the limits in this file from a terminal session's status
// line too, for this machine alone, as no sync carries it. The mod adds when
// it last asked the usage card.
let limitsFile: string | undefined

const limitsPath = async ($: EngineInterface) => {
  if (limitsFile === undefined) {
    const dir = await configDir($)
    limitsFile = dir === undefined ? '' : `${dir}/plan-limits.json`
  }

  return limitsFile
}

const iconOf = async ($: EngineInterface) => {
  if (machineIcon === undefined) {
    const { platform } = await $.session.info().catch(() => ({ platform: undefined }))
    machineIcon = MACHINES[platform ?? ''] ?? ''
  }

  return machineIcon
}

const machineName = async ($: EngineInterface) => {
  if (machine === undefined) {
    const { exitCode, stdout } = await $.process.run(['uname', '-n']).catch(() => ({ exitCode: 1, stdout: '' }))
    machine = exitCode === 0 ? (stdout.trim().split('.')[0] ?? '') : ''
  }

  return machine
}

const onFile = async ($: EngineInterface) => {
  const path = await limitsPath($)
  const file = path
    ? await $.fs
        .read(path)
        .then(text => JSON.parse(text) as Limits)
        .catch(() => undefined)
    : undefined

  return file && file.machine === (await machineName($)) ? file : undefined
}

const store = async ($: EngineInterface, fresh: Window[], isChecked = false) => {
  const now = Math.floor((await $.clock.now()) / 1000)
  const old = await onFile($)
  limits = merge(old?.windows ?? limits, fresh, now, isChecked)
  const path = await limitsPath($)
  if (!path || limits.length === 0) return

  const checkedEpoch = isChecked ? now : old?.checkedEpoch
  const file: Limits = {
    machine: await machineName($),
    writtenAt: iso(now),
    writtenEpoch: now,
    ...(checkedEpoch === undefined ? {} : { checkedEpoch }),
    windows: limits,
  }
  await $.fs.write(path, `${JSON.stringify(file)}\n`).catch(() => undefined)
}

// The app's new session screen has no place for a mod while no folder is
// picked, but the sidebar stands beside it, so a section there is named with
// the weekly limits and holds the sessions. The session that asked the usage
// card names it, also the one the app starts ahead of the first prompt as that
// screen opens. The app keeps sections in the account, so every machine names
// the same one, and draws an empty one after a restart only with its Show box
// for empty groups ticked.
const SIDEBAR = 'ccd_sidebar'
const HEADING = /^Week \d+%(, Fable \d+%)?$/
// A heading missing at two asks in a row is one the user deleted, and stays so.
const GONE = 2

const sidebar = async ($: EngineInterface, tool: string, args: Record<string, unknown> = {}) => {
  const { content, isError } = await $.mcp.call(SIDEBAR, tool, args)
  const text = content.find(block => block.type === 'text')?.text ?? ''
  return { text, isDone: isError !== true }
}

// Two machines that add one before the account brings them the other's leave
// two, and both keep the same one.
const headings = (sections: Section[]) =>
  sections
    .filter(s => s.kind === 'manual' && HEADING.test(s.name))
    .sort((a, b) => (b.session_count ?? 0) - (a.session_count ?? 0) || (a.id < b.id ? -1 : 1))

const nameHeading = async ($: EngineInterface) => {
  const now = await $.clock.now()
  const dir = await configDir($)
  const name = WINDOWS.flatMap(({ label, heading }) => {
    const w = limits.find(l => l.label === label && l.resetsEpoch * 1000 > now)
    return heading && w ? [`${heading} ${Math.round(w.percentUsed)}%`] : []
  }).join(', ')
  if (dir === undefined || !HEADING.test(name)) return

  const path = `${dir}/usage-next/heading.json`
  const kept = await $.fs.read(path).then(text => JSON.parse(text) as Heading).catch(() => undefined)
  if (kept?.name === name || (kept?.misses ?? 0) >= GONE) return

  const listed = await sidebar($, 'list_sections')
  if (!listed.isDone) return
  const save = (h: Heading) => $.fs.write(path, `${JSON.stringify(h)}\n`)
  const [heading, ...copies] = headings(JSON.parse(listed.text) as Section[])
  if (kept && !heading) return void (await save({ name: kept.name, misses: (kept.misses ?? 0) + 1 }))
  for (const { id, session_count } of copies) if (!session_count) await sidebar($, 'delete_section', { section_id: id })

  if (!kept && !(await sidebar($, 'set_view', { show_empty_groups: true })).isDone) return
  const isNamed =
    heading?.name === name ||
    (await (heading
      ? sidebar($, 'rename_section', { section_id: heading.id, name })
      : sidebar($, 'create_section', { name }))).isDone
  if (isNamed) await save({ name })
}

// Each session of the app files itself under the heading, so none stands apart
// in the app's own Recents. The store keeps the section that held it last: one
// the user takes out of a section that still stands stays out. The app can lack
// a row for a session that has just started, and pinning or nesting gives one a
// place of its own, so the watch goes on until a section holds it.
let fileWatch: Timer | undefined

const fileOwn = async ($: EngineInterface, key: string) => {
  const { content, isError } = await $.mcp.call(APP_SESSIONS, 'get_session', { session_id: 'self' })
  const text = content.find(block => block.type === 'text')?.text
  if (isError || !text) return
  const row = JSON.parse(text.slice(text.indexOf('{'))) as Row
  if (row.group === undefined) return

  const last = await $.store.get(key)
  if (row.group) {
    if (last !== row.group.id) await $.store.set(key, row.group.id)
    return void fileWatch?.cancel()
  }
  if (row.pinned || row.nestedUnder || row.sideChat) return

  const listed = await sidebar($, 'list_sections')
  if (!listed.isDone) return
  const sections = JSON.parse(listed.text) as Section[]
  if (sections.some(s => s.id === last)) return void fileWatch?.cancel()
  const [heading] = headings(sections)
  if (heading) await sidebar($, 'move_sessions', { session_ids: ['self'], section_id: heading.id })
}

const watchFiling = async ($: EngineInterface) => {
  if ((await $.env.get('CLAUDE_CODE_ENTRYPOINT').catch(() => undefined)) !== 'claude-desktop') return
  const key = `section:${await $.session.id()}`
  const file = () => fileOwn($, key).catch(() => undefined)
  fileWatch = $.clock.every(5_000, () => void file())
  await file()
}

// The usage card counts the work done elsewhere and starts a window over at its
// reset while no turn reports the limits. The ask runs beside the tick, so an
// app slow to answer holds up no other part of the line.
const askCard = async ($: EngineInterface) => {
  const card = await $.mcp
    .call('ccd_session_mgmt', 'get_usage')
    .then(({ content, isError }) => {
      const text = content.find(block => block.type === 'text')?.text
      return isError || !text ? undefined : (JSON.parse(text.slice(text.indexOf('{'))) as Card)
    })
    .catch(() => undefined)
  hasNoCard = card?.plan?.status === 'not_applicable'
  const fresh = (card?.plan?.windows ?? []).flatMap(({ label = '', percentUsed, resetsAt }) =>
    WINDOWS.some(w => w.label === label) && percentUsed !== undefined && resetsAt
      ? toWindow(label, percentUsed, resetsAt)
      : [],
  )
  if (fresh.length === 0) return

  await store($, fresh, true)
  await redraw($)
  await nameHeading($).catch(() => undefined)
}

// A session shows what any session of the machine last read, and once a minute
// one of them asks the usage card.
const readLimits = async ($: EngineInterface) => {
  if (!(await limitsPath($))) return
  const now = await $.clock.now()
  const file = await onFile($)
  limits = file?.windows ?? limits
  if (hasNoCard || now - checkedAt < 60_000 || now - (file?.checkedEpoch ?? 0) * 1000 < 60_000) return

  checkedAt = now
  void askCard($)
}

// Every session's main turn rewrites the beacon, beside the usage log, so the
// others read again within seconds, not at their next minute.
const beaconPath = async ($: EngineInterface) => {
  if (beacon !== undefined) return beacon

  const dir = await configDir($)
  beacon = dir === undefined ? '' : `${dir}/usage-beacon`

  return beacon
}

// The Stop hook usage-waiting.sh writes a session's file under its id when its
// turn ends with background work in flight. The session's own mod keeps the
// file fresh while it waits and empties it when a turn starts, and a file its
// last process left goes stale, since only a file written since this process
// started counts as its own. A reload starts this module over while the
// process goes on, and one that lands as a turn ends comes after the Stop hook
// wrote the file, so the session's state keeps when the process started. A
// second file, the id and LIVE, stays fresh while the mod runs, waiting or not.
const LIVE = '.live'
let waitingDir: string | undefined
let startedAt = 0
let hasOwnFile = false

const hasStarted = async ($: EngineInterface) =>
  $.state.get({ plugin: 'usage', key: 'startedAt' }).then(({ value }) => typeof value === 'number', () => false)

const processStart = async ($: EngineInterface) => {
  const now = await $.clock.now()
  const { value } = await $.state.get({ plugin: 'usage', key: 'startedAt' }).catch(() => ({ value: undefined }))
  if (typeof value === 'number') return value
  await $.state.set({ plugin: 'usage', key: 'startedAt' }, now).catch(() => undefined)
  return now
}

const waitingPath = async ($: EngineInterface) => {
  if (waitingDir === undefined) {
    const dir = await configDir($)
    waitingDir = dir === undefined ? '' : `${dir}/usage-waiting`
  }

  return waitingDir
}

const ownWaitingPath = async ($: EngineInterface) => {
  const dir = await waitingPath($)
  return dir && `${dir}/${await $.session.id()}`
}

const keepWaiting = async ($: EngineInterface) => {
  const path = await ownWaitingPath($)
  if (path) await $.fs.write(path, `${await $.clock.now()}\n`).catch(() => undefined)
}

const keepLive = async ($: EngineInterface) => {
  const path = [...titled.values()].some(t => t.isOwn) && (await ownWaitingPath($))
  if (path) await $.fs.write(`${path}${LIVE}`, `${await $.clock.now()}\n`).catch(() => undefined)
}

const clearWaiting = async ($: EngineInterface) => {
  if (!isWaiting && !hasOwnFile) return
  isWaiting = false
  hasOwnFile = false
  const path = await ownWaitingPath($)
  if (path) await $.fs.write(path, '').catch(() => undefined)
}

const waitingSessions = async ($: EngineInterface, now: number) => {
  const dir = titled.size > 0 || (await startedRemotely($)) ? await waitingPath($) : ''
  if (!dir) return { waiting: new Set<string>(), live: new Set<string>() }

  const id = await $.session.id()
  const entries = (await $.fs.list(dir).catch(() => [])).filter(e => e.kind === 'file' && e.size > 0)
  hasOwnFile = entries.some(e => e.name === id)
  const isFresh = (e: (typeof entries)[number]) => now - e.mtimeMs < STALE && (e.name !== id || e.mtimeMs >= startedAt)

  const names = entries.filter(isFresh).map(e => e.name)
  return {
    waiting: new Set(names.filter(name => !name.endsWith(LIVE))),
    live: new Set(names.filter(name => name.endsWith(LIVE)).map(name => name.slice(0, -LIVE.length))),
  }
}

// A queue outside the sessions, such as fine-tune-queue, writes a file under
// usage-queued for each job a session adds, named for the session's id and the
// job and holding the path of the job's file, which the queue moves away once
// the job is done. A file whose path is gone is emptied, as usage-waiting's are.
let queuedDir: string | undefined

const queuedSessions = async ($: EngineInterface) => {
  if (queuedDir === undefined) {
    const dir = await configDir($)
    queuedDir = dir === undefined ? '' : `${dir}/usage-queued`
  }
  const queued = new Set<string>()
  if (!queuedDir || (titled.size === 0 && !(await startedRemotely($)))) return queued

  for (const e of await $.fs.list(queuedDir).catch(() => [])) {
    if (e.kind !== 'file') continue
    const marker = `${queuedDir}/${e.name}`
    const job = (await $.fs.read(marker).catch(() => '')).trim()
    const isThere = job ? await $.fs.exists(job).catch(() => undefined) : undefined
    if (isThere) queued.add(e.name.split('.')[0] ?? '')
    else if (isThere === false) await $.fs.write(marker, '').catch(() => undefined)
  }

  return queued
}

// The desktop app rewrites its index of archived sessions on each archive, just
// after the session's own record, so one archived drops out as fast.
const archivePaths = async ($: EngineInterface) => {
  if (archives !== undefined) return archives

  const dirs = async (path: string) =>
    (await $.fs.list(path).catch(() => [])).filter(e => e.kind === 'dir').map(e => `${path}/${e.name}`)
  try {
    const home = await $.env.get('HOME')
    const config = (await $.env.get('XDG_CONFIG_HOME')) ?? `${home}/.config`
    const roots = [`${home}/Library/Application Support`, config].map(dir => `${dir}/Claude/claude-code-sessions`)
    const orgs = home === undefined ? [] : (await Promise.all(roots.map(dirs))).flat()
    const accounts = (await Promise.all(orgs.map(dirs))).flat()
    archives = accounts.map(dir => `${dir}/archived-sessions.idx`)
  } catch {
    archives = []
  }

  return archives
}

// The app keeps the sidebar's width, which the user drags per machine, in its
// config.json.
const mostTitle = async ($: EngineInterface) => {
  try {
    const home = await $.env.get('HOME')
    const config = (await $.env.get('XDG_CONFIG_HOME')) ?? `${home}/.config`
    for (const dir of home === undefined ? [] : [`${home}/Library/Application Support`, config]) {
      const width = await $.fs
        .read(`${dir}/Claude/config.json`)
        .then(text => (JSON.parse(text) as AppConfig).bootFrameLayout?.sidebarWidth)
        .catch(() => undefined)
      if (typeof width === 'number') {
        const shown = Math.floor((width - ROW_RESERVE) / CHARACTER) - MINUTES - ((await iconOf($)) ? ICON : 0)
        return Math.min(MOST_TITLE, Math.max(FEWEST_TITLE, shown))
      }
    }
  } catch {}

  return FEWEST_TITLE
}

const tooLong = async ($: EngineInterface, title: string) => {
  const length = [...bare(title)].length
  const most = await mostTitle($)
  return length > most ? `The title is ${length} characters. Keep it within ${most}, the emoji, minutes and hours not counted.` : undefined
}

const watched = async ($: EngineInterface) => [await beaconPath($), ...(await archivePaths($))].filter(Boolean)

const writtenAt = async ($: EngineInterface, path: string) =>
  $.fs.stat(path).then(
    s => s.mtimeMs,
    () => 0,
  )

const hear = async ($: EngineInterface) => {
  const now = await $.clock.now()
  for (const path of await watched($)) {
    const at = await writtenAt($, path)
    if (at <= (heardAt.get(path) ?? 0) || now - at < SETTLE + 1_000) continue
    heardAt.set(path, at)
    newsAt = Math.max(newsAt, at + SETTLE)
  }
}

const signal = async ($: EngineInterface) => {
  const path = await beaconPath($)
  if (!path) return

  await $.fs.write(path, `${await $.session.id()}\n`).catch(() => undefined)
  heardAt.set(path, await writtenAt($, path))
}

const listen = async ($: EngineInterface) => {
  void closeLeftTasks($).catch(() => undefined)
  await hear($)
  const wasDue = isUsageDue
  if (wasDue) await show($)
  if (othersReadAt < newsAt) {
    await readOthers($)
    await redraw($)
  } else if (!wasDue) return
  await retitle($)
}

const redraw = async ($: EngineInterface) => {
  const text = await line($)
  if (text === shown) return

  shown = text
  $.ui.status(text)
}

// The title's alarm clock and ice and the line's end of a sign-in show the
// moment they apply, not at the next tick, so neither says a prompt still makes
// it when it would not.
const schedule = async ($: EngineInterface) => {
  flip?.cancel()
  flip = undefined
  if (!usage) return
  const now = await $.clock.now()
  const { coldAt, signedInUntil } = usage
  const at = Math.min(...[coldAt - 60_000 + 1, coldAt, signedInUntil - 60_000 + 1, signedInUntil].filter(t => t > now))
  if (at === Infinity) return

  flip = $.clock.after(
    at - now,
    () =>
      void redraw($)
        .then(() => retitle($))
        .then(() => schedule($)),
  )
}

const show = async ($: EngineInterface) => {
  const id = await $.session.id()
  // A turn that ends during the run asks again, which must outlast it.
  isUsageDue = false
  isUsageRead = true
  const stdout = await run($, ['--status', id])
  isUsageRead = false
  if (stdout === undefined) isUsageDue = true
  else {
    isUsageKnown = true
    const [coldAt, signedInUntil = '0'] = stdout.trim().split('\n')
    usage = coldAt ? { coldAt: Number(coldAt) * 1000, signedInUntil: Number(signedInUntil) * 1000 } : undefined
  }

  shown = await line($)
  $.ui.status(shown)
  await schedule($)
}

const readFirst = async ($: EngineInterface) => {
  await readOthers($)
  await keepLive($)
  await readLimits($)
  await show($)
  await sweep($)
  void retitle($)
}

// A running turn keeps refreshing the cache, so the transcript is read again.
// The other sessions are read once a minute too, for what neither file shows.
const tick = async ($: EngineInterface) => {
  await keepLive($)
  if ((await $.clock.now()) - othersReadAt >= 60_000) await readOthers($)
  if (!isSwept) await sweep($)
  await readLimits($)
  await (isBusy || isUsageDue ? show($) : redraw($))
  if (isWaiting) await keepWaiting($)
  await retitle($)
}

// The app opens a pane only while a window shows the session, and nothing opens
// it when one does later. So from Claude's showing the tasks pane until Claude
// closes it, the pane is shown each time a window starts to show the session.
const VIEW = 'ccd_view'
let tasksWatch: Timer | undefined
let wasOnScreen = false

type Layout = {
  views: unknown[]
  open_panes: string[]
  side_chat_of?: string
  panes_hidden?: boolean
  tabs?: { pane: string; place?: string }[]
}

const layout = async ($: EngineInterface) => {
  try {
    const { content, isError } = await $.mcp.call(VIEW, 'get_layout')
    const text = content.find(block => block.type === 'text')?.text
    if (isError || !text) return undefined
    return JSON.parse(text.slice(text.indexOf('{'))) as Layout
  } catch {
    return undefined
  }
}

const keepTasksShown = async ($: EngineInterface) => {
  const seen = await layout($)
  if (!seen) return
  const isOnScreen = seen.views.length > 0
  if (isOnScreen && !wasOnScreen && !seen.open_panes.includes('tasks'))
    await $.mcp.call(VIEW, 'show_pane', { pane: 'tasks' }).catch(() => undefined)
  wasOnScreen = isOnScreen
}

// A close is left undone in the same way, and the app shows the pane again
// when a window shows the session, so it waits for that window.
let closeWatch: Timer | undefined

const dropClose = () => {
  closeWatch?.cancel()
  closeWatch = undefined
}

const closeWhenOnScreen = async ($: EngineInterface) => {
  const seen = await layout($)
  if (!seen || seen.views.length === 0) return
  dropClose()
  if (seen.open_panes.includes('tasks')) await $.mcp.call(VIEW, 'close_pane', { pane: 'tasks' }).catch(() => undefined)
}

// The Stop hook usage-waiting.sh writes close into this file when a turn ends
// with no background work in flight while it says Claude left the pane shown.
const tasksPath = async ($: EngineInterface) => {
  const dir = await configDir($)
  return dir && `${dir}/usage-tasks/${await $.session.id()}`
}

const markTasks = async ($: EngineInterface, isShown: boolean) => {
  try {
    const path = await tasksPath($)
    if (path) await $.fs.write(path, isShown ? `${await $.clock.now()}\n` : '')
  } catch {
    // A session that cannot write the file only leaves the pane open.
  }
}

const closeLeftTasks = async ($: EngineInterface) => {
  const path = await tasksPath($)
  const text = path && (await $.fs.read(path).catch(() => ''))
  if (text !== 'close\n') return

  await markTasks($, false)
  tasksWatch?.cancel()
  tasksWatch = undefined
  closeWatch ??= $.clock.every(5_000, () => void closeWhenOnScreen($))
  await closeWhenOnScreen($)
}

// Each session of the app gets the Terminal pane once, the first time a window
// shows it. One the user closes stays closed, after a restart too.
let terminalWatch: Timer | undefined

const openTerminalOnce = async ($: EngineInterface, key: string) => {
  const seen = await layout($)
  // The tasks pane goes first while Claude shows it.
  if (!seen || seen.views.length === 0 || tasksWatch || !terminalWatch) return
  if (!seen.open_panes.includes('terminal') && !seen.side_chat_of) {
    const shown = await $.mcp.call(VIEW, 'show_pane', { pane: 'terminal' }).catch(() => undefined)
    if (!shown || shown.isError) return
  }
  terminalWatch.cancel()
  terminalWatch = undefined
  await $.store.set(key, true).catch(() => undefined)
}

const watchTerminal = async ($: EngineInterface) => {
  if ((await $.env.get('CLAUDE_CODE_ENTRYPOINT').catch(() => undefined)) !== 'claude-desktop') return
  const key = `terminal:${await $.session.id()}`
  if (await $.store.get(key).catch(() => undefined)) return
  terminalWatch = $.clock.every(5_000, () => void openTerminalOnce($, key))
  await openTerminalOnce($, key)
}

// The Terminal pane stands under the other side panes, as in VS Code. No tool of
// the app places a pane, so a program drags its tab there once the Terminal and
// another pane are both open. The app opens later panes above it and forgets the
// place once the Terminal or the last pane above it closes, so the next pair is
// due again. A mark in the store leaves a place the user picked by hand alone.
// A drag takes the mouse pointer for about a second, so one that moved nothing
// or landed elsewhere is the last until the mod loads again.
const NOT_NOW = 4
const INTERRUPTED = 9
const PLACE_BEAT = 5_000
const OFF_SCREEN_BEAT = 15_000
let canPlace = true
let isPlacing = false
let nextPlaceAt = 0
let place: (() => Promise<void>) | undefined

const placeTerminal = async ($: EngineInterface, key: string) => {
  const now = await $.clock.now()
  if (isPlacing || !canPlace || now < nextPlaceAt) return

  isPlacing = true
  try {
    const seen = await layout($)
    if (!seen || seen.views.length === 0) nextPlaceAt = now + OFF_SCREEN_BEAT
    if (!seen?.tabs || seen.views.length === 0 || seen.side_chat_of || seen.panes_hidden) return

    const beside = seen.tabs.filter(tab => tab.place === undefined)
    const isPair = beside.some(tab => tab.pane === 'terminal') && beside.some(tab => tab.pane !== 'terminal')
    const isPlaced = (await $.store.get(key)) === true
    if (!isPair && isPlaced) await $.store.delete(key)
    const title = bare(titled.get(ownRecord)?.title ?? '')
    if (!isPair || isPlaced || !title) return

    const { exitCode } = await $.process
      .run([`${$.plugin.root}/split-terminal.sh`, title], { timeoutMs: 60_000 })
      .catch(() => ({ exitCode: -1 }))
    if (exitCode !== NOT_NOW) await $.store.set(key, true)
    canPlace = [0, NOT_NOW, INTERRUPTED].includes(exitCode)
  } catch {
    // A store that cannot be read or written only leaves the pane where it is.
  } finally {
    isPlacing = false
  }
}

const watchPlace = async ($: EngineInterface) => {
  if ((await $.env.get('CLAUDE_CODE_ENTRYPOINT').catch(() => undefined)) !== 'claude-desktop') return
  if ((await iconOf($)) !== APPLE) return
  const key = `terminal-placed:${await $.session.id()}`
  place = () => placeTerminal($, key)
  $.clock.every(PLACE_BEAT, () => void place?.())
}

// The model switch: /switch, and Claude's switch_model, change a session's model
// and effort once the turn it is in ends. The request waits in
// model-switch/<transcript id>.json, which the sync carries to the other
// machine, until that session's mod finds it idle or at a turn's start or end.
// In the desktop app the switch goes through the app's own session tools,
// which keep its model menu right; elsewhere through /model and /effort.
type Switch = { model?: string; effort?: string; by?: string; writtenAt?: number }
type Parsed =
  | { kind: 'show' }
  | { kind: 'cancel' }
  | { kind: 'error'; text: string }
  | { kind: 'switch'; wanted: Switch }

const EFFORTS = ['low', 'medium', 'high', 'xhigh', 'max']
const EFFORT_WORDS: Record<string, string> = { med: 'medium', extra: 'xhigh', 'extra-high': 'xhigh', extrahigh: 'xhigh' }
const APP_SESSIONS = 'ccd_session_mgmt'
const SWITCH_TOOL = 'mcp__usage__switch_model'
const SWITCH_TICK = 10_000
const SWITCH_USAGE = '/switch opus xhigh, /switch sonnet, /switch high, or /switch cancel. Bare, it shows what waits.'
let switching = Promise.resolve()

const switchPath = async ($: EngineInterface, id?: string) => {
  const dir = await configDir($)
  return dir === undefined ? undefined : `${dir}/model-switch/${id ?? (await $.session.id())}.json`
}

const readSwitch = async ($: EngineInterface, path: string): Promise<Switch | undefined> => {
  try {
    const wanted = JSON.parse(await $.fs.read(path)) as Switch
    return wanted.model || wanted.effort ? wanted : undefined
  } catch {
    return undefined
  }
}

const parseSwitch = (args: string): Parsed => {
  const tokens = args.toLowerCase().split(/[\s,]+/).filter(Boolean)
  if (tokens.length === 0) return { kind: 'show' }
  if (tokens.some(t => ['cancel', 'off', 'none', 'clear'].includes(t))) return { kind: 'cancel' }
  const wanted: Switch = {}
  for (const t of tokens) {
    const effort = EFFORTS.includes(t) ? t : EFFORT_WORDS[t]
    if (effort) {
      if (wanted.effort) return { kind: 'error', text: `Two efforts: ${wanted.effort} and ${effort}. ${SWITCH_USAGE}` }
      wanted.effort = effort
    } else if (/^[a-z][a-z0-9.\-[\]]*$/.test(t)) {
      if (wanted.model) return { kind: 'error', text: `Two models: ${wanted.model} and ${t}. ${SWITCH_USAGE}` }
      wanted.model = t
    } else return { kind: 'error', text: `${t} is no model or effort. ${SWITCH_USAGE}` }
  }

  return { kind: 'switch', wanted }
}

const modelName = (model: string) => {
  const [family = model, ...version] = model.replace(/^claude-/, '').split('-')
  return `${family.charAt(0).toUpperCase()}${family.slice(1)}${version.length > 0 ? ` ${version.join('.')}` : ''}`
}

const describeSwitch = ({ model, effort }: Switch) =>
  [model && modelName(model), effort && `${effort} effort`].filter(Boolean).join(' at ')

const said = (result: { content: readonly { type: string; text?: string }[]; isError?: boolean }) =>
  result.content.map(block => (block.type === 'text' ? (block.text ?? '') : '')).join(' ').trim()

const failed = (error: unknown) => ({ content: [{ type: 'text', text: String(error) }], isError: true })

// The app takes only the ids its model menu lists, and names them when it
// refuses one, so an alias such as opus goes to the newest id that holds it.
const newest = (ids: string[]) =>
  [...ids].sort((a, b) => b.localeCompare(a, undefined, { numeric: true })).find(id => !id.includes('[')) ?? ids[0]

const appModel = async ($: EngineInterface, model: string) => {
  const first = await $.mcp.call(APP_SESSIONS, 'set_session_model', { session_id: 'self', model }).catch(failed)
  if (first.isError !== true || model.startsWith('claude-')) return first
  const ids = [...new Set(said(first).match(/claude-[a-z0-9-]+(\[[a-z0-9]+\])?/g) ?? [])].filter(id => id.includes(model))
  const id = newest(ids)

  return id ? $.mcp.call(APP_SESSIONS, 'set_session_model', { session_id: 'self', model: id }).catch(failed) : first
}

const runCommand = async ($: EngineInterface, command: string, args: string) => {
  try {
    return (await $.command.run({ command, args })).text?.trim() || `/${command} ${args} ran.`
  } catch (error) {
    return `/${command} ${args} failed: ${String(error)}`
  }
}

const applySwitch = async ($: EngineInterface, path: string, wanted: Switch) => {
  await $.fs.remove(path).catch(() => undefined)
  const isApp = await $.mcp.call(APP_SESSIONS, 'get_session', { session_id: 'self' }).then(
    r => r.isError !== true,
    () => false,
  )
  const answers: string[] = []
  if (wanted.model) answers.push(isApp ? said(await appModel($, wanted.model)) : await runCommand($, 'model', wanted.model))
  if (wanted.effort)
    answers.push(
      isApp
        ? said(await $.mcp.call(APP_SESSIONS, 'set_session_effort', { session_id: 'self', effort: wanted.effort }).catch(failed))
        : await runCommand($, 'effort', wanted.effort),
    )
  const answer = answers.filter(Boolean).join(' ') || `Switched to ${describeSwitch(wanted)}.`
  await $.fs
    .write(path.replace(/\/([^/]+)$/, '/done/$1'), `${JSON.stringify({ ...wanted, appliedAt: await $.clock.now(), answer })}\n`)
    .catch(() => undefined)
  $.ui.toast(answer)

  return answer
}

const checkSwitch = ($: EngineInterface) => {
  const checked = switching.then(async () => {
    const path = await switchPath($)
    const wanted = path === undefined ? undefined : await readSwitch($, path)
    return path && wanted ? applySwitch($, path, wanted) : undefined
  })
  switching = checked.then(
    () => undefined,
    () => undefined,
  )

  return checked.catch(() => undefined)
}

const queueSwitch = async ($: EngineInterface, wanted: Switch, by: string, id?: string) => {
  const path = await switchPath($, id)
  if (path === undefined) return 'No config folder to keep the switch in.'
  const waiting = await readSwitch($, path)
  const merged = { ...waiting, ...wanted, by, writtenAt: await $.clock.now() }
  await $.fs.write(path, `${JSON.stringify(merged)}\n`)
  if (id !== undefined && id !== (await $.session.id()))
    return `${describeSwitch(merged)} waits for session ${id}: it switches once its turn in flight ends, or within ${SWITCH_TICK / 1000} seconds while idle.`
  if (isBusy) return `${describeSwitch(merged)} from the next prompt on, once this turn ends. /switch cancel takes it back.`

  return (await checkSwitch($)) ?? `${describeSwitch(merged)} waits.`
}

// Claude Code reads ultracode from settings.json only as a session starts, so an
// open session follows a change to it through /effort. The last value followed
// stays in a file, so a reload does not turn back on what the user turned off
// in one session, and a session that never followed an on is left as it is.
// As its process starts, Claude Code has just read the key, so the value is only
// noted: the desktop app takes a mod's command for a prompt from another device,
// and over Remote Control draws no next-step box until the user types again.
const followUltracode = async ($: EngineInterface, isProcessStart: boolean) => {
  const dir = await configDir($)
  if (dir === undefined) return
  const settings = JSON.parse(await $.fs.read(`${dir}/settings.json`)) as { ultracode?: unknown }
  const path = `${dir}/model-switch/ultracode/${await $.session.id()}`
  const followed = await $.fs.read(path).then(text => text.split('\n')[0], () => 'off')
  const wanted = settings.ultracode === true ? 'on' : 'off'
  if (followed === wanted) return
  const answer = isProcessStart
    ? 'Read from settings.json as the process started.'
    : await runCommand($, 'effort', wanted === 'on' ? 'ultracode' : 'ultracode off')
  await $.fs.write(path, `${wanted}\n${answer}\n`)
}

const checkUltracode = ($: EngineInterface, isProcessStart = false) => {
  switching = switching.then(() => followUltracode($, isProcessStart)).catch(() => undefined)
}

const startSwitch = async ($: EngineInterface) => {
  await $.command
    .register({
      name: 'switch',
      description: 'Switch model and effort once this turn ends',
      argumentHint: '[model] [effort] | cancel',
      immediate: true,
    })
    .catch(() => undefined)
  await $.tool
    .register({
      name: 'switch_model',
      description:
        "Switches a Claude Code session's model, effort or both once the turn it is in ends, so that turn finishes on the model it started on and the next prompt runs on the new one. An idle session switches within 10 seconds. Leave session out for this session. For another session, on this machine or the user's other one, give its transcript id: the name of its .jsonl file under ~/.claude/projects, which the sync carries between the machines. Call it only when the user asked for the switch.",
      inputSchema: {
        type: 'object',
        properties: {
          model: {
            type: 'string',
            description: 'An alias the model menu takes, such as fable, opus, sonnet or haiku, or a full id such as claude-opus-5-5',
          },
          effort: { type: 'string', enum: EFFORTS },
          session: { type: 'string', description: "Another session's transcript id; left out, this session" },
        },
      },
      isDeferred: true,
      searchHint: 'switch model effort after turn end session',
    })
    .catch(() => undefined)
  const check = () => {
    if (isBusy) return
    void checkSwitch($)
    checkUltracode($)
  }
  check()
  $.clock.every(SWITCH_TICK, check)
}

export const register: Register = on => {
  on('command.run', { command: 'switch' }, async ($, e) => {
    const parsed = parseSwitch(e.args)
    const path = await switchPath($)
    if (parsed.kind === 'error') return { text: parsed.text }
    if (parsed.kind === 'show') {
      const waiting = path === undefined ? undefined : await readSwitch($, path)
      return { text: waiting ? `${describeSwitch(waiting)} waits for this turn to end. ${SWITCH_USAGE}` : SWITCH_USAGE }
    }
    if (parsed.kind === 'cancel') {
      if (path !== undefined) await $.fs.remove(path).catch(() => undefined)
      return { text: 'No switch waits now.' }
    }

    return { text: await queueSwitch($, parsed.wanted, 'command') }
  })

  on('tool.run', { tool: SWITCH_TOOL }, async ($, e) => {
    const input = e as unknown as { model?: unknown; effort?: unknown; session?: unknown }
    const model = typeof input.model === 'string' && input.model.trim() ? input.model.trim().toLowerCase() : undefined
    const effort = typeof input.effort === 'string' && EFFORTS.includes(input.effort) ? input.effort : undefined
    const session = typeof input.session === 'string' && input.session.trim() ? input.session.trim() : undefined
    if (!model && !effort) return { result: `Give a model, an effort or both. Efforts: ${EFFORTS.join(', ')}.` }
    if (session !== undefined && !/^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/.test(session))
      return { result: `${session} is no transcript id: give the name of its .jsonl file under ~/.claude/projects.` }

    return { result: await queueSwitch($, { model, effort }, 'tool', session).catch(error => `No switch: ${String(error)}`) }
  })

  on('tool.call', { tool: 'mcp__ccd_view__show_pane' }, async ($, e, next) => {
    const shown = await next(e)
    if (e.pane === 'tasks') {
      dropClose()
      await markTasks($, true)
    }
    if (e.pane === 'tasks' && !tasksWatch) {
      wasOnScreen = ((await layout($))?.views.length ?? 0) > 0
      tasksWatch = $.clock.every(5_000, () => void keepTasksShown($))
    }

    return shown
  })

  on('tool.call', { tool: 'mcp__ccd_view__close_pane' }, async ($, e, next) => {
    if (e.pane !== 'tasks') return next(e)
    tasksWatch?.cancel()
    tasksWatch = undefined
    const closed = await next(e)
    // The next pane may open within one beat, too soon to see that none was left.
    void place?.()
    await markTasks($, false)
    if (!closeWatch && ((await layout($))?.views.length ?? 0) === 0)
      closeWatch = $.clock.every(5_000, () => void closeWhenOnScreen($))

    return closed
  })

  on('session.start', async ($, e, next) => {
    const started = await next(e)
    // A reload in the middle of a turn starts the module's variables over. A
    // session whose turn ended on a question for the user waits too.
    const { state } = await $.session.info().catch(() => ({ state: undefined }))
    isBusy = state?.status === 'busy' || ['permission prompt', 'sandbox request', 'worker request'].includes(state?.waitingFor ?? '')
    if (!(await hasStarted($))) checkUltracode($, true)
    await startSwitch($)
    void watchTerminal($).catch(() => undefined)
    void watchPlace($).catch(() => undefined)
    void watchFiling($).catch(() => undefined)
    startedAt = await processStart($)
    await hear($)
    $.clock.every(15_000, () => void tick($))
    if ((await watched($)).length > 0) $.clock.every(5_000, () => void listen($))
    const reading = readFirst($).catch(() => undefined)
    await Promise.race([reading, $.clock.sleep(START_LIMIT)])

    return started
  })

  // A switch that waited while the session was idle applies before the turn's
  // first request, which the turn start holds for a few seconds.
  on('turn.start', async ($, e, next) => {
    if (e.agentId === undefined) {
      await Promise.race([checkSwitch($), $.clock.sleep(2_500)]).catch(() => undefined)
      isBusy = true
      turnAt = await $.clock.now()
      resetRetry()
      const own = titled.get(ownRecord)
      if (own) endWait(own)
      await clearWaiting($)
      await signal($)
      void retitle($)
    }

    return next(e)
  })

  on('turn.complete', async ($, e, next) => {
    const completed = await next(e)
    if (e.agentId === undefined) {
      isBusy = false
      void checkSwitch($)
      checkUltracode($)
      const reading = show($).then(() => void retitle($)).catch(() => undefined)
      await Promise.race([reading, $.clock.sleep(TURN_LIMIT)])
    }

    return completed
  })

  // A response reports the limits, and the engine passes them on each time a
  // window moves a whole point.
  on('session.measure', async ($, e, next) => {
    const measured = await next(e)
    if (e.changed.includes('rateLimits')) {
      await store($, reported(e.rateLimits))
      await redraw($)
    }

    return measured
  })

  // A rename Claude makes goes through as Claude wrote it, and the mod's own
  // rename adds the mark after it: once a hook changes one call's input, auto
  // mode drops its review of every other call in that response.
  on('tool.call', { tool: 'mcp__ccd_session_mgmt__set_session_title' }, async ($, e, next) => {
    const long = await tooLong($, e.title)
    if (long) return { deny: long }

    const isSelf = e.session_id === 'self'
    if (known.size === 0 || (isSelf && !ownRecord)) await Promise.race([readTitles($), $.clock.sleep(TITLES_LIMIT)])
    const record = isSelf ? ownRecord : ([...known.keys()].find(r => r.endsWith(`/${e.session_id}.json`)) ?? '')
    const clashes = isSelf && !ownRecord ? undefined : clash(bare(e.title), record)
    if (clashes) return { deny: clashes }

    const t = [...titled.values()].find(t => (isSelf ? t.isOwn : t.record.endsWith(`/${e.session_id}.json`)))
    if (!isSelf && !t) return next(e)

    const was = t && (await $.fs.read(t.record).then(text => bare((JSON.parse(text) as SessionRecord).title ?? ''), () => bare(t.title)))
    const renamed = await next(e)
    if (renamed.deny !== undefined || renamed.isError === true) return renamed

    if (t) {
      t.title = e.title
      endWait(t)
      if (was && was !== bare(e.title)) claimed.set(t.record, { base: withoutPhone(e.title), was })
    }
    if (!t) newsAt = await $.clock.now()
    void (t ? retitle($) : readOthers($).then(() => retitle($)).catch(() => undefined))

    return renamed
  })

  // In a session that Remote Control started, a rename Claude makes waits for the
  // pass in flight, and the passes after it wait for the rename, so none writes
  // the title it read before over it. `tool.run` comes after the permission
  // prompt, so an unanswered one holds no pass up.
  on('tool.run', { tool: /^mcp__claude-code-remote__set_session_title$/ }, async ($, e, next) => {
    await Promise.race([titling, $.clock.sleep(TITLES_LIMIT)])
    remoteRenames++
    const renaming = next(e)
    titling = renaming.then(
      () => undefined,
      () => undefined,
    )
    const renamed = await renaming
    remoteMark = ''
    resetRetry()
    void retitle($)

    return renamed
  })

  // A session started from another keeps the title its start names, which no
  // rename checks.
  for (const tool of ['mcp__ccd_session__start_session', 'mcp__ccd_session__hand_off_to_session'])
    on('tool.call', { tool }, async ($, e, next) => {
      const long = typeof e.title === 'string' ? await tooLong($, e.title) : undefined
      return long ? { deny: long } : next(e)
    })

  // Each tool that takes a title names the most characters one may have here,
  // so no session learns it from a refusal. The engine asks again after each
  // compaction, which reads the width anew.
  for (const tool of ['mcp__ccd_session_mgmt__set_session_title', 'mcp__ccd_session__start_session', 'mcp__ccd_session__hand_off_to_session'])
    on('tool.describe', { tool }, async ($, e, next) => {
      const described = await next(e)
      const limit = `A session title on this machine holds at most ${await mostTitle($)} characters, the emoji, minutes and hours not counted.`
      return { ...described, description: `${described.description}\n\n${limit}` }
    })
}
