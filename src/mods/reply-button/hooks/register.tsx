import { atom, read, update } from 'claude-code'
import type { Register } from 'claude-code'

import type { Question } from '../types'

// The Claude app builds no next-step box for a reply to a prompt from another
// device (anthropics/claude-code#106279), nor for any reply after it until the
// user types in the app on this machine.
const isFar = atom({ plugin: 'reply-button', key: 'isFar' } as const, false)
const question = atom({ plugin: 'reply-button', key: 'question' } as const, null as Question)

const HERE = ['composer', 'sdk']
// The app sends these as if the user had typed them.
const APP_EVENT = /^\s*<(side-sessions|ci-monitor)-event\b/
// Yes answers no question that opens on one of these or offers two choices.
const OPEN =
  /^(who|what|when|where|which|why|how|kuka|mikä|mitä|minkä|milloin|missä|miksi|miten|kumpi|kumman)(?!\p{L})|\s(or|vai)\s/iu

const yesQuestion = (answer: string): Question => {
  const line = answer.trimEnd().split('\n').at(-1)?.replace(/[*_`]/g, '').trim() ?? ''
  const sentence = line.split(/(?<=[.!?])\s+/).at(-1) ?? ''

  return /\?["')\]]*$/.test(sentence) && !OPEN.test(sentence) ? sentence : null
}

export const register: Register = on => {
  on('prompt.submit', async ($, e, next) => {
    if (e.origin.kind === 'bridge') await update($, isFar, () => true)
    else if (HERE.includes(e.origin.kind) && !APP_EVENT.test(e.text)) await update($, isFar, () => false)

    return next(e)
  })

  on('turn.start', async ($, e, next) => {
    if (e.agentId === undefined) await update($, question, () => null)

    return next(e)
  })

  on('turn.complete', async ($, e, next) => {
    const completed = await next(e)
    if (e.agentId === undefined)
      await update($, question, () => (e.reason === 'answer' ? yesQuestion(e.answer) : null))

    return completed
  })

  on('ui.render', { component: 'AbovePrompt' }, async ($, e, next) => {
    const asked = await read($, question)
    const isShown = (await read($, isFar)) && asked !== null && !e.props.isWorking && !e.props.hasSurvey
    if (!isShown) return next(e)

    const { Button } = $.ui.resolve(e)

    return (
      <Button
        key="yes"
        label={e.surface === 'mobile' ? 'Yes' : 'Yes (press 1)'}
        hotkey="1"
        onPress={async () => {
          // A second press, or one on a drawing of an older question, finds it gone.
          let isOpen = false
          await update($, question, now => {
            isOpen = now === asked

            return isOpen ? null : now
          })
          if (isOpen) void $.prompt.submit({ text: 'Yes', asUser: true, consent: 'Pressed Yes' })
        }}
      />
    )
  })
}
