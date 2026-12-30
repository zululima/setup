import { expect, test } from 'claude-code/testing'

const BAND = {
  plugin: 'reply-button',
  component: 'AbovePrompt',
  requestId: 'above-prompt',
  props: {
    hasSurvey: false,
    isCollapsed: false,
    isWorking: false,
    maxRows: 10,
    bodyColumns: 80,
    scroll: { offset: 0, bodyRows: 10 },
    view: {},
  },
} as const

type Kind = 'bridge' | 'sdk' | 'task-notification'

const setUp = (on: any) => {
  const sent: { text: string; asUser?: boolean; origin?: { kind: string } }[] = []
  on('prompt.submit', (_: unknown, e: any) => {
    sent.push(e)

    return { text: e.text }
  })
  on('turn.start', (_: unknown, e: any) => ({ turnId: e.turnId }))
  on('turn.complete', (_: unknown, e: any) => ({ text: e.answer }))

  return sent
}

const turn = async ($: any, kind: Kind, text: string, answer: string, reason = 'answer') => {
  await $.prompt.submit({ text, origin: { kind } })
  await $.turn.start({ text, turnId: 't1' })
  await $.turn.complete({ reason, answer, turnId: 't1' })
}

const labelOn = async ($: any, surface = 'desktop', props = {}) => {
  const ui = await $.ui.mount({ ...BAND, props: { ...BAND.props, ...props }, surface })
  const button = await ui.find({ type: 'Button' })
  await ui.unmount()

  return button?.props?.label
}

test('a question under a prompt from another device gets the button on every surface', async ($, on) => {
  setUp(on)
  await turn($, 'bridge', 'go on', 'Done.\n\nShall I install it?')

  for (const surface of ['terminal', 'desktop', 'vscode']) expect(await labelOn($, surface)).toBe('Yes (press 1)')
  expect(await labelOn($, 'mobile')).toBe('Yes')
})

test('a prompt typed on this machine gets no button, since the app builds its box', async ($, on) => {
  setUp(on)
  await turn($, 'sdk', 'go on', 'Shall I install it?')

  expect(await labelOn($)).toBe(undefined)
})

test('a task that ends keeps the button on, and a typed prompt takes it off', async ($, on) => {
  setUp(on)
  await turn($, 'bridge', 'go on', 'Running.')
  await turn($, 'task-notification', 'done', 'Shall I install it?')
  expect(await labelOn($)).toBe('Yes (press 1)')

  await turn($, 'sdk', '<side-sessions-event>x</side-sessions-event>', 'Shall I go on?')
  expect(await labelOn($)).toBe('Yes (press 1)')

  await turn($, 'sdk', 'wait', 'Shall I go on?')
  expect(await labelOn($)).toBe(undefined)
})

test('an ending that yes does not answer gets no button', async ($, on) => {
  setUp(on)
  for (const answer of [
    'All done.',
    'Shall I install it?\n\nIt is ready.',
    'Which one shall I install?',
    'Mikä näistä asennetaan?',
    'Shall I use a or b?',
    'Asennanko a vai b?',
  ]) {
    await turn($, 'bridge', 'go on', answer)
    expect(await labelOn($)).toBe(undefined)
  }
  await turn($, 'bridge', 'go on', 'Shall I install it?', 'aborted')
  expect(await labelOn($)).toBe(undefined)
})

test('no button shows while a turn runs or a survey asks', async ($, on) => {
  setUp(on)
  await turn($, 'bridge', 'go on', 'Shall I install it?')

  expect(await labelOn($, 'desktop', { isWorking: true })).toBe(undefined)
  expect(await labelOn($, 'desktop', { hasSurvey: true })).toBe(undefined)

  await $.turn.start({ text: 'next', turnId: 't2' })
  expect(await labelOn($)).toBe(undefined)
})

test('a press sends Yes once', async ($, on) => {
  const sent = setUp(on)
  await turn($, 'bridge', 'go on', 'Shall I install it?')
  const one = await $.ui.mount({ ...BAND, surface: 'desktop' })
  await one.press({ key: 'yes' })
  await one.press({ key: 'yes' }).catch(() => undefined)
  await one.unmount()

  const pressed = sent.slice(1)
  expect(pressed.length).toBe(1)
  expect(pressed[0]?.text).toBe('Yes')
  expect(await labelOn($)).toBe(undefined)
})
