import { expect, mock, test, type TestBody } from 'claude-code/testing'

const TURN = { durationMs: 1, isAborted: false, turnId: 't1', reason: 'answer' } as const
const MARKER = '/tmp/marker'
const PUSHES = '/me/Misc/.claude-away-push'
const PRESENCE = '/me/Misc/.claude-presence'
const ASKS = 'Two routes are open.\n\nShall I take the first one?'
const QUESTION = 'Shall I take the first one?'
const BOX = 'mcp__ccd_turn__wrap_up'
const PUSH = { tool: 'PushNotification', message: QUESTION, status: 'proactive' } as const
const MINUTE = 60_000

type Engine = Parameters<TestBody>[0]
type On = Parameters<TestBody>[1]

// Stands in for the user, the other sessions and Syncthing around one session, a.
const world = (on: On, { isHere = false, titles = '' }: { isHere?: boolean; titles?: string } = {}) => {
  const requested: string[] = []
  const texts: string[] = []
  const logged: string[] = []
  const notified: string[] = []
  const files = new Map<string, { data: string; mtimeMs: number }>()
  const state = { isHere, refusal: undefined as string | undefined, now: 0, isHooked: false, isShown: false }
  const clock = mock.clock(on, { now: 0 })
  const advance = async (ms: number) => {
    for (let left = ms; left > 0; left -= 1_000) {
      state.now += Math.min(left, 1_000)
      await clock.advance(Math.min(left, 1_000))
    }
  }
  const put = (path: string, data = 'x') => files.set(path, { data, mtimeMs: state.now })
  const drop = (name: string) => files.delete(`${PUSHES}/${name}`)
  const names = () =>
    [...files.keys()].filter(path => path.startsWith(`${PUSHES}/`)).map(path => path.slice(PUSHES.length + 1)).sort()
  const other = (session: string, title: string) =>
    put(`${PUSHES}/waiting-${session}`, JSON.stringify({ title, question: `What about ${title}?` }))
  mock.env(on, { CLAUDE_CLIENT_PRESENCE_FILE: MARKER, HOME: '/me' })
  on('fs.exists', ($, e) => ({ value: e.path === MARKER && state.isHere }))
  on('fs.write', ($, e) => (put(e.path, e.text), { value: undefined }) as never)
  on('fs.read', ($, e) => ({ value: files.get(e.path)?.data ?? '' }))
  on('fs.remove', ($, e) => (files.delete(e.path), { value: undefined }) as never)
  on('fs.list', ($, e) => ({
    value: [...files]
      .filter(([path]) => path.startsWith(`${e.path}/`))
      .map(([path, { data, mtimeMs }]) => ({
        name: path.slice((e.path ?? '').length + 1),
        kind: 'file' as const,
        size: data.length,
        mtimeMs,
        isLink: false,
      })),
  }))
  on('session.info', () => ({ value: { transcriptPath: '/tmp/t.jsonl' } }))
  on('session.id', () => ({ value: 'a' }))
  on('process.run', ($, e) => {
    if (e.argv[0] === 'sh') logged.push(e.argv.at(-1) ?? '')
    const stdout = e.argv[0] === 'uname' ? 'mac.local\n' : titles
    return { value: { exitCode: 0, stdout, stderr: '', isStdoutTruncated: false, isStderrTruncated: false } }
  })
  on('prompt.submit', ($, e) => {
    if (e.origin?.kind === 'plugin') texts.push(e.text) && requested.push(e.text.split('\n\n')[1] ?? '')
    return { text: e.text }
  })
  on('ui.notify', ($, e) => {
    if (!state.isHooked) throw new Error('no notifications')
    notified.push(e.text)
    state.isShown = true
    return { value: { isSent: false, reason: 'no-surface' } } as never
  })
  on('ui.cancelNotify', () => ((state.isShown = false), { value: undefined }) as never)
  on('classic.PreToolUse', ($, e, next) => (state.refusal === undefined ? next(e) : { deny: state.refusal }))
  on('tool.call', { tool: 'PushNotification' }, ($, e) => ({ result: { message: e.message, pushSent: true } }))
  on('tool.call', { tool: BOX }, () => ({ result: 'ok' }))
  on('turn.start', ($, e) => ({ turnId: e.turnId }))
  on('turn.complete', () => ({ text: '' }))
  on('session.end', ($, e) => ({ sessionId: e.sessionId }))

  return { requested, texts, logged, notified, state, advance, put, drop, names, other }
}

const start = ($: Engine, text = 'hi') => $.turn.start({ turnId: 't1', text } as never)
const type = ($: Engine, text = 'hi', kind = 'composer') => $.prompt.submit({ text, origin: { kind } } as never)
const ask = ($: Engine, answer = ASKS) => $.turn.complete({ ...TURN, answer })
const turn = async ($: Engine, answer = ASKS) => {
  await type($)
  await start($)
  await ask($, answer)
}

test('sends a question once nothing was typed for five minutes', async ($, on) => {
  const { requested, names, advance } = world(on)
  await turn($)
  await advance(4.9 * MINUTE)
  expect(requested).toEqual([])
  expect(names()).toEqual(['typed-mac', 'waiting-a'])

  await advance(MINUTE)
  expect(requested).toEqual([QUESTION])
})

test('leaves the request to the hook, with no notification left on screen', async ($, on) => {
  const { requested, notified, state, advance } = world(on)
  state.isHooked = true
  await turn($)
  await advance(5.2 * MINUTE)
  expect(notified).toHaveLength(1)
  expect(notified[0]).toMatch(/^<system-reminder>\nThe user has left every machine/)
  expect(state.isShown).toBe(false)

  await start($, notified[0])
  await advance(10 * MINUTE)
  expect(requested).toEqual([])
})

test('sends the request itself when no hook starts the turn', async ($, on) => {
  const { requested, notified, state, advance } = world(on)
  state.isHooked = true
  await turn($)
  await advance(6 * MINUTE)

  expect(notified).toHaveLength(1)
  expect(requested).toEqual([QUESTION])
})

test('starts the five minutes over when the user types in another session or at the other machine', async ($, on) => {
  const { requested, advance, put } = world(on)
  await turn($)
  for (const machine of ['mac', 'desktop', 'mac']) {
    await advance(4 * MINUTE)
    put(`${PUSHES}/typed-${machine}`)
  }
  await advance(4.9 * MINUTE)
  expect(requested).toEqual([])

  await advance(MINUTE)
  expect(requested).toHaveLength(1)
})

test('counts the five minutes from when the user left the last machine', async ($, on) => {
  const { requested, state, advance, put } = world(on, { isHere: true })
  await turn($)
  await advance(20 * MINUTE)
  state.isHere = false
  put(`${PRESENCE}/mac`, '1200 away')
  await advance(4.9 * MINUTE)
  expect(requested).toEqual([])

  await advance(MINUTE)
  expect(requested).toHaveLength(1)
})

test('names every waiting question in one push, the newest first', async ($, on) => {
  const { requested, advance, other } = world(on, { titles: title('Tekken online') })
  other('b', 'Tax return')
  other('c', 'New tyres')
  await advance(10_000)
  await turn($)
  await advance(6 * MINUTE)

  expect(requested).toEqual(['3 questions wait: Tekken online; Tax return; New tyres'])
})

test('leaves the push to the session that asked last, and stays quiet once it went', async ($, on) => {
  const { requested, advance, other, put } = world(on)
  await turn($)
  await advance(10_000)
  other('b', 'Tax return')
  await advance(5.5 * MINUTE)
  expect(requested).toEqual([])

  put(`${PUSHES}/sent-desktop`)
  await advance(60 * MINUTE)
  expect(requested).toEqual([])
})

test('sends the push a minute later when the session that asked last does not', async ($, on) => {
  const { requested, advance, other } = world(on)
  await turn($)
  await advance(10_000)
  other('b', 'Tax return')
  await advance(6.5 * MINUTE)

  expect(requested).toHaveLength(1)
  expect(requested[0]).toMatch(/^2 questions wait: Tax return; /)
})

test('sends nothing more until the user has typed or been at a machine', async ($, on) => {
  const { requested, advance, put } = world(on)
  await type($)
  put(`${PUSHES}/sent-mac`)
  await advance(MINUTE)
  put(`${PUSHES}/sent-mac`)
  await start($)
  await ask($)
  await advance(3 * 60 * MINUTE)
  expect(requested).toEqual([])

  put(`${PUSHES}/typed-desktop`)
  await advance(6 * MINUTE)
  expect(requested).toHaveLength(1)
})

test('sends another push in work mode for a question that came after the last one', async ($, on) => {
  const { requested, advance, put } = world(on)
  put(`${PUSHES}/work-mode`, 'on\n')
  await type($)
  await advance(MINUTE)
  put(`${PUSHES}/sent-mac`)
  await advance(2 * MINUTE)
  await start($)
  await ask($)
  await advance(7.9 * MINUTE)
  expect(requested).toEqual([])

  await advance(MINUTE)
  expect(requested).toEqual([QUESTION])
})

test('names the questions that came since the last push together in work mode', async ($, on) => {
  const { requested, advance, other, put } = world(on, { titles: title('Tekken online') })
  put(`${PUSHES}/work-mode`, 'on')
  await type($)
  await advance(MINUTE)
  put(`${PUSHES}/sent-desktop`)
  await advance(MINUTE)
  other('b', 'Tax return')
  await advance(3 * MINUTE)
  await start($)
  await ask($)
  await advance(8 * MINUTE)

  expect(requested).toEqual(['2 questions wait: Tekken online; Tax return'])
})

test('sends a question asked long after the last push within two minutes in work mode', async ($, on) => {
  const { requested, advance, put } = world(on)
  put(`${PUSHES}/work-mode`, 'on')
  await type($)
  await advance(MINUTE)
  put(`${PUSHES}/sent-mac`)
  await advance(60 * MINUTE)
  await start($)
  await ask($)
  await advance(2 * MINUTE)

  expect(requested).toEqual([QUESTION])
})

test('goes back to one push once work mode is off', async ($, on) => {
  const { requested, advance, put } = world(on)
  put(`${PUSHES}/work-mode`, 'on')
  await type($)
  await advance(MINUTE)
  put(`${PUSHES}/sent-mac`)
  await start($)
  await ask($)
  await advance(5 * MINUTE)
  put(`${PUSHES}/work-mode`, 'off')
  await advance(60 * MINUTE)

  expect(requested).toEqual([])
})

test('sends nothing in work mode while the user is at a machine', async ($, on) => {
  const { requested, advance, put } = world(on, { isHere: true })
  put(`${PUSHES}/work-mode`, 'on')
  await type($)
  put(`${PUSHES}/sent-mac`)
  await advance(MINUTE)
  await start($)
  await ask($)
  await advance(20 * MINUTE)

  expect(requested).toEqual([])
})

test('clears the questions a push named', async ($, on) => {
  const { texts, names, advance, other } = world(on)
  other('b', 'Tax return')
  await turn($)
  await advance(6 * MINUTE)
  expect(names()).toEqual(['sent-mac', 'typed-mac', 'waiting-a', 'waiting-b'])

  await start($, texts[0])
  await $.tool.call(PUSH)
  await ask($)
  await advance(60 * MINUTE)
  expect(names()).toEqual(['sent-mac', 'typed-mac'])
  expect(texts).toHaveLength(1)
})

test('leaves the other questions to the next session when its push fails', async ($, on) => {
  const { texts, names, state, advance, other } = world(on)
  other('b', 'Tax return')
  await turn($)
  await advance(6 * MINUTE)
  state.refusal = 'The user is at one of their machines'
  await start($, texts[0])
  await $.tool.call(PUSH)
  await ask($, 'The push failed. Shall I look into it?')
  await advance(60 * MINUTE)

  expect(names()).toEqual(['typed-mac', 'waiting-b'])
  expect(texts).toHaveLength(1)
})

test('stops waiting once another session has told of its question', async ($, on) => {
  const { requested, advance, put, drop, names } = world(on)
  await turn($)
  await advance(MINUTE)
  drop('waiting-a')
  await advance(MINUTE)
  await start($)
  await ask($)
  await advance(MINUTE)
  expect(names()).toEqual(['typed-mac'])

  put(`${PUSHES}/typed-mac`)
  await advance(10 * MINUTE)
  expect(requested).toEqual([])
})

test('keeps a prompt that was not typed from starting the five minutes over', async ($, on) => {
  const { names, advance } = world(on)
  await type($, 'done', 'task-notification')
  await type($, 'hello', 'peer')
  await type($, '<side-sessions-event>one ended</side-sessions-event>', 'sdk')
  await advance(1_000)
  expect(names()).toEqual([])

  await type($, 'yes', 'bridge')
  await advance(1_000)
  expect(names()).toEqual(['typed-mac'])
})

test('drops a waiting question once the next turn starts or the session ends', async ($, on) => {
  const { requested, names, advance } = world(on)
  await turn($)
  await advance(MINUTE)
  await start($)
  expect(names()).toEqual(['typed-mac'])

  await ask($)
  await advance(MINUTE)
  await $.session.end({ reason: 'other', sessionId: 'a' } as never)
  expect(names()).toEqual(['typed-mac'])
  await advance(10 * MINUTE)
  expect(requested).toEqual([])
})

test('gives up on a question the user stayed with for 25 minutes', async ($, on) => {
  const { requested, names, state, advance } = world(on, { isHere: true })
  await turn($)
  await advance(26 * MINUTE)
  expect(names()).toEqual(['typed-mac'])

  state.isHere = false
  await advance(10 * MINUTE)
  expect(requested).toEqual([])
})

test('asks for nothing more when Claude pushed in the turn', async ($, on) => {
  const { requested, logged, advance } = world(on)
  await start($)
  await $.tool.call(PUSH)
  await ask($)
  await advance(20 * MINUTE)

  expect(requested).toEqual([])
  expect(logged).toHaveLength(1)
  expect(logged[0]).toMatch(/"pushSent":true/)
})

test('takes the question of the next-step box over the answer', async ($, on) => {
  const { requested, texts, advance } = world(on)
  await start($)
  await $.tool.call({ tool: BOX, recap: 'Done.', ask: 'Is the drive in?' } as never)
  await ask($, 'The prompt was fine.')
  await advance(6 * MINUTE)

  expect(requested).toEqual(['Is the drive in?'])
  expect(texts[0]).toMatch(/call mcp__ccd_turn__wrap_up again/)
})

test('asks for the question alone, never for the whole message again', async ($, on) => {
  const { texts, advance } = world(on)
  await turn($)
  await advance(6 * MINUTE)

  expect(texts[0]).toMatch(/end this turn with two short lines/)
  expect(texts[0]).toMatch(/write none of it again/)
  expect(texts[0]).not.toMatch(/again in full/)
})

test('takes a question whose mark stands inside a closing quote or bracket', async ($, on) => {
  const { requested, advance } = world(on)
  await ask($, 'Was it "Is it on?"')
  await advance(6 * MINUTE)

  expect(requested).toEqual(['Was it "Is it on?"'])
})

for (const mark of ['\u{1F525} 12m', '\u23F0 <1m', '\u{1F9CA} 14h', '\u{1F9CA} <1h'])
  test(`names the session by its last title, without ${mark} before it`, async ($, on) => {
    const { requested, advance } = world(on, { titles: title('Old') + title(`\u{1F427} ${mark} Tekken online`) })
    await ask($)
    await advance(6 * MINUTE)

    expect(requested).toEqual([`Tekken online: ${QUESTION}`])
  })

test('stays quiet for a statement, an archive question, an agent and an interrupted turn', async ($, on) => {
  const { requested, names, advance } = world(on)
  await ask($, 'All done.')
  await ask($, 'Shall I archive this session now that its handoff is written?')
  await $.turn.complete({ ...TURN, answer: ASKS, agentId: 'a1' })
  await $.turn.complete({ ...TURN, answer: ASKS, reason: 'aborted', isAborted: true })
  await advance(20 * MINUTE)

  expect(names()).toEqual([])
  expect(requested).toEqual([])
})

test('waits with the next question when a queued prompt answers the first', async ($, on) => {
  const { requested, advance } = world(on)
  await start($)
  await ask($, 'Shall I use plan A?')
  await advance(500)
  await type($)
  await advance(5_000)
  await start($)
  await ask($, 'Done.\n\nShall I deploy it now?')
  await advance(6 * MINUTE)

  expect(requested).toEqual(['Shall I deploy it now?'])
})

test('keeps a long message within what a phone shows', async ($, on) => {
  const { requested, advance } = world(on)
  await ask($, `${'Many words stand here. '.repeat(12)}Shall I go on?`)
  await advance(6 * MINUTE)
  expect(requested).toEqual(['Shall I go on?'])
})

test('cuts a question longer than that', async ($, on) => {
  const { requested, advance } = world(on)
  await ask($, `${'word '.repeat(60)}?`)
  await advance(6 * MINUTE)

  expect((requested[0] ?? '').length).toBe(200)
})

function title(customTitle: string) {
  return `${JSON.stringify({ type: 'custom-title', customTitle, sessionId: 'a' })}\n`
}
