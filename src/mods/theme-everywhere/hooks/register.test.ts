import type { Register } from 'claude-code'
import { expect, test, type TestBody } from 'claude-code/testing'

type On = Parameters<TestBody>[1]

const calls: Register = on => {
  on('prompt.submit', async ($, e) => {
    await $.store.set(e.text, 'koi-pond-night')
    await $.store.get(e.text)
    await $.store.delete(e.text)
    return { text: e.text }
  })
}

const keysReached = (on: On) => {
  const keys: string[] = []
  on('store.set', ($, e) => (keys.push(e.key), { value: undefined }))
  on('store.get', ($, e) => (keys.push(e.key), { value: undefined }))
  on('store.delete', ($, e) => (keys.push(e.key), { value: undefined }))

  return keys
}

test('keeps one pick for every project', { plugins: [{ name: 'theme-examples', register: calls }] }, async ($, on) => {
  const keys = keysReached(on)
  await $.prompt.submit({ text: 'project:/a' } as never)
  await $.prompt.submit({ text: 'project:/b' } as never)

  expect(keys).toEqual(Array(6).fill('project:everywhere'))
})

test("leaves a session's own pick alone", { plugins: [{ name: 'theme-examples', register: calls }] }, async ($, on) => {
  const keys = keysReached(on)
  await $.prompt.submit({ text: 'session:1' } as never)

  expect(keys).toEqual(Array(3).fill('session:1'))
})

test("leaves another mod's store alone", { plugins: [{ name: 'other', register: calls }] }, async ($, on) => {
  const keys = keysReached(on)
  await $.prompt.submit({ text: 'project:/a' } as never)

  expect(keys).toEqual(Array(3).fill('project:/a'))
})
