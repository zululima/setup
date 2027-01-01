import type { Register } from 'claude-code'

// A fenced block, a code span or a web link, with the ! that makes it a picture, whichever comes first.
const PARTS =
  /^[ \t>]*(`{3,}(?=[^`\n]*$)|~{3,})[\s\S]*?(?:^[ \t>]*\1[`~]*[ \t]*$|$(?![\s\S]))|(?<!`)(`+)(?!`)[^\n]*?(?<!`)\2(?!`)|!?\[([^[\]\n]*)\]\((https?:\/\/(?:[^()\s]|\([^()\s]*\))+)\)/gm

const short = (address: string) => address.replace(/^(https?:\/\/)?(www\.)?/, '').replace(/\/$/, '')

// A source link whose text is its number, such as [1], stays as written.
export const fixLinks = (reply: string) =>
  reply.replace(PARTS, (part: string, _fence?: string, _ticks?: string, text?: string, url?: string) => {
    if (text === undefined || url === undefined || part.startsWith('!')) return part
    const words = text.replace(/`/g, '').trim()
    if (words === url || /^\d+$/.test(words)) return part
    const link = `[${url}](${url})`

    return words === '' || /^https?:\/\//.test(words) || short(words) === short(url) ? link : `${text.trim()} (${link})`
  })

export const register: Register = on => {
  on('session.append', { door: 'response' }, ($, e, next) => {
    if (e.agentId !== undefined) return next(e)
    const content = e.message.content.map(block =>
      block.type === 'text' ? { ...block, text: fixLinks(String(block.text)) } : block,
    )

    return next({ ...e, message: { ...e.message, content } })
  })
}
