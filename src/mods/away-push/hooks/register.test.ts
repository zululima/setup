import { expect, mock, test, type TestBody } from 'claude-code/testing'

const TURN = { durationMs: 1, isAborted: false, turnId: 't1', reason: 'answer' } as const
const MARKER = '/tmp/marker'
const ASKS = 'Two routes are open.\n\nShall I take the first one?'
const BOX = 'mcp__ccd_turn__wrap_up'

type On = Parameters<TestBody>[1]

const world = (on: On, { isHere = false, titles = '' }: { isHere?: boolean; titles?: string } = {}) => {
  const pushed: string[] = []
  const logged: string[] = []
  const state = { isHere }
  const clock = mock.clock(on, { now: 0 })
  mock.env(on, { CLAUDE_CLIENT_PRESENCE_FILE: MARKER })
  on('fs.exists', ($, e) => ({ value: e.path === MARKER && state.isHere }))
  on('session.info', () => ({ value: { transcriptPath: '/tmp/t.jsonl' } }))
  on('process.run', ($, e) => {
    if (e.argv[0] === 'sh') logged.push(e.argv.at(-1) ?? '')
    return { value: { exitCode: 0, stdout: titles, stderr: '', isStdoutTruncated: false, isStderrTruncated: false } }
  })
  on('tool.call', { tool: 'PushNotification' }, ($, e) => {
    pushed.push(e.message)
    return { result: { message: e.message, pushSent: true } }
  })
  on('tool.call', { tool: BOX }, () => ({ result: 'ok' }))
  on('turn.start', ($, e) => ({ turnId: e.turnId }))
  on('turn.complete', () => ({ text: '' }))

  return { pushed, logged, state, clock }
}

test('pushes the last line of the answer when it asks and nobody is there', async ($, on) => {
  const { pushed, clock } = world(on)
  await $.turn.complete({ ...TURN, answer: ASKS })
  await clock.settle()

  expect(pushed).toEqual(['Shall I take the first one?'])
})

test('takes a question whose mark stands inside a closing quote or bracket', async ($, on) => {
  const { pushed, clock } = world(on)
  await $.turn.complete({ ...TURN, answer: 'Was it "Is it on?"' })
  await clock.settle()
  await $.turn.complete({ ...TURN, answer: 'Which one (a or b?)' })
  await clock.settle()

  expect(pushed).toEqual(['Was it "Is it on?"', 'Which one (a or b?)'])
})

test('names the session by its last title, without the marks before it', async ($, on) => {
  const row = (customTitle: string) => `${JSON.stringify({ type: 'custom-title', customTitle, sessionId: 'a' })}\n`
  const { pushed, clock } = world(on, { titles: row('Old') + row('\u{1F427} \u{1F525} 12m Tekken online') })
  await $.turn.complete({ ...TURN, answer: ASKS })
  await clock.settle()

  expect(pushed).toEqual(['Tekken online: Shall I take the first one?'])
})

test('takes the question of the next-step box over the answer', async ($, on) => {
  const { pushed, clock } = world(on)
  await $.tool.call({ tool: BOX, recap: 'Done.', ask: 'Is the drive in?' } as never)
  await $.turn.complete({ ...TURN, answer: 'The prompt was fine.' })
  await clock.settle()

  expect(pushed).toEqual(['Is the drive in?'])
})

test('stays quiet for a statement, an archive question, an agent and an interrupted turn', async ($, on) => {
  const { pushed, clock } = world(on)
  await $.turn.complete({ ...TURN, answer: 'All done.' })
  await $.turn.complete({ ...TURN, answer: 'Shall I archive this session now that its handoff is written?' })
  await $.turn.complete({ ...TURN, answer: ASKS, agentId: 'a1' })
  await $.turn.complete({ ...TURN, answer: ASKS, reason: 'aborted', isAborted: true })
  await clock.advance(20 * 60_000)

  expect(pushed).toEqual([])
})

test('waits for the user to leave, and pushes once', async ($, on) => {
  const { pushed, state, clock } = world(on, { isHere: true })
  await $.turn.complete({ ...TURN, answer: ASKS })
  await clock.advance(9 * 60_000)
  expect(pushed).toEqual([])

  state.isHere = false
  await clock.advance(5 * 60_000)
  expect(pushed).toEqual(['Shall I take the first one?'])
})

test('gives up on a question the user stayed with for 15 minutes', async ($, on) => {
  const { pushed, state, clock } = world(on, { isHere: true })
  await $.turn.complete({ ...TURN, answer: ASKS })
  await clock.advance(16 * 60_000)
  state.isHere = false
  await clock.advance(10 * 60_000)

  expect(pushed).toEqual([])
})

test('drops a waiting question once the next turn starts', async ($, on) => {
  const { pushed, state, clock } = world(on, { isHere: true })
  await $.turn.complete({ ...TURN, answer: ASKS })
  await $.turn.start({ turnId: 't2' } as never)
  state.isHere = false
  await clock.advance(5 * 60_000)

  expect(pushed).toEqual([])
})

test('keeps a long message within what a phone shows', async ($, on) => {
  const { pushed, clock } = world(on)
  await $.turn.complete({ ...TURN, answer: `${'Many words stand here. '.repeat(12)}Shall I go on?` })
  await clock.settle()
  await $.turn.complete({ ...TURN, answer: `${'word '.repeat(60)}?` })
  await clock.settle()

  expect(pushed[0]).toBe('Shall I go on?')
  expect((pushed[1] ?? '').length <= 200).toBe(true)
})

test('adds no push to one Claude sent in the turn', async ($, on) => {
  const { pushed, clock } = world(on)
  await $.turn.start({ turnId: 't1' } as never)
  await $.tool.call({ tool: 'PushNotification', message: 'The build failed.', status: 'proactive' })
  await $.turn.complete({ ...TURN, answer: ASKS })
  await clock.settle()

  expect(pushed).toEqual(['The build failed.'])
})

test('logs what the tool answered', async ($, on) => {
  const { logged, clock } = world(on)
  await $.turn.complete({ ...TURN, answer: ASKS })
  await clock.settle()

  expect(logged).toHaveLength(1)
  expect(logged[0]).toMatch(/"pushSent":true/)
})
