import { expect, test } from 'claude-code/testing'
import { fixLinks } from './register'

const URL = 'https://example.com/docs/pull/12'
const WHOLE = `[${URL}](${URL})`

test('puts the whole address after the words of a link', async () => {
  expect(fixLinks(`See [the guide](${URL}) first.`)).toBe(`See the guide (${WHOLE}) first.`)
  expect(fixLinks(`- **[PR 12](${URL})**: merged`)).toBe(`- **PR 12 (${WHOLE})**: merged`)
  expect(fixLinks(`[\`guide.md\`](${URL})`)).toBe(`\`guide.md\` (${WHOLE})`)
})

test('puts the whole address in place of a shortened, another or no address', async () => {
  for (const text of ['example.com/docs/pull/12', 'https://www.example.com/docs/pull/12/', 'https://other.example', ''])
    expect(fixLinks(`[${text}](${URL})`)).toBe(WHOLE)
})

test('keeps an address with brackets whole', async () => {
  const url = 'https://example.com/wiki/Mod_(add-on)'

  expect(fixLinks(`[Mod](${url}).`)).toBe(`Mod ([${url}](${url})).`)
})

test('leaves a whole link, a source number, a picture and other links as written', async () => {
  for (const text of [WHOLE, `[1](${URL})`, `![a cat](${URL})`, '[PR 12 merge](#local_x)', '[register.ts](hooks/register.ts)'])
    expect(fixLinks(text)).toBe(text)
})

test('fixes the text of a reply, not its tool calls or a subagent', async ($, on) => {
  const kept: unknown[] = []
  on('session.append', ($, e, next) => (kept.push(e.message.content), next(e)))
  const call = { type: 'tool_use', id: 't1', name: 'Write', input: { content: `[guide](${URL})` } }
  const said = { type: 'text', text: `[guide](${URL})` }
  const row = { door: 'response', origin: { kind: 'model', model: 'm' }, uuid: 'u1', message: { type: 'assistant', role: 'assistant', content: [said, call] } }
  await $.session.append(row as never)
  await $.session.append({ ...row, agentId: 'a1' } as never)
  await $.session.append({ ...row, door: 'note' } as never)

  expect(kept).toEqual([[{ type: 'text', text: `guide (${WHOLE})` }, call], [said, call], [said, call]])
})

test('leaves code as written and fixes the link after it', async () => {
  const link = `[guide](${URL})`
  const fixed = `guide (${WHOLE})`
  for (const code of [`\`${link}\``, `\`\`a \` ${link}\`\``, `\`\`\`text\n${link}\n\`\`\``, `\`\`\`\`md\n\`\`\`\n${link}\n\`\`\`\n${link}\n\`\`\`\``, `  ~~~\n  ${link}\n  ~~~`, `> \`\`\`\n> ${link}\n> \`\`\``])
    expect(fixLinks(`${code}\n${link}`)).toBe(`${code}\n${fixed}`)
  expect(fixLinks(`\`\`\`text\n${link}`)).toBe(`\`\`\`text\n${link}`)
})
