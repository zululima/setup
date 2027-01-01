import type { EngineInterface, Register, Timer } from 'claude-code'

const WRAP_UP = 'mcp__ccd_turn__wrap_up'
// One push names every question that waits, once the user has typed to no
// session and been at no machine for this long.
const QUIET = 5 * 60_000
// Syncthing takes 10 to 25 seconds to carry a file to the other machine, and the
// sessions with a question try one after the other, this far apart.
const STEP = 60_000
// In work mode another push follows for the questions that came after the last one,
// this long after it, so questions asked close together share one.
const GAP = 10 * 60_000
// The Mac counts as left only after 20 minutes without a touch, and the phone as
// gone from the home Wi-Fi after ten, so a question asked just before the user
// left waits this long for them to be away.
const WAIT_LIMIT = 25 * 60_000
const POLL = 20_000
// A prompt queued during the turn, such as an answer from the phone, starts within this.
const SETTLE = 2_000
// The hook away-push-wake.sh starts the turn of a request within this.
const WAKE = 15_000
const HOUR = 60 * 60_000
// Phones cut a longer message.
const LONGEST = 200
const LONGEST_TITLE = 60
// Claude Code marks a push from $.tool.call as sent, yet none reaches the phone,
// and it gives subagents no PushNotification, so the session's own Claude sends
// it (anthropics/claude-code#87003).
const HOW = 'call PushNotification, which ToolSearch loads when it is deferred, with status "proactive"'
const WAITS = 'The user has left every machine, and this session waits for their answer.'
// The hooks that log and read typed prompts leave a reminder out.
const request = (message: string, isBox: boolean) =>
  `<system-reminder>
${WAITS} First ${HOW} and exactly this message:

${message}

Then ${isBox ? `call ${WRAP_UP} again as you did, and ` : ''}end this turn with two short lines: one that says the question went to their phone, and your last closing message's question, word for word, alone on the last line. That message still stands right above this turn, so write none of it again. Only what the question needs goes between the two: the sentence that says the app has no button for it, when one stood above it, and the link of each pull request or issue it names.
</system-reminder>`
// Each request and push, with what the tool answered, gone with the next boot.
const LOG = '/tmp/claude-away-push.log'
const APPEND = 'printf "%s %s\\n" "$(date "+%F %T")" "$2" >>"$1"'
// The marks the usage mod puts before a title.
const MARKS = /^[^\p{L}\p{N}]*(\d+[mh]\s+)?/u

// Two folders that Syncthing carries between the machines. presence/ writes a
// file per machine to the first as the user comes and goes. This mod keeps in the
// second waiting-<session> with its question, and typed-<machine> and
// sent-<machine>, whose times say when the user last typed and the last push went.
// work-mode there holds "on" while the user is out and wants every question.
const PRESENCE = 'Misc/.claude-presence'
const PUSHES = 'Misc/.claude-away-push'
const WORK_MODE = 'work-mode'
const TYPED = ['composer', 'bridge', 'sdk', 'auto-continuation']
// The app sends these as if the user had typed them.
const APP_EVENT = /^\s*<(side-sessions|ci-monitor)-event\b/

type Waiting = { title: string; question: string }

let asked: string | undefined
let hasPushed = false
// The turn request() starts never asks for another, or a push that fails would
// start turns without end.
let isRequest = false
// The questions the push of that turn names.
let named: string[] = []
let lastTold: string | undefined
let waiting: Timer | undefined
// A turn can start while a look still reads the files.
let round = 0
let machine: string | undefined

const stopWaiting = () => {
  round++
  asked = undefined
  waiting?.cancel()
  waiting = undefined
}

const cut = (text: string, limit: number) =>
  text.length <= limit ? text : `${text.slice(0, limit - 3).trimEnd()}...`

const lastQuestion = (answer: string) => {
  const line = answer.trimEnd().split('\n').at(-1)?.replace(/[*_`]/g, '').trim() ?? ''
  if (!/\?["')\]]*$/.test(line)) return undefined
  if (line.length <= LONGEST) return line

  return line.split(/(?<=[.!?])\s+/).at(-1)
}

// Whether to archive a finished session can wait until the user is back.
const isArchive = (question: string) => /\b(archive this session|arkistoi\w*)\b/i.test(question)

const isAway = async ($: EngineInterface) => {
  const marker = await $.env.get('CLAUDE_CLIENT_PRESENCE_FILE')

  return marker !== undefined && marker !== '' && !(await $.fs.exists(marker))
}

const titleOf = async ($: EngineInterface) => {
  const { transcriptPath } = await $.session.info()
  if (transcriptPath === '') return ''
  const { stdout } = await $.process.run(['grep', '-a', '^{"type":"custom-title"', transcriptPath], {
    timeoutMs: 2_000,
  })
  const last = stdout.trimEnd().split('\n').at(-1) ?? ''
  if (last === '') return ''
  const { customTitle } = JSON.parse(last) as { customTitle?: string }

  return cut((customTitle ?? '').replace(MARKS, ''), LONGEST_TITLE)
}

const log = async ($: EngineInterface, entry: Record<string, unknown>) => {
  await $.process.run(['sh', '-c', APPEND, 'sh', LOG, JSON.stringify(entry)])
}

const pathOf = async ($: EngineInterface, folder: string, name = '') =>
  `${await $.env.get('HOME')}/${folder}${name === '' ? '' : `/${name}`}`

// The files of a folder, newest first, without the copies Syncthing makes of a conflict.
const filesOf = async ($: EngineInterface, folder: string) =>
  (await $.fs.list(await pathOf($, folder)).catch(() => []))
    .filter(file => file.kind === 'file' && !file.name.includes('.'))
    .sort((a, b) => b.mtimeMs - a.mtimeMs || (a.name < b.name ? -1 : 1))

const remove = async ($: EngineInterface, name: string) =>
  $.fs.remove(await pathOf($, PUSHES, name)).catch(() => undefined)

const ownName = async ($: EngineInterface) => `waiting-${await $.session.id()}`

const stamp = async ($: EngineInterface, kind: 'typed' | 'sent') => {
  machine ??= (await $.process.run(['uname', '-n'])).stdout.trim().split('.')[0] ?? ''
  const name = `${kind}-${machine}`
  await $.fs.write(await pathOf($, PUSHES, name), `${await $.clock.now()}\n`)

  return name
}

const readWaiting = async ($: EngineInterface, name: string) => {
  try {
    return JSON.parse(await $.fs.read(await pathOf($, PUSHES, name))) as Waiting
  } catch {
    return undefined
  }
}

const messageOf = async ($: EngineInterface, names: string[]) => {
  const found: Waiting[] = []
  for (const name of names) {
    const one = await readWaiting($, name)
    if (one !== undefined) found.push(one)
  }
  const [first] = found
  if (first === undefined) return undefined
  if (found.length === 1) return cut(first.title === '' ? first.question : `${first.title}: ${first.question}`, LONGEST)

  return cut(`${found.length} questions wait: ${found.map(w => w.title || cut(w.question, LONGEST_TITLE)).join('; ')}`, LONGEST)
}

const isWorkMode = async ($: EngineInterface) => {
  const text = await $.fs.read(await pathOf($, PUSHES, WORK_MODE)).catch(() => '')

  return text.trim() === 'on'
}

// Whether it is this session's turn to send the push, and for which questions.
const due = async ($: EngineInterface, own: string) => {
  const files = await filesOf($, PUSHES)
  const names = files.filter(file => file.name.startsWith('waiting-'))
  const place = names.findIndex(file => file.name === own)
  if (place < 0) return 'told'
  const lastOf = (kind: string) => files.find(file => file.name.startsWith(kind))?.mtimeMs ?? 0
  const lastSeen = Math.max(lastOf('typed-'), (await filesOf($, PRESENCE))[0]?.mtimeMs ?? 0)
  const lastSent = lastOf('sent-')
  const isFollowUp = lastSent > lastSeen
  if (isFollowUp && !(await isWorkMode($))) return undefined
  const quietUntil = isFollowUp ? lastSent + GAP : lastSeen + QUIET
  const from = Math.max(quietUntil, (names[0]?.mtimeMs ?? 0) + STEP) + place * STEP

  return (await $.clock.now()) < from ? undefined : names.map(file => file.name)
}

// The desktop app takes a prompt a mod submits for one from another device, and
// then draws no button under a reply until the user types there again
// (anthropics/claude-code#119702). So a Notification hook wakes the session with
// the request, and the notification itself is taken back before anyone sees it.
const wake = async ($: EngineInterface, text: string) => {
  const own = round
  const isHooked = await $.ui
    .notify(text, { title: 'away-push', key: 'request', delayMs: HOUR })
    .then(() => $.ui.cancelNotify('request'))
    .then(() => true, () => false)
  if (isHooked) await $.clock.sleep(WAKE)
  if (own === round) await $.prompt.submit({ text })
}

const push = async ($: EngineInterface, names: string[], isBox: boolean) => {
  const own = round
  const message = await messageOf($, names)
  if (message === undefined || own !== round) return
  await stamp($, 'sent')
  await log($, { requested: message }).catch(() => undefined)
  if (own !== round) return
  named = names
  await wake($, request(message, isBox))
}

const wait = async ($: EngineInterface, question: string, isBox: boolean) => {
  const own = round
  await $.clock.sleep(SETTLE)
  const title = await titleOf($).catch(() => '')
  const name = await ownName($)
  if (own !== round) return
  await $.fs.write(await pathOf($, PUSHES, name), JSON.stringify({ title, question } satisfies Waiting))
  if (own !== round) return remove($, name)
  let lastAway = await $.clock.now()
  waiting = $.clock.every(POLL, async () => {
    const now = await $.clock.now()
    if (!(await isAway($))) {
      if (now - lastAway <= WAIT_LIMIT || own !== round) return
      stopWaiting()

      return remove($, name)
    }
    lastAway = now
    const names = await due($, name)
    if (names === undefined || own !== round) return
    stopWaiting()
    if (names === 'told') lastTold = question
    else await push($, names, isBox).catch(() => undefined)
  })
}

export const register: Register = on => {
  on('prompt.submit', async ($, e, next) => {
    // Work that wakes the session again and again may end on one question each time.
    if (TYPED.includes(e.origin.kind) && !APP_EVENT.test(e.text)) {
      lastTold = undefined
      void stamp($, 'typed').catch(() => undefined)
    }

    return next(e)
  })

  on('turn.start', async ($, e, next) => {
    if (e.agentId === undefined) {
      stopWaiting()
      hasPushed = false
      isRequest = e.text.includes(WAITS)
      if (!isRequest) await remove($, await ownName($))
    }

    return next(e)
  })

  on('session.end', async ($, e, next) => {
    if (e.reason !== 'unload') await remove($, `waiting-${e.sessionId}`)

    return next(e)
  })

  on('tool.call', { tool: WRAP_UP }, async ($, e, next) => {
    const result = await next(e)
    const { ask } = e as { ask?: unknown }
    if (e.agentId === undefined) asked = typeof ask === 'string' ? ask : undefined

    return result
  })

  // A push Claude sent in the turn already says that the session waits.
  on('tool.call', { tool: 'PushNotification' }, async ($, e, next) => {
    const result = await next(e)
    if (e.agentId === undefined) {
      // A settings hook that refuses the call leaves an errored result, no deny.
      const refusal = result.deny ?? (result.isError ? (result.text ?? 'refused') : undefined)
      hasPushed ||= refusal === undefined
      await log($, { message: e.message, answer: refusal ?? result.result }).catch(() => undefined)
    }

    return result
  })

  on('turn.complete', async ($, e, next) => {
    const completed = await next(e)
    if (e.agentId !== undefined) return completed
    const isBox = asked !== undefined
    const question = asked ?? lastQuestion(e.answer)
    stopWaiting()
    if (isRequest) {
      // After a push that failed, the next session with a question tries.
      const done = hasPushed ? named : [await ownName($), `sent-${machine}`]
      if (hasPushed) lastTold = question
      for (const name of done) await remove($, name)

      return completed
    }
    if (e.reason !== 'answer' || question === undefined || hasPushed || question === lastTold || isArchive(question))
      return completed
    void wait($, question, isBox).catch(() => undefined)

    return completed
  })
}
