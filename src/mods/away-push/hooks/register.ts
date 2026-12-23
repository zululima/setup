import type { EngineInterface, Register, Timer } from 'claude-code'

const WRAP_UP = 'mcp__ccd_turn__wrap_up'
// The phone counts as gone from the home Wi-Fi only after ten minutes, so a
// question asked just after the user left waits this long for them to be away.
const WAIT_LIMIT = 15 * 60_000
const POLL = 30_000
// Phones cut a longer message.
const LONGEST = 200
const LONGEST_TITLE = 60
// Each push and what the tool answered, gone with the next boot.
const LOG = '/tmp/claude-away-push.log'
const APPEND = 'printf "%s %s\\n" "$(date "+%F %T")" "$2" >>"$1"'
// The marks the usage mod puts before a title.
const MARKS = /^[^\p{L}\p{N}]*(\d+m\s+)?/u

let asked: string | undefined
let hasPushed = false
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
  const { stdout } = await $.process.run(['grep', '-a', '^{"type":"custom-title"', transcriptPath])
  const last = stdout.trimEnd().split('\n').at(-1) ?? ''
  if (last === '') return ''
  const { customTitle } = JSON.parse(last) as { customTitle?: string }

  return cut((customTitle ?? '').replace(MARKS, ''), LONGEST_TITLE)
}

const push = async ($: EngineInterface, question: string) => {
  const title = await titleOf($).catch(() => '')
  const message = cut(title === '' ? question : `${title}: ${question}`, LONGEST)
  const answer = await $.tool
    .call({ tool: 'PushNotification', message, status: 'proactive' })
    .then(({ deny, result }) => (deny === undefined ? result : { deny }), (error: unknown) => ({ error: String(error) }))
  await $.process.run(['sh', '-c', APPEND, 'sh', LOG, JSON.stringify({ message, answer })])
}

const offer = async ($: EngineInterface, question: string) => {
  const own = round
  const isGone = await isAway($)
  const until = (await $.clock.now()) + WAIT_LIMIT
  if (own !== round) return
  if (isGone) return push($, question)
  waiting = $.clock.every(POLL, async () => {
    const isLate = (await $.clock.now()) > until
    if (!isLate && !(await isAway($))) return
    if (own !== round) return
    forget()
    if (!isLate) await push($, question).catch(() => undefined)
  })
}

export const register: Register = on => {
  on('turn.start', ($, e, next) => {
    if (e.agentId === undefined) {
      forget()
      hasPushed = false
    }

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
    if (e.agentId === undefined && result.deny === undefined) hasPushed = true

    return result
  })

  on('turn.complete', async ($, e, next) => {
    const completed = await next(e)
    if (e.agentId !== undefined || e.reason !== 'answer') return completed
    const question = asked ?? lastQuestion(e.answer)
    forget()
    if (question === undefined || hasPushed || isArchive(question)) return completed
    void offer($, question).catch(() => undefined)

    return completed
  })
}
