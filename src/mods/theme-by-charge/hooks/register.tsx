import type { EngineInterface, Register } from 'claude-code'

import { brailleStarsSvg } from './scenes/braille-stars'
import { auroraSvg, deepWaterSvg, emberSvg } from './scenes/classic'
import { departureBoardSvg } from './scenes/departure-board'
import { ditherDunesNightSvg } from './scenes/dither-dunes'
import { vectorRangeSvg } from './scenes/vector-range'

const POLL = 30_000

// The scenes and their glass are those of theme-examples 0.6.0, which draws only a theme it set itself.
const THEMES: Record<string, { draw: () => string; glass: { blur: number; tint: string; opacity: number } }> = {
  'deep-water': { draw: deepWaterSvg, glass: { blur: 14, tint: '#062c3a', opacity: 0.34 } },
  aurora: { draw: auroraSvg, glass: { blur: 18, tint: '#14123a', opacity: 0.3 } },
  ember: { draw: emberSvg, glass: { blur: 12, tint: '#2a0d12', opacity: 0.3 } },
  'vector-range': { draw: vectorRangeSvg, glass: { blur: 22, tint: '#0e2f27', opacity: 0.42 } },
  'dither-dunes-night': { draw: ditherDunesNightSvg, glass: { blur: 18, tint: '#1c1712', opacity: 0.4 } },
  'braille-stars': { draw: brailleStarsSvg, glass: { blur: 20, tint: '#0a1430', opacity: 0.3 } },
  'departure-board': { draw: departureBoardSvg, glass: { blur: 14, tint: '#1a120b', opacity: 0.34 } },
}

const drawn = new Map<string, string>()
const sourceOf = (id: string) => {
  const source = drawn.get(id) ?? THEMES[id]?.draw()
  if (source !== undefined) drawn.set(id, source)
  return source
}

let shown = 'none'
// A theme another mod set, such as a pick in /custom-theme, stands until it is cleared.
let isPicked = false
let isChecking = false

const show = async ($: EngineInterface, id: string) => {
  if (isPicked || id === shown) return
  const theme = THEMES[id]
  if (theme !== undefined) await $.theme.set({ backdrop: { scene: id, glass: theme.glass }, overrideColorScheme: 'dark' })
  else await $.theme.clear()
  shown = theme === undefined ? 'none' : id
}

const check = async ($: EngineInterface) => {
  if (isChecking) return
  isChecking = true
  try {
    const { exitCode, stdout } = await $.process.run(['bash', `${$.plugin.root}/theme.sh`], { timeoutMs: 20_000 })
    if (exitCode === 0) await show($, stdout.trim())
  } catch {
    // The next check tries again.
  } finally {
    isChecking = false
  }
}

export const register: Register = on => {
  on('session.start', async ($, e, next) => {
    // Only the desktop app draws a backdrop.
    if ((await $.env.get('CLAUDE_CODE_HOST_SESSION_ID')) !== undefined) {
      $.clock.after(1_000, () => void check($))
      $.clock.every(POLL, () => void check($))
    }

    return next(e)
  })

  on('theme.set', async ($, e, next) => {
    const result = await next(e)
    if (next.origin.plugin !== $.plugin.name) {
      isPicked = true
      shown = 'none'
    }

    return result
  })

  on('theme.clear', async ($, e, next) => {
    const result = await next(e)
    if (next.origin.plugin !== $.plugin.name) {
      isPicked = false
      shown = 'none'
      $.clock.after(1_000, () => void check($))
    }

    return result
  })

  on('ui.render', { component: 'Backdrop' }, ($, e, next) => {
    const source = e.props.plugin === $.plugin.name ? sourceOf(e.props.scene) : undefined
    if (source === undefined || e.surface !== 'desktop') return next(e)
    const { Svg } = $.ui.resolve(e)

    return <Svg isInteractive alt="" source={source} />
  })
}
