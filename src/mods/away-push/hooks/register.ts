import type { EngineInterface, Register, Timer } from 'claude-code'

const WRAP_UP = 'mcp__ccd_turn__wrap_up'
// The Mac counts as left only after 20 minutes without a touch, and the phone as
// gone from the home Wi-Fi after ten, so a question asked just after the user
// left waits this long for them to be away.
const WAIT_LIMIT = 25 * 60_000
const POLL = 30_000
// A prompt queued during the turn, such as an answer from the phone, starts within this.
const SETTLE = 2_000
// Phones cut a longer message.
const LONGEST = 200
const LONGEST_TITLE = 60
// Claude Code marks a push from $.tool.call as sent, yet none reaches the phone,
// and it gives subagents no PushNotification, so the session's own Claude sends
// it (anthropics/claude-code#87003).
const HOW = 'call PushNotification, which ToolSearch loads when it is deferred, with status "proactive"'
const note = (title: string) =>
  `The user has left every machine. When your closing message or its next-step box will ask them something, first ${HOW} and that question as the message, ${title === '' ? '' : `opened with "${title}: ", `}at most ${LONGEST} characters in all. Then write the closing message as usual, with nothing in it about the push. Send none for a question about archiving the session, nor when nothing is asked.`
const WAITS = 'The user has left every machine, and this session waits for their answer.'
// The hooks that log and read typed prompts leave a reminder out.
const request = (message: string, isBox: boolean) =>
  `<system-reminder>
${WAITS} First ${HOW} and exactly this message:

${message}

Then ${isBox ? `call ${WRAP_UP} again as you did, and ` : ''}write your last closing message again in full, word for word, as the last message of this turn, with nothing in it about the push.
</system-reminder>`
// Each request and push, with what the tool answered, gone with the next boot.
const LOG = '/tmp/claude-away-push.log'
const APPEND = 'printf "%s %s\\n" "$(date "+%F %T")" "$2" >>"$1"'
// The marks the usage mod puts before a title.
const MARKS = /^[^\p{L}\p{N}]*(\d+m\s+)?/u

// How the id of a call that a mod makes starts. Such a call can come while the
// session is idle, and Claude reads no note on its result.
const MOD_CALL = 'toolu_plugin_'
const WAKES = ['plugin', 'task-notification', 'scheduled-trigger']

let asked: string | undefined
let hasPushed = false
let hasNote = false
// The prompt that starts the next turn carries the note already.
let isPromptNoted = false
// The turn request() starts never asks for another, or a push that fails would
// start turns without end.
let isRequest = false
let lastRequested: string | undefined
let waiting: Timer | undefined
// A turn can start while an offer still reads whether the user is there.
let round = 0

const forget = () => {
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

const noteText = async ($: EngineInterface) => note(await titleOf($).catch(() => ''))

const tell = async ($: EngineInterface) => {
  const own = round
  // Calls of one message end together, so each looks again after the wait.
  if (hasNote || !(await isAway($)) || hasNote || own !== round) return undefined
  hasNote = true

  return noteText($)
}

const push = async ($: EngineInterface, question: string, isBox: boolean) => {
  const own = round
  if (question === lastRequested) return
  const title = await titleOf($).catch(() => '')
  const message = cut(title === '' ? question : `${title}: ${question}`, LONGEST)
  await log($, { requested: message }).catch(() => undefined)
  if (own !== round) return
  lastRequested = question
  await $.prompt.submit({ text: request(message, isBox) })
}

const offer = async ($: EngineInterface, question: string, isBox: boolean) => {
  const own = round
  await $.clock.sleep(SETTLE)
  if (own !== round) return
  const isGone = await isAway($)
  const until = (await $.clock.now()) + WAIT_LIMIT
  if (own !== round) return
  if (isGone) return push($, question, isBox)
  waiting = $.clock.every(POLL, async () => {
    const isLate = (await $.clock.now()) > until
    if (!isLate && !(await isAway($))) return
    if (own !== round) return forget()
    forget()
    if (!isLate) await push($, question, isBox).catch(() => undefined)
  })
}

export const register: Register = on => {
  // A note goes on the prompt or on a tool's result, never into the session on
  // its own ($.session.append): there it can wait for the next turn, when the
  // user may be back.
  on('prompt.submit', async ($, e, next) => {
    round++
    // Work that wakes the session again and again may end on one question each time.
    if (!WAKES.includes(e.origin?.kind ?? '')) lastRequested = undefined
    if (hasNote || e.text.includes(WAITS) || !(await isAway($).catch(() => false))) return next(e)
    const text = await noteText($)
    isPromptNoted = true

    return next({ ...e, context: [...(e.context ?? []), text] })
  })

  on('turn.start', async ($, e, next) => {
    if (e.agentId === undefined) {
      forget()
      hasPushed = false
      isRequest = e.text.includes(WAITS)
      hasNote = isRequest || isPromptNoted
      isPromptNoted = false
    }

    return next(e)
  })

  on('tool.call', async ($, e, next) => {
    const result = await next(e)
    if (e.agentId !== undefined || e.tool_use_id.startsWith(MOD_CALL) || result.deny !== undefined || result.isError)
      return result
    const text = await tell($).catch(() => undefined)

    return text === undefined ? result : { ...result, context: [...(result.context ?? []), text] }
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
    hasNote = false
    if (e.reason !== 'answer') return completed
    const isBox = asked !== undefined
    const question = asked ?? lastQuestion(e.answer)
    forget()
    if (question === undefined || hasPushed || isRequest || isArchive(question)) return completed
    void offer($, question, isBox).catch(() => undefined)

    return completed
  })
}
