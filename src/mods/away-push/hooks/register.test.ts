import { expect, mock, test, type TestBody } from 'claude-code/testing'

const TURN = { durationMs: 1, isAborted: false, turnId: 't1', reason: 'answer' } as const
const MARKER = '/tmp/marker'
const ASKS = 'Two routes are open.\n\nShall I take the first one?'
const BOX = 'mcp__ccd_turn__wrap_up'
const PUSH = { tool: 'PushNotification', message: 'Shall I take the first one?', status: 'proactive' } as const

type Engine = Parameters<TestBody>[0]
type On = Parameters<TestBody>[1]

const world = (on: On, { isHere = false, titles = '' }: { isHere?: boolean; titles?: string } = {}) => {
  const requested: string[] = []
  const texts: string[] = []
  const prompts: (readonly string[])[] = []
  const logged: string[] = []
  const state = { isHere, refusal: undefined as string | undefined }
  const clock = mock.clock(on, { now: 0 })
  mock.env(on, { CLAUDE_CLIENT_PRESENCE_FILE: MARKER })
  on('fs.exists', ($, e) => ({ value: e.path === MARKER && state.isHere }))
  on('session.info', () => ({ value: { transcriptPath: '/tmp/t.jsonl' } }))
  on('process.run', ($, e) => {
    if (e.argv[0] === 'sh') logged.push(e.argv.at(-1) ?? '')
    return { value: { exitCode: 0, stdout: titles, stderr: '', isStdoutTruncated: false, isStderrTruncated: false } }
  })
  on('prompt.submit', ($, e) => {
    if (e.text === 'hi') prompts.push(e.context ?? [])
    else texts.push(e.text) && requested.push(e.text.split('\n\n')[1] ?? '')
    return { text: e.text }
  })
  on('classic.PreToolUse', ($, e, next) => (state.refusal === undefined ? next(e) : { deny: state.refusal }))
  on('tool.call', { tool: 'PushNotification' }, ($, e) => ({ result: { message: e.message, pushSent: true } }))
  on('tool.call', { tool: 'Bash' }, () => ({ result: { stdout: '', stderr: '' } }) as never)
  on('tool.call', { tool: BOX }, () => ({ result: 'ok' }))
  on('turn.start', ($, e) => ({ turnId: e.turnId }))
  on('turn.complete', () => ({ text: '' }))

  return { requested, texts, prompts, logged, state, clock }
}

const start = ($: Engine, agentId?: string) =>
  $.turn.start({ turnId: 't1', text: 'hi', ...(agentId === undefined ? {} : { agentId }) } as never)
const type = ($: Engine) => $.prompt.submit({ text: 'hi' } as never)
// Resolves with what Claude reads after the call's result.
const bash = async ($: Engine, more: Record<string, string> = {}) =>
  (await $.tool.call({ tool: 'Bash', command: 'ls', ...more } as never)).context ?? []

test('tells Claude after the first call that nobody is there', async ($, on) => {
  const row = (customTitle: string) => `${JSON.stringify({ type: 'custom-title', customTitle, sessionId: 'a' })}\n`
  world(on, { titles: row('Old') + row('\u{1F427} \u{1F525} 12m Tekken online') })
  await start($)
  const notes = await bash($)

  expect(notes).toHaveLength(1)
  expect(notes[0]).toMatch(/call PushNotification/)
  expect(notes[0]).toMatch(/Tekken online: /)
})

test('tells Claude beside the prompt, and not again in its turn', async ($, on) => {
  const { prompts } = world(on)
  for (let i = 0; i < 2; i++) {
    await type($)
    await start($)
    expect(await bash($)).toEqual([])
    await $.turn.complete({ ...TURN, answer: 'Done.' })
  }

  expect(prompts.map(context => context.length)).toEqual([1, 1])
  expect(prompts[0]?.[0]).toMatch(/call PushNotification/)
})

test('leaves a prompt as typed while the user is there', async ($, on) => {
  const { prompts } = world(on, { isHere: true })
  await type($)

  expect(prompts).toEqual([[]])
})

test('starts no turn after the one it started, known by its text', async ($, on) => {
  const { requested, clock } = world(on)
  await $.turn.complete({ ...TURN, answer: ASKS })
  await clock.advance(3_000)
  await start($)
  await $.turn.start({ turnId: 't1', text: 'The user has left every machine, and this session waits for their answer.' } as never)
  await $.turn.complete({ ...TURN, answer: 'The push failed. Shall I look into it?' })
  await clock.advance(3_000)

  expect(requested).toHaveLength(1)
})

test('tells Claude once the user leaves in the middle of a turn', async ($, on) => {
  const { state } = world(on, { isHere: true })
  await start($)
  expect(await bash($)).toEqual([])

  state.isHere = false
  expect(await bash($)).toHaveLength(1)
  expect(await bash($)).toEqual([])
})

test('tells Claude once when several calls end together', async ($, on) => {
  const { state } = world(on, { isHere: true })
  await start($)
  state.isHere = false
  const notes = await Promise.all([bash($), bash($), bash($)])

  expect(notes.flat()).toHaveLength(1)
})

test('leaves the note for the next prompt when another mod calls a tool in an idle session', async ($, on) => {
  const { prompts } = world(on)
  await start($)
  await $.turn.complete({ ...TURN, answer: 'Done.' })
  expect(await bash($, { tool_use_id: 'toolu_plugin_1' })).toEqual([])

  await type($)
  expect(prompts[0]).toHaveLength(1)
})

test('tells a subagent nothing', async ($, on) => {
  world(on)
  await start($, 'a1')

  expect(await bash($, { agentId: 'a1' })).toEqual([])
})

test('asks for nothing more when Claude pushed in the turn', async ($, on) => {
  const { requested, logged, clock } = world(on)
  await start($)
  await $.tool.call(PUSH)
  await $.turn.complete({ ...TURN, answer: ASKS })
  await clock.advance(20 * 60_000)

  expect(requested).toEqual([])
  expect(logged).toHaveLength(1)
  expect(logged[0]).toMatch(/"pushSent":true/)
})

test('counts a push that a hook refused as none', async ($, on) => {
  const { requested, state, clock } = world(on)
  state.refusal = 'The user is at one of their machines'
  await start($)
  await $.tool.call(PUSH)
  await $.turn.complete({ ...TURN, answer: ASKS })
  await clock.advance(3_000)

  expect(requested).toEqual(['Shall I take the first one?'])
})

test('requests the push of the question a turn ended on without one', async ($, on) => {
  const { requested, clock } = world(on)
  await start($)
  await $.turn.complete({ ...TURN, answer: ASKS })
  await clock.advance(3_000)

  expect(requested).toEqual(['Shall I take the first one?'])
})

test('starts no turn after the one it started, whatever that one says', async ($, on) => {
  const { requested, texts, clock } = world(on)
  await start($)
  await $.turn.complete({ ...TURN, answer: ASKS })
  await clock.advance(3_000)
  await $.turn.start({ turnId: 't1', text: texts[0] } as never)
  expect(await bash($)).toEqual([])
  await $.turn.complete({ ...TURN, answer: 'The push failed. Shall I look into it?' })
  await clock.advance(30 * 60_000)

  expect(requested).toHaveLength(1)
})

test('never requests the same question twice in a row', async ($, on) => {
  const { requested, clock } = world(on)
  for (let i = 0; i < 6; i++) {
    await start($)
    await $.turn.complete({ ...TURN, answer: ASKS })
    await clock.advance(3_000)
  }

  expect(requested).toEqual(['Shall I take the first one?'])
})

test('takes a question whose mark stands inside a closing quote or bracket', async ($, on) => {
  const { requested, clock } = world(on)
  await $.turn.complete({ ...TURN, answer: 'Was it "Is it on?"' })
  await clock.advance(3_000)
  expect(requested).toEqual(['Was it "Is it on?"'])
})

test('names the session by its last title, without the marks before it', async ($, on) => {
  const row = (customTitle: string) => `${JSON.stringify({ type: 'custom-title', customTitle, sessionId: 'a' })}\n`
  const { requested, clock } = world(on, { titles: row('Old') + row('\u{1F427} \u{1F525} 12m Tekken online') })
  await $.turn.complete({ ...TURN, answer: ASKS })
  await clock.advance(3_000)

  expect(requested).toEqual(['Tekken online: Shall I take the first one?'])
})

test('takes the question of the next-step box over the answer', async ($, on) => {
  const { requested, texts, clock } = world(on)
  await $.tool.call({ tool: BOX, recap: 'Done.', ask: 'Is the drive in?' } as never)
  await $.turn.complete({ ...TURN, answer: 'The prompt was fine.' })
  await clock.advance(3_000)

  expect(requested).toEqual(['Is the drive in?'])
  expect(texts[0]).toMatch(/call mcp__ccd_turn__wrap_up again/)
})

test('stays quiet for a statement, an archive question, an agent and an interrupted turn', async ($, on) => {
  const { requested, clock } = world(on)
  await $.turn.complete({ ...TURN, answer: 'All done.' })
  await $.turn.complete({ ...TURN, answer: 'Shall I archive this session now that its handoff is written?' })
  await $.turn.complete({ ...TURN, answer: ASKS, agentId: 'a1' })
  await $.turn.complete({ ...TURN, answer: ASKS, reason: 'aborted', isAborted: true })
  await clock.advance(20 * 60_000)

  expect(requested).toEqual([])
})

test('waits for the user to leave, and requests once', async ($, on) => {
  const { requested, state, clock } = world(on, { isHere: true })
  await $.turn.complete({ ...TURN, answer: ASKS })
  await clock.advance(19 * 60_000)
  expect(requested).toEqual([])

  state.isHere = false
  await clock.advance(5 * 60_000)
  expect(requested).toEqual(['Shall I take the first one?'])
})

test('gives up on a question the user stayed with for 25 minutes', async ($, on) => {
  const { requested, state, clock } = world(on, { isHere: true })
  await $.turn.complete({ ...TURN, answer: ASKS })
  await clock.advance(26 * 60_000)
  state.isHere = false
  await clock.advance(10 * 60_000)

  expect(requested).toEqual([])
})

test('requests nothing for a question a queued prompt answers, and the next one is asked for', async ($, on) => {
  const { requested, clock } = world(on)
  await start($)
  await $.turn.complete({ ...TURN, answer: 'Shall I use plan A?' })
  await clock.advance(500)
  await type($)
  await clock.advance(5_000)
  await start($)
  await $.turn.complete({ ...TURN, answer: 'Done.\n\nShall I deploy it now?' })
  await clock.advance(3_000)

  expect(requested).toEqual(['Shall I deploy it now?'])
})

test('requests a question again once the user has typed since', async ($, on) => {
  const { requested, clock } = world(on)
  for (let i = 0; i < 2; i++) {
    await type($)
    await start($)
    await $.turn.complete({ ...TURN, answer: ASKS })
    await clock.advance(3_000)
  }

  expect(requested).toHaveLength(2)
})

test('drops a waiting question once the next turn starts', async ($, on) => {
  const { requested, state, clock } = world(on, { isHere: true })
  await $.turn.complete({ ...TURN, answer: ASKS })
  await start($)
  state.isHere = false
  await clock.advance(5 * 60_000)

  expect(requested).toEqual([])
})

test('keeps a long message within what a phone shows', async ($, on) => {
  const { requested, clock } = world(on)
  await $.turn.complete({ ...TURN, answer: `${'Many words stand here. '.repeat(12)}Shall I go on?` })
  await clock.advance(3_000)
  expect(requested).toEqual(['Shall I go on?'])
})

test('cuts a question longer than that', async ($, on) => {
  const { requested, clock } = world(on)
  await $.turn.complete({ ...TURN, answer: `${'word '.repeat(60)}?` })
  await clock.advance(3_000)

  expect((requested[0] ?? '').length).toBe(200)
})
