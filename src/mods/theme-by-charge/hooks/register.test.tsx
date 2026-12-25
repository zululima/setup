import type { Register } from 'claude-code'
import { expect, mock, test, type TestBody } from 'claude-code/testing'

type On = Parameters<TestBody>[1]

const START = { cwd: '/', surface: 'desktop', isInteractive: true } as const

// Stands in for theme-examples: a prompt picks a theme or clears it.
const picker: Register = on => {
  on('prompt.submit', async ($, e) => {
    if (e.text === 'off') await $.theme.clear()
    else await $.theme.set({ backdrop: { scene: e.text } })
    return { text: e.text }
  })
}
const plugins = [{ name: 'theme-examples', register: picker }]

const world = (on: On, { isDesktop = true } = {}) => {
  const state = { answer: 'none', exitCode: 0 }
  const looks: string[] = []
  const clock = mock.clock(on, { now: 0 })
  mock.env(on, isDesktop ? { CLAUDE_CODE_HOST_SESSION_ID: 'local_1' } : {})
  on('session.start', ($, e) => ({ cwd: e.cwd }))
  on('process.run', () => ({
    value: {
      exitCode: state.exitCode,
      stdout: `${state.answer}\n`,
      stderr: '',
      isStdoutTruncated: false,
      isStderrTruncated: false,
    },
  }))
  on('theme.set', ($, e) => {
    looks.push((e.backdrop as { scene: string }).scene)
    return { value: { isDrawn: true, requestId: 'r1' } }
  })
  on('theme.clear', () => {
    looks.push('off')
    return { value: { isDrawn: false, reason: 'cleared' } }
  })

  return { state, looks, clock }
}

test('shows what the script names, and only a change', { plugins }, async ($, on) => {
  const { state, looks, clock } = world(on)
  await $.session.start(START)
  await clock.advance(1_000)
  expect(looks).toEqual([])

  state.answer = 'deep-water'
  await clock.advance(60_000)
  expect(looks).toEqual(['deep-water'])

  state.answer = 'departure-board'
  await clock.advance(30_000)
  state.answer = 'none'
  await clock.advance(30_000)
  expect(looks).toEqual(['deep-water', 'departure-board', 'off'])
})

test('keeps the theme when the script fails', { plugins }, async ($, on) => {
  const { state, looks, clock } = world(on)
  state.answer = 'deep-water'
  await $.session.start(START)
  await clock.advance(1_000)
  state.answer = ''
  state.exitCode = 1
  await clock.advance(30_000)

  expect(looks).toEqual(['deep-water'])
})

test("leaves the user's own pick up until it is cleared", { plugins }, async ($, on) => {
  const { state, looks, clock } = world(on)
  state.answer = 'deep-water'
  await $.session.start(START)
  await clock.advance(1_000)
  await $.prompt.submit({ text: 'aurora' } as never)
  state.answer = 'none'
  await clock.advance(30_000)
  expect(looks).toEqual(['deep-water', 'aurora'])

  state.answer = 'vector-range'
  await $.prompt.submit({ text: 'off' } as never)
  await clock.advance(1_000)
  expect(looks).toEqual(['deep-water', 'aurora', 'off', 'vector-range'])
})

test('does nothing outside the desktop app', { plugins }, async ($, on) => {
  const { state, looks, clock } = world(on, { isDesktop: false })
  state.answer = 'deep-water'
  await $.session.start(START)
  await clock.advance(60_000)

  expect(looks).toEqual([])
})

const backdrop = (scene: string, plugin = 'theme-by-charge') =>
  ({
    plugin,
    component: 'Backdrop',
    requestId: 'r1',
    surface: 'desktop',
    props: { scene, plugin, glass: false },
  }) as const

test('draws each theme the script can name', async $ => {
  for (const scene of ['departure-board', 'braille-stars', 'dither-dunes-night', 'vector-range', 'ember', 'aurora', 'deep-water']) {
    const ui = await $.ui.mount(backdrop(scene))
    expect((await ui.find({ type: 'Svg' }))?.props.source).toContain('<svg')
    await ui.unmount()
  }
})

test("leaves another mod's scene to that mod", async ($, on) => {
  on('ui.render', ($, e) => {
    const { Text } = $.ui.resolve(e)
    return <Text>beneath</Text>
  })
  const ui = await $.ui.mount(backdrop('deep-water', 'theme-examples'))

  expect(await ui.find({ type: 'Svg' })).toBeUndefined()
  await ui.unmount()
})
