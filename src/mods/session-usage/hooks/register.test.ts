import { expect, mock, test, type TestBody } from 'claude-code/testing'

const TURN = { answer: '', durationMs: 1, isAborted: false, turnId: 't1', reason: 'answer' } as const
const START = { cwd: '/', surface: 'terminal', isInteractive: true } as const
const FIRE = '\u{1F525}'
const ALARM = '\u23F0'
const ICE = '\u{1F9CA}'
const COOKIE = '\u{1F36A}'
const GEAR = '⚙️'
const FIVE = '5\uFE0F\u20E3'
const BOOK = '\u{1F4D6}'
const PHONE = '\u{1F4F1}'
const BLUE = '\u{1F535}'
const YELLOW = '\u{1F7E1}'
const RED = '\u{1F534}'
// 12:20 on 20 Oct at UTC+3
const NOW = 1792488000_000

const ran = (stdout: string) => ({
  value: { exitCode: 0, stdout, stderr: '', isStdoutTruncated: false, isStderrTruncated: false },
})

const warmFor = (minutes: number) => ran(`${NOW / 1000 + minutes * 60}\n0\n`)

test('reads its own transcript after a main turn and shows nothing without a limit', async ($, on) => {
  const shown: (string | undefined)[] = []
  const argvs: string[][] = []
  mock.clock(on, { now: NOW })
  on('session.id', () => ({ value: 'abc' }))
  on('process.run', ($, e) => {
    argvs.push([...e.argv])
    return warmFor(15)
  })
  on('ui.status', ($, e) => {
    shown.push(e.text)
    return { value: undefined }
  })
  on('turn.complete', () => ({ text: '' }))

  await $.turn.complete(TURN)

  expect(argvs).toHaveLength(1)
  expect(argvs[0]?.[0]).toMatch(/\/usage\.sh$/)
  expect(argvs[0]?.slice(1)).toEqual(['--status', 'abc'])
  expect(shown).toEqual([undefined])
})

test('reads the transcript on each tick while a main turn runs', async ($, on) => {
  let runs = 0
  const clock = mock.clock(on, { now: NOW })
  on('session.id', () => ({ value: 'abc' }))
  on('process.run', ($, e) => {
    if (e.argv[1] !== '--status') return ran('')
    runs++
    return warmFor(60)
  })
  on('ui.status', () => ({ value: undefined }))
  on('session.start', () => ({ cwd: '/' }))
  on('turn.start', ($, e) => ({ turnId: e.turnId }))
  on('turn.complete', () => ({ text: '' }))

  await $.session.start(START)
  await $.turn.start({ text: 'go', turnId: 't1', agentId: 'sub' })
  await clock.advance(15_000)
  expect(runs).toBe(1)

  await $.turn.start({ text: 'go', turnId: 't1' })
  await clock.advance(30_000)
  expect(runs).toBe(3)

  await $.turn.complete(TURN)
  await clock.advance(30_000)
  expect(runs).toBe(4)
})

test('shows its own Chrome sign-in until it ends', async ($, on) => {
  const shown: (string | undefined)[] = []
  const clock = mock.clock(on, { now: NOW })
  on('session.id', () => ({ value: 'abc' }))
  on('process.run', ($, e) => {
    if (e.argv[1] === '--next') return ran('')
    return ran(`${NOW / 1000 + 60}\n${NOW / 1000 + 2 * 60}\n`)
  })
  on('ui.status', ($, e) => {
    shown.push(e.text)
    return { value: undefined }
  })
  on('session.start', () => ({ cwd: '/' }))

  await $.session.start(START)
  await clock.advance(60_001)
  await clock.advance(59_999)

  expect(shown).toEqual([`${COOKIE} 2m`, `${COOKIE} 1m`, `${COOKIE} <1m`, undefined])
})

test('reads the other sessions again within seconds of a prompt in one of them', async ($, on) => {
  const written: string[] = []
  let beaconAt = NOW - 600_000
  let nextRuns = 0
  const clock = mock.clock(on, { now: NOW })
  mock.env(on, { CLAUDE_CONFIG_DIR: '/config' })
  on('session.id', () => ({ value: 'abc' }))
  on('fs.stat', ($, e) => {
    expect(e.path).toBe('/config/usage-beacon')
    return { value: { kind: 'file', size: 4, mtimeMs: beaconAt, isLink: false } }
  })
  on('fs.write', ($, e) => {
    written.push(e.path)
    beaconAt = NOW + 7_000
    return { value: undefined }
  })
  on('process.run', ($, e) => {
    if (e.argv[1] !== '--next') return warmFor(59)
    nextRuns++
    return ran('')
  })
  on('ui.status', () => ({ value: undefined }))
  on('session.start', () => ({ cwd: '/' }))
  on('turn.start', ($, e) => ({ turnId: e.turnId }))

  await $.session.start(START)
  await clock.advance(5_000)
  expect(nextRuns).toBe(1)

  beaconAt = NOW + 6_000
  await clock.advance(5_000)
  expect(nextRuns).toBe(2)

  // Its own prompt writes the beacon and reads nothing again.
  await $.turn.start({ text: 'go', turnId: 't1', agentId: 'sub' })
  expect(written).toEqual([])
  await $.turn.start({ text: 'go', turnId: 't2' })
  expect(written).toEqual(['/config/usage-beacon'])
  await clock.advance(5_000)
  expect(nextRuns).toBe(2)
})

test('reads the other sessions again within seconds of an archive in the app', async ($, on) => {
  const stated = new Set<string>()
  const root = '/me/Library/Application Support/Claude/claude-code-sessions'
  const index = `${root}/org/account/archived-sessions.idx`
  const entry = (name: string, kind: 'file' | 'dir') => ({ name, kind, size: 0, mtimeMs: 0, isLink: false })
  let archivedAt = NOW - 600_000
  let nextRuns = 0
  const clock = mock.clock(on, { now: NOW })
  mock.env(on, { HOME: '/me' })
  on('session.id', () => ({ value: 'abc' }))
  on('fs.list', ($, e) => {
    if (e.path === root) return { value: [entry('org', 'dir'), entry('notes.json', 'file')] }
    if (e.path === `${root}/org`) return { value: [entry('account', 'dir'), entry('local_1.json', 'file')] }
    return { value: [] }
  })
  on('fs.stat', ($, e) => {
    stated.add(e.path)
    if (e.path !== index) return { deny: 'missing' }
    return { value: { kind: 'file', size: 4, mtimeMs: archivedAt, isLink: false } }
  })
  on('process.run', ($, e) => {
    if (e.argv[1] !== '--next') return warmFor(59)
    nextRuns++
    return ran('')
  })
  on('ui.status', () => ({ value: undefined }))
  on('session.start', () => ({ cwd: '/' }))

  await $.session.start(START)
  await clock.advance(5_000)
  expect(nextRuns).toBe(1)
  expect([...stated].sort()).toEqual(['/me/.claude/usage-beacon', index])

  archivedAt = NOW + 6_000
  await clock.advance(5_000)
  expect(nextRuns).toBe(2)

  await clock.advance(5_000)
  expect(nextRuns).toBe(2)
})

test('leaves a subagent turn alone and clears on no line', async ($, on) => {
  const shown: (string | undefined)[] = []
  mock.clock(on, { now: NOW })
  on('session.id', () => ({ value: 'abc' }))
  on('process.run', () => ran(''))
  on('ui.status', ($, e) => {
    shown.push(e.text)
    return { value: undefined }
  })
  on('turn.complete', () => ({ text: '' }))

  await $.turn.complete({ ...TURN, agentId: 'sub' })
  expect(shown).toEqual([])

  await $.turn.complete(TURN)
  expect(shown).toEqual([undefined])
})

const secs = (at: number) => new Date(at).toISOString().replace(/\.\d+Z$/, 'Z')
const LIMITS = '/config/plan-limits.json'
const WEEKLY = 'Weekly · all models'
const FABLE = 'Weekly · Fable'

const card = (fiveHour: number, weekly: number) => ({
  value: {
    content: [
      {
        type: 'text' as const,
        text: JSON.stringify({
          plan: {
            status: 'ok',
            windows: [
              { label: '5-hour limit', percentUsed: fiveHour, resetsAt: new Date(NOW + 7_200_244).toISOString() },
              { label: WEEKLY, percentUsed: weekly, resetsAt: new Date(NOW + 10_800_000).toISOString() },
              { label: FABLE, percentUsed: 51, resetsAt: new Date(NOW + 10_800_000).toISOString() },
            ],
          },
        }),
      },
    ],
    isError: false,
  },
})

test('shows the 5-hour, weekly and Fable limits of the usage card, asked once a minute by one session', async ($, on) => {
  const shown: (string | undefined)[] = []
  const files = new Map<string, string>()
  let asked = 0
  const clock = mock.clock(on, { now: NOW })
  mock.env(on, { CLAUDE_CONFIG_DIR: '/config' })
  on('session.id', () => ({ value: 'abc' }))
  on('process.run', ($, e) => {
    if (e.argv[0] === 'uname') return ran('mac.local\n')
    if (e.argv[1] === '--status') return warmFor(30)
    return ran('')
  })
  on('ui.status', ($, e) => {
    shown.push(e.text)
    return { value: undefined }
  })
  on('fs.read', ($, e) => {
    const text = files.get(e.path)
    return text === undefined ? { deny: 'missing' } : { value: text }
  })
  on('fs.write', ($, e) => {
    files.set(e.path, e.text)
    return { value: undefined }
  })
  on('mcp.call', ($, e) => {
    if (e.server === 'ccd_sidebar') return { value: { content: [], isError: true } }
    expect([e.server, e.tool]).toEqual(['ccd_session_mgmt', 'get_usage'])
    asked++
    return card(78, 89.4)
  })
  on('session.start', () => ({ cwd: '/' }))
  on('session.measure', ($, e) => ({ changed: e.changed }))

  await $.session.start(START)
  expect(asked).toBe(1)
  expect(shown.at(-1)).toBe(`${FIVE} ${YELLOW} 78%, ${YELLOW} 89%, ${BOOK} 51%`)
  expect(JSON.parse(files.get(LIMITS) ?? '{}')).toEqual({
    machine: 'mac',
    writtenAt: secs(NOW),
    writtenEpoch: NOW / 1000,
    checkedEpoch: NOW / 1000,
    windows: [
      { label: '5-hour limit', percentUsed: 78, resetsAt: secs(NOW + 7_200_000), resetsEpoch: NOW / 1000 + 7_200 },
      { label: WEEKLY, percentUsed: 89.4, resetsAt: secs(NOW + 10_800_000), resetsEpoch: NOW / 1000 + 10_800 },
      { label: FABLE, percentUsed: 51, resetsAt: secs(NOW + 10_800_000), resetsEpoch: NOW / 1000 + 10_800 },
    ],
  })

  // Within the minute it reads only the file.
  await clock.advance(45_000)
  expect(asked).toBe(1)

  // Another session of the machine asked the card meanwhile.
  const file = JSON.parse(files.get(LIMITS) ?? '{}')
  const windows = [{ ...file.windows[0], percentUsed: 80 }, file.windows[1], file.windows[2]]
  files.set(LIMITS, JSON.stringify({ ...file, checkedEpoch: (NOW + 50_000) / 1000, windows }))
  await clock.advance(15_000)
  expect(asked).toBe(1)
  expect(shown.at(-1)).toBe(`${FIVE} ${YELLOW} 80%, ${YELLOW} 89%, ${BOOK} 51%`)

  // A minute after that it asks, and an older figure of the same window does
  // not set the one on file back.
  await clock.advance(60_000)
  expect(asked).toBe(2)
  expect(shown.at(-1)).toBe(`${FIVE} ${YELLOW} 80%, ${YELLOW} 89%, ${BOOK} 51%`)

  // After an early reset the card is far under the figure on file, which it
  // replaces, while the 5-hour figure two points over the card's stays.
  const before = JSON.parse(files.get(LIMITS) ?? '{}')
  const stale = [before.windows[0], { ...before.windows[1], percentUsed: 100 }, before.windows[2]]
  files.set(LIMITS, JSON.stringify({ ...before, windows: stale }))
  await clock.advance(60_000)
  expect(asked).toBe(3)
  expect(shown.at(-1)).toBe(`${FIVE} ${YELLOW} 80%, ${YELLOW} 89%, ${BOOK} 51%`)
  expect(JSON.parse(files.get(LIMITS) ?? '{}').windows[1].percentUsed).toBe(89.4)

  // A turn reports the other two windows, and the figure only the card gives
  // stays.
  await $.session.measure({
    context: { window: 1_000_000 },
    rateLimits: [
      { kind: 'five_hour', percentUsed: 81, resetsAt: new Date(NOW + 7_200_000).toISOString() },
      { kind: 'seven_day', percentUsed: 90.2, resetsAt: new Date(NOW + 10_800_000).toISOString() },
    ],
    changed: ['rateLimits'],
  })
  expect(shown.at(-1)).toBe(`${FIVE} ${YELLOW} 81%, ${RED} 90%, ${BOOK} 51%`)

  // Fable's figure gets a circle beside the book from 75%.
  const last = JSON.parse(files.get(LIMITS) ?? '{}')
  const high = [last.windows[0], last.windows[1], { ...last.windows[2], percentUsed: 75 }]
  files.set(LIMITS, JSON.stringify({ ...last, windows: high }))
  await clock.advance(15_000)
  expect(asked).toBe(3)
  expect(shown.at(-1)).toBe(`${FIVE} ${YELLOW} 81%, ${RED} 90%, ${BOOK} ${YELLOW} 75%`)
})

const HEADED = '/config/usage-next/heading.json'

// The app's sidebar as its tools show it, and the calls the mod made to it.
const headed = async (
  $: Parameters<TestBody>[0],
  on: Parameters<TestBody>[1],
  sections: { id: string; kind: string; name: string; session_count?: number }[],
  kept?: string,
) => {
  const files = new Map<string, string>(kept === undefined ? [] : [[HEADED, JSON.stringify({ name: kept })]])
  const calls: string[] = []
  const app = { weekly: 89.4, sections, files, calls }
  const clock = mock.clock(on, { now: NOW })
  mock.env(on, { CLAUDE_CONFIG_DIR: '/config' })
  on('session.id', () => ({ value: 'abc' }))
  on('process.run', ($, e) => (e.argv[0] === 'uname' ? ran('mac.local\n') : e.argv[1] === '--status' ? warmFor(30) : ran('')))
  on('ui.status', () => ({ value: undefined }))
  on('fs.read', ($, e) => {
    const text = files.get(e.path)
    return text === undefined ? { deny: 'missing' } : { value: text }
  })
  on('fs.write', ($, e) => {
    files.set(e.path, e.text)
    return { value: undefined }
  })
  on('mcp.call', ($, e) => {
    const said = (text: string, isError = false) => ({ value: { content: [{ type: 'text' as const, text }], isError } })
    if (e.tool === 'get_usage') return card(78, app.weekly)
    if (e.server !== 'ccd_sidebar') return said('', true)
    const args = e.args as { name?: string; section_id?: string; show_empty_groups?: boolean }
    calls.push([e.tool, args.section_id, args.name, args.show_empty_groups].filter(a => a !== undefined).join(' '))
    if (e.tool === 'list_sections') return said(JSON.stringify(app.sections, null, 2))
    if (e.tool === 'set_view') return said('{}')
    if (e.tool === 'create_section') {
      const made = { id: 'cg-1', kind: 'manual', name: args.name ?? '' }
      app.sections.push(made)
      return said(JSON.stringify(made))
    }
    const section = app.sections.find(s => s.id === args.section_id)
    if (!section) return said('No section with that id (list_sections has the current ids).', true)
    if (e.tool === 'delete_section') {
      app.sections = app.sections.filter(s => s !== section)
      return said('Deleted the section.')
    }
    section.name = args.name ?? ''
    return said('Renamed the section.')
  })
  on('session.start', () => ({ cwd: '/' }))
  await $.session.start(START)
  await clock.advance(1)

  return { app, clock }
}

const BUILT_IN = { id: 'sessions', kind: 'sessions', name: '' }

test('heads the sidebar with the weekly limits and renames the heading as they move', async ($, on) => {
  const { app, clock } = await headed($, on, [BUILT_IN])
  expect(app.calls).toEqual(['list_sections', 'set_view true', 'create_section Week 89%, Fable 51%'])

  await clock.advance(120_000)
  expect(app.calls).toHaveLength(3)

  app.weekly = 90.6
  await clock.advance(60_000)
  expect(app.calls.slice(3)).toEqual(['list_sections', 'rename_section cg-1 Week 91%, Fable 51%'])
  expect(app.sections.map(s => s.name)).toEqual(['', 'Week 91%, Fable 51%'])
})

test('takes over a heading it finds rather than adding a second', async ($, on) => {
  const { app } = await headed($, on, [BUILT_IN, { id: 'cg-7', kind: 'manual', name: 'Week 12%, Fable 3%' }])
  expect(app.calls).toEqual(['list_sections', 'set_view true', 'rename_section cg-7 Week 89%, Fable 51%'])
})

test('adds no heading again once the user deleted it', async ($, on) => {
  const { app, clock } = await headed($, on, [BUILT_IN])
  app.sections = [BUILT_IN]
  app.weekly = 91
  await clock.advance(300_000)
  expect(app.calls.slice(3)).toEqual(['list_sections', 'list_sections'])
  expect(app.sections).toEqual([BUILT_IN])
})

test('keeps one heading of those several machines added, the one with the lowest id', async ($, on) => {
  const heading = (id: string, session_count: number) => ({ id, kind: 'manual', name: 'Week 12%, Fable 3%', session_count })
  const { app } = await headed($, on, [BUILT_IN, heading('cg-9', 0), heading('cg-5', 0), heading('cg-7', 0)], 'Week 12%, Fable 3%')
  expect(app.calls).toEqual([
    'list_sections',
    'delete_section cg-7',
    'delete_section cg-9',
    'rename_section cg-5 Week 89%, Fable 51%',
  ])
})

test('deletes no heading that holds sessions', async ($, on) => {
  const heading = (id: string, session_count: number) => ({ id, kind: 'manual', name: 'Week 12%, Fable 3%', session_count })
  const { app } = await headed($, on, [heading('cg-5', 0), heading('cg-7', 1), heading('cg-9', 2)], 'Week 12%, Fable 3%')
  expect(app.calls).toEqual(['list_sections', 'delete_section cg-5', 'rename_section cg-9 Week 89%, Fable 51%'])
})

test('leaves a heading another machine has already named', async ($, on) => {
  const { app } = await headed($, on, [{ id: 'cg-5', kind: 'manual', name: 'Week 89%, Fable 51%' }], 'Week 88%, Fable 51%')
  expect(app.calls).toEqual(['list_sections'])
  expect(JSON.parse(app.files.get(HEADED) ?? '')).toEqual({ name: 'Week 89%, Fable 51%' })
})

test('marks a limit a turn measures blue, yellow from 75% and red from 90%, and drops it at its reset', async ($, on) => {
  const shown: (string | undefined)[] = []
  const clock = mock.clock(on, { now: NOW })
  on('session.id', () => ({ value: 'abc' }))
  on('process.run', () => warmFor(59))
  on('ui.status', ($, e) => {
    shown.push(e.text)
    return { value: undefined }
  })
  on('session.start', () => ({ cwd: '/' }))
  on('session.measure', ($, e) => ({ changed: e.changed }))

  const measure = (fiveHour: number, weekly: number) =>
    $.session.measure({
      context: { window: 1_000_000 },
      rateLimits: [
        { kind: 'five_hour', percentUsed: fiveHour, resetsAt: new Date(NOW + 600_000).toISOString() },
        { kind: 'seven_day', percentUsed: weekly, resetsAt: new Date(NOW + 1_200_000).toISOString() },
      ],
      changed: ['rateLimits'],
    })

  await $.session.start(START)
  await measure(12.4, 74.4)
  expect(shown.at(-1)).toBe(`${FIVE} ${BLUE} 12%, ${BLUE} 74%`)

  await measure(12.4, 75)
  expect(shown.at(-1)).toBe(`${FIVE} ${BLUE} 12%, ${YELLOW} 75%`)

  await measure(76, 89.4)
  expect(shown.at(-1)).toBe(`${FIVE} ${YELLOW} 76%, ${YELLOW} 89%`)

  await measure(76, 90.4)
  expect(shown.at(-1)).toBe(`${FIVE} ${YELLOW} 76%, ${RED} 90%`)

  // A figure of the same window that is further back changes nothing.
  await measure(60, 90.4)
  expect(shown.at(-1)).toBe(`${FIVE} ${YELLOW} 76%, ${RED} 90%`)

  await clock.advance(600_000)
  expect(shown.at(-1)).toBe(`${RED} 90%`)

  await clock.advance(600_000)
  expect(shown.at(-1)).toBe(undefined)
})

const record = (id: string) => `/me/sessions/org/account/local_${id}.json`
const titleRow = (coldAt: number, title: string, kind: string, id: string, source = 'tool', sessionId = '') =>
  `${coldAt / 1000}\t${title}\t${kind}\t${record(id)}\t${source}\t${sessionId}`

const indexRow = (id: string, titles: string[], pr = '') => [record(id), pr, ...titles].join('\t')

test('counts each title down beside a fire while its cache is warm, then marks it with an ice cube', async ($, on) => {
  const records = new Map([
    [record('own'), { title: 'This work', titleSource: 'auto' }],
    [record('store'), { title: 'Store status', titleSource: 'tool' }],
    [record('old'), { title: `${FIRE} 41m ${ICE} 42m Old work`, titleSource: 'tool' }],
    [record('mine'), { title: 'Named by hand', titleSource: 'user' }],
  ])
  const renamed: string[] = []
  const clock = mock.clock(on, { now: NOW })
  on('session.id', () => ({ value: 'abc' }))
  on('process.run', ($, e) => {
    if (e.argv[1] === '--titles')
      return ran(
        `${titleRow(0, `${FIRE} 41m ${ICE} 42m Old work`, 'title', 'old')}\n` +
          `${titleRow(0, 'Named by hand', 'title', 'mine', 'user')}\n`,
      )
    if (e.argv[1] === '--next')
      return ran(
        `${titleRow(0, 'This work', 'own', 'own', 'auto')}\n${titleRow(NOW + 120_000, 'Store status', 'title', 'store')}\n`,
      )
    return warmFor(30)
  })
  on('ui.status', () => ({ value: undefined }))
  on('fs.read', ($, e) => {
    const found = records.get(e.path)
    return found ? { value: JSON.stringify(found) } : { deny: 'missing' }
  })
  on('mcp.call', ($, e) => {
    expect([e.server, e.tool]).toEqual(['ccd_session_mgmt', 'set_session_title'])
    const { session_id: id, title } = e.args as { session_id: string; title: string }
    renamed.push(`${id}: ${title}`)
    const path = `/me/sessions/org/account/${id}.json`
    records.set(path, { ...records.get(path)!, title, titleSource: 'tool' })
    return { value: { content: [], isError: false } }
  })
  on('session.start', () => ({ cwd: '/' }))
  on('turn.start', ($, e) => ({ turnId: e.turnId }))

  const titles = () => ['own', 'store', 'old', 'mine'].map(id => records.get(record(id))?.title)

  await $.session.start(START)
  await clock.advance(1)
  expect(renamed).toEqual([
    `local_own: ${FIRE} 30m This work`,
    `local_store: ${FIRE} 2m Store status`,
    `local_old: ${ICE} Old work`,
  ])

  await clock.advance(75_000)
  expect(titles()).toEqual([`${FIRE} 28m This work`, `${ALARM} <1m Store status`, `${ICE} Old work`, 'Named by hand'])

  await clock.advance(60_000)
  expect(titles()).toEqual([`${FIRE} 27m This work`, `${ICE} Store status`, `${ICE} Old work`, 'Named by hand'])

  // Once a minute, and not on each tick.
  expect(renamed.filter(r => r.startsWith('local_own')).length).toBe(4)

  await clock.advance(30 * 60_000)
  expect(titles()[0]).toBe(`${ICE} This work`)

  // A turn keeps the cache warm before the transcript shows for how long.
  await $.turn.start({ text: 'go', turnId: 't1' })
  await clock.advance(1)
  expect(titles()[0]).toBe(`${FIRE} This work`)
})

test('turns its own title to the alarm and the ice between ticks', async ($, on) => {
  let title = 'This work'
  const renamed: string[] = []
  const clock = mock.clock(on, { now: NOW })
  on('session.id', () => ({ value: 'abc' }))
  on('process.run', ($, e) => {
    if (e.argv[1] === '--next') return ran(`${titleRow(0, title, 'own', 'own')}\n`)
    if (e.argv[1] === '--status') return ran(`${NOW / 1000 + 65}\n0\n`)
    return ran('')
  })
  on('ui.status', () => ({ value: undefined }))
  on('fs.read', ($, e) =>
    e.path === record('own') ? { value: JSON.stringify({ title, titleSource: 'tool' }) } : { deny: 'missing' },
  )
  on('mcp.call', ($, e) => {
    if (e.tool === 'get_usage') return { value: { content: [], isError: true } }
    title = (e.args as { title: string }).title
    renamed.push(title)
    return { value: { content: [], isError: false } }
  })
  on('session.start', () => ({ cwd: '/' }))

  await $.session.start(START)
  await clock.advance(5_001)
  expect(renamed).toEqual([`${FIRE} 1m This work`, `${ALARM} <1m This work`])

  await clock.advance(59_999)
  expect(renamed.at(-1)).toBe(`${ICE} This work`)
})

// Quiet sessions whose records tell when each was last used, in hours ago.
const quiet = (on: Parameters<TestBody>[1], ago: Record<string, number>, coldAt: () => number = () => 0) => {
  const records = new Map(
    Object.entries(ago).map(([id, hours]) => [
      record(id),
      { title: `${id} work`, titleSource: 'tool', lastActivityAt: NOW - hours * 3_600_000 },
    ]),
  )
  const counts = { reads: 0, renames: 0 }
  const clock = mock.clock(on, { now: NOW })
  on('session.id', () => ({ value: 'abc' }))
  on('process.run', ($, e) => {
    if (e.argv[1] !== '--next') return ran('')
    return ran([...records].map(([path, { title }]) => [coldAt() / 1000, title, 'title', path, 'tool', path].join('\t')).join('\n'))
  })
  on('ui.status', () => ({ value: undefined }))
  on('fs.read', ($, e) => {
    const found = records.get(e.path)
    if (!found) return { deny: 'missing' }
    counts.reads++
    return { value: JSON.stringify(found) }
  })
  on('mcp.call', ($, e) => {
    if (e.tool === 'get_usage') return { value: { content: [], isError: true } }
    const { session_id: id, title } = e.args as { session_id: string; title: string }
    counts.renames++
    const path = `/me/sessions/org/account/${id}.json`
    records.set(path, { ...records.get(path)!, title })
    return { value: { content: [], isError: false } }
  })
  on('session.start', () => ({ cwd: '/' }))

  return {
    clock,
    counts,
    use: (id: string) => records.set(record(id), { ...records.get(record(id))!, lastActivityAt: clock.now() }),
    titles: () => [...records.values()].map(r => r.title),
  }
}

test('counts the hours since a cold session was last used, so a sort by name lists the last used first', async ($, on) => {
  const { clock, counts, titles } = quiet(on, { a: 1035.5, b: 95.5, c: 12.5, d: 3.5, e: 0.5 })

  await $.session.start(START)
  await clock.advance(1)
  expect(titles()).toEqual([`${ICE} 1035h a work`, `${ICE} 95h b work`, `${ICE} 12h c work`, `${ICE} 3h d work`, `${ICE} <1h e work`])
  const { compare } = new Intl.Collator(undefined, { numeric: true })
  expect(titles().sort(compare)).toEqual(titles().reverse())

  // Once an hour, and no record is read in between.
  const { reads, renames } = { ...counts }
  await clock.advance(29 * 60_000)
  expect(counts).toEqual({ reads, renames })
  await clock.advance(2 * 60_000)
  expect(titles()).toEqual([`${ICE} 1036h a work`, `${ICE} 96h b work`, `${ICE} 13h c work`, `${ICE} 4h d work`, `${ICE} 1h e work`])
  expect(counts.renames).toBe(renames + 5)
})

test('drops the hours of a session that warms up, and counts them from its last use once it is cold again', async ($, on) => {
  let coldAt = 0
  const { clock, titles, use } = quiet(on, { a: 14.5 }, () => coldAt)

  await $.session.start(START)
  await clock.advance(1)
  expect(titles()).toEqual([`${ICE} 14h a work`])

  use('a')
  coldAt = clock.now() + 5 * 60_000
  await clock.advance(90_000)
  expect(titles()[0]).toMatch(new RegExp(`^${FIRE} [34]m a work$`, 'u'))

  await clock.advance(5 * 60_000)
  expect(titles()).toEqual([`${ICE} <1h a work`])
  await clock.advance(2 * 3_600_000)
  expect(titles()).toEqual([`${ICE} 2h a work`])
})

test('starts each title with a penguin on Linux and leaves the title a penguin less room', async ($, on) => {
  const PENGUIN = '\u{1F427}'
  let title = `${PENGUIN} ${ICE} This work`
  const renamed: string[] = []
  const clock = mock.clock(on, { now: NOW })
  on('session.id', () => ({ value: 'abc' }))
  on('session.info', () => ({ value: { platform: 'linux' } as never }))
  on('env.get', ($, e) => ({ value: e.name === 'HOME' ? '/me' : undefined }))
  on('process.run', ($, e) => {
    if (e.argv[1] === '--next') return ran(`${titleRow(0, title, 'own', 'own')}\n`)
    if (e.argv[1] === '--status') return ran(`${NOW / 1000 + 125}\n0\n`)
    return ran('')
  })
  on('ui.status', () => ({ value: undefined }))
  on('fs.read', ($, e) => {
    if (e.path === record('own')) return { value: JSON.stringify({ title, titleSource: 'tool' }) }
    if (e.path === '/me/.config/Claude/config.json') return { value: JSON.stringify({ bootFrameLayout: { sidebarWidth: 420 } }) }
    return { deny: 'missing' }
  })
  on('mcp.call', ($, e) => {
    if (e.tool === 'get_usage') return { value: { content: [], isError: true } }
    title = (e.args as { title: string }).title
    renamed.push(title)
    return { value: { content: [], isError: false } }
  })
  on('session.start', () => ({ cwd: '/' }))
  on('tool.call', { tool: 'mcp__ccd_session_mgmt__set_session_title' }, () => ({ result: {} }))

  await $.session.start(START)
  await clock.advance(1)
  expect(renamed).toEqual([`${PENGUIN} ${FIRE} 2m This work`])

  await clock.advance(65_000)
  expect(renamed.at(-1)).toBe(`${PENGUIN} ${ALARM} <1m This work`)

  const rename = (title: string) =>
    $.tool.call({ tool: 'mcp__ccd_session_mgmt__set_session_title', session_id: 'local_other', title })
  expect((await rename('a'.repeat(27))).deny).toBe('The title is 27 characters. Keep it within 26, the emoji, minutes and hours not counted.')
  expect((await rename(`${PENGUIN} ${FIRE} 12m ${'a'.repeat(26)}`)).deny).toBeUndefined()
})

for (const mark of ['', '\u{1F427} \u{1F525} 2m '])
  test(`drops the phone and the machine of a phone session moved to the app, after "${mark}"`, async ($, on) => {
    const PENGUIN = '\u{1F427}'
    let title = `${mark}${PHONE} ${PENGUIN} This work`
    const renamed: string[] = []
    const clock = mock.clock(on, { now: NOW })
    on('session.id', () => ({ value: 'abc' }))
    on('session.info', () => ({ value: { platform: 'linux' } as never }))
    on('env.get', ($, e) => ({ value: e.name === 'HOME' ? '/me' : undefined }))
    on('process.run', ($, e) => {
      if (e.argv[1] === '--next') return ran(`${titleRow(0, title, 'own', 'own')}\n`)
      if (e.argv[1] === '--status') return ran(`${NOW / 1000 + 125}\n0\n`)
      return ran('')
    })
    on('ui.status', () => ({ value: undefined }))
    on('fs.read', ($, e) =>
      e.path === record('own') ? { value: JSON.stringify({ title, titleSource: 'tool' }) } : { deny: 'missing' },
    )
    on('mcp.call', ($, e) => {
      if (e.tool === 'get_usage') return { value: { content: [], isError: true } }
      title = (e.args as { title: string }).title
      renamed.push(title)
      return { value: { content: [], isError: false } }
    })
    on('session.start', () => ({ cwd: '/' }))
    on('tool.call', { tool: 'mcp__ccd_session_mgmt__set_session_title' }, () => ({ result: {} }))

    await $.session.start(START)
    await clock.advance(1)
    expect(renamed).toEqual([`${PENGUIN} ${FIRE} 2m This work`])

    await $.tool.call({ tool: 'mcp__ccd_session_mgmt__set_session_title', session_id: 'self', title: `${PHONE} ${PENGUIN} That work` })
    await clock.advance(5_000)
    expect(renamed.at(-1)).toBe(`${PENGUIN} ${FIRE} 2m That work`)
  })

test('starts each title with a red apple on macOS', async ($, on) => {
  const APPLE = '\u{1F34E}'
  let title = `${APPLE} ${ICE} This work`
  const renamed: string[] = []
  const clock = mock.clock(on, { now: NOW })
  on('session.id', () => ({ value: 'abc' }))
  on('session.info', () => ({ value: { platform: 'macos' } as never }))
  on('env.get', ($, e) => ({ value: e.name === 'HOME' ? '/me' : undefined }))
  on('process.run', ($, e) => {
    if (e.argv[1] === '--next') return ran(`${titleRow(0, title, 'own', 'own')}\n`)
    if (e.argv[1] === '--status') return ran(`${NOW / 1000 + 125}\n0\n`)
    return ran('')
  })
  on('ui.status', () => ({ value: undefined }))
  on('fs.read', ($, e) => {
    if (e.path === record('own')) return { value: JSON.stringify({ title, titleSource: 'tool' }) }
    return { deny: 'missing' }
  })
  on('mcp.call', ($, e) => {
    if (e.tool === 'get_usage') return { value: { content: [], isError: true } }
    title = (e.args as { title: string }).title
    renamed.push(title)
    return { value: { content: [], isError: false } }
  })
  on('session.start', () => ({ cwd: '/' }))

  await $.session.start(START)
  await clock.advance(1)
  expect(renamed).toEqual([`${APPLE} ${FIRE} 2m This work`])
})

// A session Remote Control started: its title lives on the server alone.
const RENAME = 'mcp__claude-code-remote__set_session_title'

const noFiles = (on: Parameters<TestBody>[1]) => {
  on('fs.write', () => ({ value: undefined }))
  on('fs.list', () => ({ value: [] }))
  on('fs.read', () => ({ deny: 'missing' }))
}

type RemoteOptions = {
  coldAt: () => number | undefined
  isDown?: () => boolean
  answer?: () => Promise<void> | void
  listing?: () => Promise<void> | void
}

// `answer` runs between the server's reading of a title and its answer.
const remote = (on: Parameters<TestBody>[1], first: string | undefined, options: RemoteOptions) => {
  const server = { title: first, reads: 0, set: [] as string[] }
  on('session.id', () => ({ value: 'abc' }))
  on('process.run', async ($, e) => {
    if (e.argv[1] !== '--status') {
      await options.listing?.()
      return ran('')
    }
    const coldAt = options.coldAt()
    return coldAt === undefined ? BUSY : ran(`${coldAt / 1000}\n0\n`)
  })
  on('ui.status', () => ({ value: undefined }))
  on('fs.stat', () => ({ value: { kind: 'file', size: 4, mtimeMs: NOW - 600_000, isLink: false } }))
  on('mcp.call', async ($, e) => {
    if (e.tool === 'get_usage') return { value: { content: [], isError: true } }
    expect(e.server).toBe('claude-code-remote')
    if (e.tool === 'get_session') {
      server.reads++
      const ccr = { id: 'session_1', title: server.title }
      await options.answer?.()
      return { value: { content: [{ type: 'text', text: JSON.stringify({ ccr }) }], isError: false } }
    }
    expect(e.tool).toBe('set_session_title')
    const { session_id, title } = e.args as { session_id: string; title: string }
    expect(session_id).toBe('session_1')
    server.set.push(title)
    if (options.isDown?.()) return { value: { content: [], isError: true } }
    server.title = title
    return { value: { content: [], isError: false } }
  })
  on('session.start', () => ({ cwd: '/' }))
  on('turn.start', ($, e) => ({ turnId: e.turnId }))
  on('turn.complete', () => ({ text: '' }))

  return server
}

// A rename Claude makes, once it is allowed to run.
const renames = (on: Parameters<TestBody>[1], server: { title: string | undefined }) =>
  on('tool.run', { tool: new RegExp(`^${RENAME}$`) }, ($, e) => {
    server.title = (e as unknown as { title: string }).title
    return { result: {} } as never
  })

test('puts a phone and its fire, alarm or ice before the title of a session Remote Control started', async ($, on) => {
  const clock = mock.clock(on, { now: NOW })
  mock.env(on, { CLAUDE_CODE_ENVIRONMENT_KIND: 'bridge' })
  const server = remote(on, 'Food portions', { coldAt: () => NOW + 5 * 60_000 })
  noFiles(on)

  await $.session.start(START)
  await clock.advance(29_999)
  expect(server.set).toEqual([])

  await clock.advance(1)
  expect(server.title).toBe(`${PHONE} ${FIRE} 4m Food portions`)

  // A name given on the phone stays, and the mark joins it.
  server.title = 'Curry portions'
  await clock.advance(60_000)
  expect(server.title).toBe(`${PHONE} ${FIRE} 3m Curry portions`)
  // Once a minute, and not on each tick.
  expect(server.set).toHaveLength(2)

  await clock.advance(150_001)
  expect(server.title).toBe(`${PHONE} ${ALARM} <1m Curry portions`)
  await clock.advance(60_000)
  expect(server.title).toBe(`${PHONE} ${ICE} Curry portions`)

  // Nothing is asked of the server while it stays cold.
  const { reads } = server
  await clock.advance(60 * 60_000)
  expect(server.reads).toBe(reads)

  // A turn warms it again.
  await $.turn.start({ text: 'go', turnId: 't1' })
  await clock.advance(1)
  expect(server.title).toBe(`${PHONE} ${FIRE} Curry portions`)
})

for (const [platform, icon] of [
  ['linux', '\u{1F427}'],
  ['macos', '\u{1F34E}'],
])
  test(`puts the machine between the phone and the fire of a session Remote Control started on ${platform}`, async ($, on) => {
    const clock = mock.clock(on, { now: NOW })
    mock.env(on, { CLAUDE_CODE_ENVIRONMENT_KIND: 'bridge' })
    // The mark an older version of the mod left goes.
    const server = remote(on, `${PHONE} ${FIRE} 42m Food portions`, { coldAt: () => NOW + 5 * 60_000 })
    on('session.info', () => ({ value: { platform } as never }))
    noFiles(on)

    await $.session.start(START)
    await clock.advance(30_000)
    expect(server.title).toBe(`${PHONE} ${icon} ${FIRE} 4m Food portions`)
    await clock.advance(60_000)
    expect(server.title).toBe(`${PHONE} ${icon} ${FIRE} 3m Food portions`)

    // A phone and a machine with no state after them are the title's own.
    server.title = `${PHONE} ${icon} app icons`
    await clock.advance(60_000)
    expect(server.title).toBe(`${PHONE} ${icon} ${FIRE} 2m ${PHONE} ${icon} app icons`)
    await clock.advance(60_000)
    expect(server.title).toBe(`${PHONE} ${icon} ${FIRE} 1m ${PHONE} ${icon} app icons`)

    await clock.advance(3 * 60_000)
    expect(server.title).toBe(`${PHONE} ${icon} ${ICE} ${PHONE} ${icon} app icons`)
  })

test('reads the title of a session Remote Control started once a minute while a long turn keeps its mark', async ($, on) => {
  const clock = mock.clock(on, { now: NOW })
  mock.env(on, { CLAUDE_CODE_ENVIRONMENT_KIND: 'bridge' })
  const server = remote(on, undefined, { coldAt: () => clock.now() + 3_599_000 })
  noFiles(on)

  await $.session.start(START)
  await $.turn.start({ text: 'go', turnId: 't1' })
  await clock.advance(60_000)
  expect(server.set).toEqual([])

  server.title = 'Food portions'
  await clock.advance(30_000)
  expect(server.title).toBe(`${PHONE} ${FIRE} 59m Food portions`)

  const { reads } = server
  await clock.advance(5 * 60_000)
  expect(server.reads).toBe(reads + 5)
  expect(server.set).toHaveLength(1)

  server.title = 'Curry portions'
  await clock.advance(60_000)
  expect(server.title).toBe(`${PHONE} ${FIRE} 59m Curry portions`)
})

test('puts the mark back after a rename Claude makes in a session Remote Control started', async ($, on) => {
  const clock = mock.clock(on, { now: NOW })
  mock.env(on, { CLAUDE_CODE_ENVIRONMENT_KIND: 'bridge' })
  const server = remote(on, 'Food portions', { coldAt: () => NOW + 30 * 60_000 })
  noFiles(on)
  renames(on, server)

  await $.session.start(START)
  await clock.advance(30_000)
  expect(server.title).toBe(`${PHONE} ${FIRE} 29m Food portions`)

  await $.tool.call({ tool: RENAME, session_id: 'session_1', title: 'Curry' } as never)
  await clock.advance(1)
  expect(server.title).toBe(`${PHONE} ${FIRE} 29m Curry`)
})

test('keeps the name Claude gives while the server is slow to answer with the old one', async ($, on) => {
  const clock = mock.clock(on, { now: NOW })
  mock.env(on, { CLAUDE_CODE_ENVIRONMENT_KIND: 'bridge' })
  let release: (() => void) | undefined
  let isSlow = true
  const server = remote(on, 'Food portions', {
    coldAt: () => NOW + 30 * 60_000,
    answer: () => (isSlow ? new Promise<void>(resolve => (release = resolve)) : undefined),
  })
  noFiles(on)
  renames(on, server)

  await $.session.start(START)
  await clock.advance(30_000)
  expect(server.reads).toBe(1)

  isSlow = false
  const renamed = $.tool.call({ tool: RENAME, session_id: 'session_1', title: 'Curry' } as never)
  await clock.advance(4_999)
  expect(server.title).toBe('Food portions')
  await clock.advance(1)
  await renamed
  await clock.advance(1)
  expect(server.title).toBe(`${PHONE} ${FIRE} 29m Curry`)

  release?.()
  await clock.advance(5 * 60_000)
  expect(server.title).toBe(`${PHONE} ${FIRE} 24m Curry`)
})

test('puts the first mark while a rename of Claude waits for a permission', async ($, on) => {
  const clock = mock.clock(on, { now: NOW })
  mock.env(on, { CLAUDE_CODE_ENVIRONMENT_KIND: 'bridge' })
  const server = remote(on, 'Food portions', { coldAt: () => NOW + 30 * 60_000 })
  noFiles(on)
  let allow = () => {}
  const allowed = new Promise<void>(resolve => (allow = resolve))
  on('tool.check', async () => {
    await allowed
    return { decision: 'allow' } as never
  })
  renames(on, server)

  await $.session.start(START)
  await clock.advance(29_000)
  const renamed = $.tool.call({ tool: RENAME, session_id: 'session_1', title: 'Curry' } as never)
  await clock.advance(2_000)
  expect(server.title).toBe(`${PHONE} ${FIRE} 29m Food portions`)
  allow()
  await renamed
  await clock.advance(1)
  expect(server.title).toBe(`${PHONE} ${FIRE} 29m Curry`)
})

test('asks a server that fails again after one, two, four, eight and then ten minutes, or at the next turn', async ($, on) => {
  const clock = mock.clock(on, { now: NOW })
  mock.env(on, { CLAUDE_CODE_ENVIRONMENT_KIND: 'bridge' })
  let isDown = true
  const server = remote(on, 'Food portions', { coldAt: () => NOW + 60 * 60_000, isDown: () => isDown })
  noFiles(on)

  await $.session.start(START)
  await clock.advance(30_000)
  expect(server.set).toHaveLength(1)
  for (const minutes of [1, 2, 4, 8, 10, 10]) {
    const { length } = server.set
    await clock.advance(minutes * 60_000 - 15_000)
    expect(server.set).toHaveLength(length)
    await clock.advance(15_000)
    expect(server.set).toHaveLength(length + 1)
  }

  isDown = false
  await $.turn.start({ text: 'go', turnId: 't1' })
  await clock.advance(1)
  expect(server.title).toBe(`${PHONE} ${FIRE} 24m Food portions`)
})

test('asks seldom for the title of a cold session that has none', async ($, on) => {
  const clock = mock.clock(on, { now: NOW })
  mock.env(on, { CLAUDE_CODE_ENVIRONMENT_KIND: 'bridge' })
  const server = remote(on, undefined, { coldAt: () => NOW })
  noFiles(on)

  await $.session.start(START)
  await clock.advance(60 * 60_000)
  expect(server.reads).toBeGreaterThan(1)
  expect(server.reads).toBeLessThan(11)
  expect(server.set).toEqual([])
})

test('calls a reloaded session Remote Control started cold on no refused read', async ($, on) => {
  const clock = mock.clock(on, { now: NOW })
  mock.env(on, { CLAUDE_CODE_ENVIRONMENT_KIND: 'bridge' })
  let coldAt: number | undefined
  const server = remote(on, `${PHONE} ${FIRE} 30m Food portions`, { coldAt: () => coldAt })
  noFiles(on)
  on('state.get', () => ({ value: { value: NOW - 600_000, version: 1 } }))

  await $.session.start(START)
  await clock.advance(45_000)
  expect(server.set).toEqual([])

  coldAt = NOW + 30 * 60_000
  await clock.advance(15_000)
  expect(server.title).toBe(`${PHONE} ${FIRE} 29m Food portions`)
})

test('calls a reloaded session Remote Control started cold on no list that still goes', async ($, on) => {
  const clock = mock.clock(on, { now: NOW })
  mock.env(on, { CLAUDE_CODE_ENVIRONMENT_KIND: 'bridge' })
  let finish = () => {}
  const listed = new Promise<void>(resolve => (finish = resolve))
  const server = remote(on, `${PHONE} ${FIRE} 30m Food portions`, { coldAt: () => NOW + 30 * 60_000, listing: () => listed })
  noFiles(on)
  on('state.get', () => ({ value: { value: NOW - 600_000, version: 1 } }))

  const started = $.session.start(START)
  await clock.advance(20_000)
  await started
  expect(server.set).toEqual([])

  finish()
  await clock.advance(15_000)
  expect(server.title).toBe(`${PHONE} ${FIRE} 29m Food portions`)
  expect(server.set).toHaveLength(1)
})

test('asks no server for the title of a session started another way', async ($, on) => {
  const clock = mock.clock(on, { now: NOW })
  mock.env(on, { CLAUDE_CODE_ENVIRONMENT_KIND: 'cloud' })
  const server = remote(on, 'Food portions', { coldAt: () => NOW + 30 * 60_000 })
  noFiles(on)

  await $.session.start(START)
  await clock.advance(2 * 60_000)
  expect(server.reads).toBe(0)
  expect(server.set).toEqual([])
})

test('puts a gear beside the phone while background work of the session goes on', async ($, on) => {
  const clock = mock.clock(on, { now: NOW })
  mock.env(on, { CLAUDE_CODE_ENVIRONMENT_KIND: 'bridge', CLAUDE_CONFIG_DIR: '/config' })
  const server = remote(on, 'Food portions', { coldAt: () => NOW + 30 * 60_000 })
  const own = '/config/usage-waiting/abc'
  const files = new Map<string, { text: string; at: number }>()
  on('fs.write', ($, e) => {
    files.set(e.path, { text: e.text, at: clock.now() })
    return { value: undefined }
  })
  on('fs.list', ($, e) => {
    const file = files.get(own)
    if (e.path !== '/config/usage-waiting' || !file) return { value: [] }
    return { value: [{ name: 'abc', kind: 'file' as const, size: file.text.length, mtimeMs: file.at, isLink: false }] }
  })
  on('fs.read', () => ({ deny: 'missing' }))

  await $.session.start(START)
  await $.turn.start({ text: 'go', turnId: 't1' })
  files.set(own, { text: '1\n', at: clock.now() })
  await $.turn.complete(TURN)
  await clock.advance(30_000)
  expect(server.title).toBe(`${PHONE} ${GEAR} Food portions`)

  await $.turn.start({ text: 'go', turnId: 't2' })
  await $.turn.complete({ ...TURN, turnId: 't2' })
  await clock.advance(15_000)
  expect(server.title).toBe(`${PHONE} ${FIRE} 29m Food portions`)
})

test('puts a gear beside the phone while a job the session queued is in the queue', async ($, on) => {
  const clock = mock.clock(on, { now: NOW })
  mock.env(on, { CLAUDE_CODE_ENVIRONMENT_KIND: 'bridge', CLAUDE_CONFIG_DIR: '/config' })
  const server = remote(on, 'Food portions', { coldAt: () => NOW + 30 * 60_000 })
  const dir = '/config/usage-queued'
  on('fs.write', () => ({ value: undefined }))
  on('fs.list', ($, e) => {
    if (e.path !== dir) return { value: [] }
    return { value: [{ name: 'abc.1-train', kind: 'file' as const, size: 20, mtimeMs: NOW, isLink: false }] }
  })
  on('fs.exists', () => ({ value: true }))
  on('fs.read', ($, e) => (e.path === `${dir}/abc.1-train` ? { value: '/queue/1-train.job\n' } : { deny: 'missing' }))

  await $.session.start(START)
  await clock.advance(30_000)
  expect(server.title).toBe(`${PHONE} ${GEAR} Food portions`)
})

test('marks a title with a gear while its file under usage-waiting is fresh', async ($, on) => {
  const records = new Map([
    [record('own'), { title: 'This work', titleSource: 'auto' }],
    [record('store'), { title: 'Store status', titleSource: 'tool' }],
  ])
  const renamed: string[] = []
  const dir = '/config/usage-waiting'
  const own = `${dir}/abc`
  // A file an earlier process of this session left.
  const files = new Map([[own, { text: '1\n', at: NOW - 1_000 }]])
  const clock = mock.clock(on, { now: NOW })
  mock.env(on, { CLAUDE_CONFIG_DIR: '/config' })
  on('session.id', () => ({ value: 'abc' }))
  on('process.run', ($, e) => {
    if (e.argv[1] === '--next')
      return ran(
        `${titleRow(0, 'This work', 'own', 'own', 'auto', 'abc')}\n` +
          `${titleRow(NOW + 3_600_000, 'Store status', 'title', 'store', 'tool', 'def')}\n`,
      )
    if (e.argv[1] === '--status') return warmFor(30)
    return ran('')
  })
  on('ui.status', () => ({ value: undefined }))
  on('fs.stat', () => ({ value: { kind: 'file', size: 4, mtimeMs: NOW - 600_000, isLink: false } }))
  on('fs.write', ($, e) => {
    files.set(e.path, { text: e.text, at: clock.now() })
    return { value: undefined }
  })
  on('fs.list', ($, e) => {
    if (e.path === '/config/usage-queued') return { value: [] }
    expect(e.path).toBe(dir)
    const entries = [...files].filter(([path]) => path.startsWith(`${dir}/`))
    return {
      value: entries.map(([path, { text, at }]) => ({
        name: path.slice(dir.length + 1),
        kind: 'file' as const,
        size: text.length,
        mtimeMs: at,
        isLink: false,
      })),
    }
  })
  on('fs.read', ($, e) => {
    const found = records.get(e.path)
    return found ? { value: JSON.stringify(found) } : { deny: 'missing' }
  })
  on('mcp.call', ($, e) => {
    if (e.tool === 'get_usage') return { value: { content: [], isError: true } }
    const { session_id: id, title } = e.args as { session_id: string; title: string }
    renamed.push(`${id}: ${title}`)
    const path = `/me/sessions/org/account/${id}.json`
    records.set(path, { ...records.get(path)!, title, titleSource: 'tool' })
    return { value: { content: [], isError: false } }
  })
  on('session.start', () => ({ cwd: '/' }))
  on('turn.start', ($, e) => ({ turnId: e.turnId }))
  on('turn.complete', () => ({ text: '' }))

  // The Stop hook writes the file when a run is left in flight.
  const turn = async (turnId: string, isRunLeft: boolean) => {
    await $.turn.start({ text: 'go', turnId })
    if (isRunLeft) files.set(own, { text: `${NOW / 1000}\n`, at: clock.now() })
    await $.turn.complete({ ...TURN, turnId })
    await clock.advance(1)
  }

  const titles = () => ['own', 'store'].map(id => records.get(record(id))?.title)

  await $.session.start(START)
  await clock.advance(1)
  expect(renamed).toEqual([`local_own: ${FIRE} 30m This work`, `local_store: ${FIRE} 60m Store status`])

  await turn('t1', true)
  expect(titles()).toEqual([`${GEAR} This work`, `${FIRE} 59m Store status`])

  // Kept fresh on each tick, and the other session's file read on each pass.
  files.set(`${dir}/def`, { text: '1\n', at: clock.now() })
  await clock.advance(15_000)
  expect(files.get(own)?.at).toBe(NOW + 15_000)
  expect(titles()).toEqual([`${GEAR} This work`, `${GEAR} Store status`])

  // Its file goes stale once its process ends.
  await clock.advance(60_000)
  expect(titles()).toEqual([`${GEAR} This work`, `${FIRE} 58m Store status`])

  // The wake-up turn ends with nothing in flight.
  await turn('t2', false)
  await clock.advance(30_000)
  expect(titles()).toEqual([`${FIRE} 28m This work`, `${FIRE} 58m Store status`])
  expect(files.get(own)?.text).toBe('')
})

test('keeps the gear through a reload that lands after the Stop hook wrote its file', async ($, on) => {
  const records = new Map([[record('own'), { title: 'This work', titleSource: 'auto' }]])
  const renamed: string[] = []
  const dir = '/config/usage-waiting'
  const own = `${dir}/abc`
  // The process started ten minutes ago, and its turn ended a second ago.
  const files = new Map([[own, { text: '1\n', at: NOW - 1_000 }]])
  const clock = mock.clock(on, { now: NOW })
  mock.env(on, { CLAUDE_CONFIG_DIR: '/config' })
  on('session.id', () => ({ value: 'abc' }))
  on('state.get', () => ({ value: { value: NOW - 600_000, version: 1 } }))
  on('process.run', ($, e) => {
    if (e.argv[1] === '--next') return ran(`${titleRow(0, 'This work', 'own', 'own', 'auto', 'abc')}\n`)
    if (e.argv[1] === '--status') return warmFor(30)
    return ran('')
  })
  on('ui.status', () => ({ value: undefined }))
  on('fs.stat', () => ({ value: { kind: 'file', size: 4, mtimeMs: NOW - 600_000, isLink: false } }))
  on('fs.write', ($, e) => {
    files.set(e.path, { text: e.text, at: clock.now() })
    return { value: undefined }
  })
  on('fs.list', ($, e) => {
    if (e.path === '/config/usage-queued') return { value: [] }
    const entries = [...files].filter(([path]) => path.startsWith(`${dir}/`))
    return {
      value: entries.map(([path, { text, at }]) => ({
        name: path.slice(dir.length + 1),
        kind: 'file' as const,
        size: text.length,
        mtimeMs: at,
        isLink: false,
      })),
    }
  })
  on('fs.read', ($, e) => {
    const found = records.get(e.path)
    return found ? { value: JSON.stringify(found) } : { deny: 'missing' }
  })
  on('mcp.call', ($, e) => {
    if (e.tool === 'get_usage') return { value: { content: [], isError: true } }
    const { session_id: id, title } = e.args as { session_id: string; title: string }
    renamed.push(`${id}: ${title}`)
    const path = `/me/sessions/org/account/${id}.json`
    records.set(path, { ...records.get(path)!, title, titleSource: 'tool' })
    return { value: { content: [], isError: false } }
  })
  on('session.start', () => ({ cwd: '/' }))

  await $.session.start(START)
  await clock.advance(1)
  expect(renamed).toEqual([`local_own: ${GEAR} This work`])

  await clock.advance(15_000)
  expect(files.get(own)?.at).toBe(NOW + 15_000)
  expect(records.get(record('own'))?.title).toBe(`${GEAR} This work`)
})

test('marks a title with a gear while a job its session queued is in the queue', async ($, on) => {
  const records = new Map([
    [record('own'), { title: 'This work', titleSource: 'auto' }],
    [record('store'), { title: 'Store status', titleSource: 'tool' }],
  ])
  const dir = '/config/usage-queued'
  const jobs = new Set(['/queue/1-train.job', '/queue/2-score.job'])
  const markers = new Map([
    [`${dir}/abc.1-train`, '/queue/1-train.job\n'],
    [`${dir}/def.2-score`, '/queue/2-score.job\n'],
  ])
  const clock = mock.clock(on, { now: NOW })
  mock.env(on, { CLAUDE_CONFIG_DIR: '/config' })
  on('session.id', () => ({ value: 'abc' }))
  on('process.run', ($, e) => {
    if (e.argv[1] === '--next')
      return ran(
        `${titleRow(0, 'This work', 'own', 'own', 'auto', 'abc')}\n` +
          `${titleRow(NOW + 3_600_000, 'Store status', 'title', 'store', 'tool', 'def')}\n`,
      )
    if (e.argv[1] === '--status') return warmFor(30)
    return ran('')
  })
  on('ui.status', () => ({ value: undefined }))
  on('fs.stat', () => ({ value: { kind: 'file', size: 4, mtimeMs: NOW - 600_000, isLink: false } }))
  on('fs.write', ($, e) => {
    if (markers.has(e.path)) markers.set(e.path, e.text)
    return { value: undefined }
  })
  on('fs.list', ($, e) => {
    if (e.path !== dir) return { value: [] }
    return {
      value: [...markers].map(([path, text]) => ({
        name: path.slice(dir.length + 1),
        kind: 'file' as const,
        size: text.length,
        mtimeMs: NOW,
        isLink: false,
      })),
    }
  })
  on('fs.exists', ($, e) => ({ value: jobs.has(e.path) }))
  on('fs.read', ($, e) => {
    const marker = markers.get(e.path)
    if (marker !== undefined) return { value: marker }
    const found = records.get(e.path)
    return found ? { value: JSON.stringify(found) } : { deny: 'missing' }
  })
  on('mcp.call', ($, e) => {
    if (e.tool === 'get_usage') return { value: { content: [], isError: true } }
    const { session_id: id, title } = e.args as { session_id: string; title: string }
    const path = `/me/sessions/org/account/${id}.json`
    records.set(path, { ...records.get(path)!, title, titleSource: 'tool' })
    return { value: { content: [], isError: false } }
  })
  on('session.start', () => ({ cwd: '/' }))
  on('turn.start', ($, e) => ({ turnId: e.turnId }))
  on('turn.complete', () => ({ text: '' }))

  const titles = () => ['own', 'store'].map(id => records.get(record(id))?.title)

  await $.session.start(START)
  await clock.advance(1)
  expect(titles()).toEqual([`${GEAR} This work`, `${GEAR} Store status`])

  // A turn of its own keeps the cache warm meanwhile.
  await $.turn.start({ text: 'go', turnId: 't1' })
  await clock.advance(1)
  expect(titles()).toEqual([`${FIRE} 29m This work`, `${GEAR} Store status`])
  await $.turn.complete({ ...TURN, turnId: 't1' })
  await clock.advance(1)
  expect(titles()).toEqual([`${GEAR} This work`, `${GEAR} Store status`])

  // The queue moves a finished job away, and its file is emptied.
  jobs.delete('/queue/2-score.job')
  await clock.advance(15_000)
  expect(titles()).toEqual([`${GEAR} This work`, `${FIRE} 59m Store status`])
  expect(markers.get(`${dir}/def.2-score`)).toBe('')
})

test('tries a rename the app declines again ten minutes later', async ($, on) => {
  let calls = 0
  const clock = mock.clock(on, { now: NOW })
  on('session.id', () => ({ value: 'abc' }))
  on('process.run', ($, e) => {
    if (e.argv[1] === '--titles') return ran(`${titleRow(0, 'Old work', 'title', 'old')}\n`)
    if (e.argv[1] === '--next') return ran('')
    return warmFor(30)
  })
  on('ui.status', () => ({ value: undefined }))
  on('fs.read', () => ({ value: JSON.stringify({ title: 'Old work', titleSource: 'tool' }) }))
  on('mcp.call', () => {
    calls++
    return { value: { content: [], isError: true } }
  })
  on('session.start', () => ({ cwd: '/' }))

  await $.session.start(START)
  await clock.advance(9 * 60_000)
  expect(calls).toBe(1)

  await clock.advance(60_000)
  expect(calls).toBe(2)
})

test('tries a declined rename of its own session again at the next tick', async ($, on) => {
  let calls = 0
  const clock = mock.clock(on, { now: NOW })
  on('session.id', () => ({ value: 'abc' }))
  on('process.run', ($, e) => {
    if (e.argv[1] === '--next') return ran(`${titleRow(0, 'This work', 'own', 'own')}\n`)
    if (e.argv[1] === '--titles') return ran('')
    return warmFor(30)
  })
  on('ui.status', () => ({ value: undefined }))
  on('fs.read', () => ({ value: JSON.stringify({ title: 'This work', titleSource: 'tool' }) }))
  on('mcp.call', () => {
    calls++
    return { value: { content: [], isError: true } }
  })
  on('session.start', () => ({ cwd: '/' }))

  await $.session.start(START)
  await clock.advance(1_000)
  expect(calls).toBe(1)

  await clock.advance(15_000)
  expect(calls).toBe(2)
})

test('marks a title Claude gives another session at once, after a rename of it that the app declined', async ($, on) => {
  const asked: string[] = []
  let isDeclined = true
  let title = 'Old work'
  const clock = mock.clock(on, { now: NOW })
  on('session.id', () => ({ value: 'abc' }))
  on('process.run', ($, e) => {
    if (e.argv[1] === '--index') return ran(`${record('old')}\t\tOld work\n`)
    if (e.argv[1] === '--titles') return ran(`${titleRow(0, 'Old work', 'title', 'old')}\n`)
    if (e.argv[1] === '--next') return ran('')
    return warmFor(30)
  })
  on('ui.status', () => ({ value: undefined }))
  on('fs.read', ($, e) => (e.path === record('old') ? { value: JSON.stringify({ title, titleSource: 'tool' }) } : { deny: 'missing' }))
  on('mcp.call', ($, e) => {
    asked.push(String((e.args as { title: string }).title))
    return { value: { content: [], isError: isDeclined } }
  })
  on('tool.call', { tool: 'mcp__ccd_session_mgmt__set_session_title' }, ($, e) => {
    title = e.title
    return { result: {} }
  })
  on('session.start', () => ({ cwd: '/' }))

  await $.session.start(START)
  await clock.advance(1_000)
  expect(asked).toEqual([`${ICE} Old work`])

  isDeclined = false
  await $.tool.call({ tool: 'mcp__ccd_session_mgmt__set_session_title', session_id: 'local_old', title: 'New work' })
  await clock.advance(1_000)
  expect(asked).toEqual([`${ICE} Old work`, `${ICE} New work`])
})

test('marks its own title at once when Claude renames it after a call that failed as the turn started, and notes why', async ($, on) => {
  const file = '/me/.claude/usage-log/failed-titles.log'
  const files = new Map([[file, 'earlier\n'.repeat(200)]])
  let title = `${FIRE} 30m This work`
  let isFailing = false
  const clock = mock.clock(on, { now: NOW })
  on('session.id', () => ({ value: 'abc' }))
  on('env.get', ($, e) => ({ value: e.name === 'HOME' ? '/me' : undefined }))
  on('process.run', ($, e) => {
    if (e.argv[1] === '--next') return ran(`${titleRow(0, title, 'own', 'own')}\n`)
    if (e.argv[1] === '--titles') return ran('')
    return warmFor(30)
  })
  on('ui.status', () => ({ value: undefined }))
  on('fs.read', ($, e) => {
    const found = e.path === record('own') ? JSON.stringify({ title, titleSource: 'tool' }) : files.get(e.path)
    return found === undefined ? { deny: 'missing' } : { value: found }
  })
  on('fs.write', ($, e) => {
    files.set(e.path, e.text)
    return { value: undefined }
  })
  on('mcp.call', ($, e) => {
    if (isFailing) return { deny: 'no connected\nMCP tool' }
    title = String((e.args as { title: string }).title)
    return { value: { content: [], isError: false } }
  })
  on('tool.call', { tool: 'mcp__ccd_session_mgmt__set_session_title' }, ($, e) => {
    title = e.title
    return { result: {} }
  })
  on('session.start', () => ({ cwd: '/' }))
  on('turn.start', ($, e) => ({ turnId: e.turnId }))

  await $.session.start(START)
  await clock.advance(61_000)
  isFailing = true
  await $.turn.start({ text: 'go', turnId: 't1' })
  await clock.advance(1_000)
  isFailing = false
  await $.tool.call({ tool: 'mcp__ccd_session_mgmt__set_session_title', session_id: 'self', title: 'New work' })
  await clock.advance(1_000)
  expect(title).toMatch(new RegExp(`^${FIRE} \\d+m New work$`, 'u'))

  const noted = files.get(file)?.trimEnd().split('\n') ?? []
  expect(noted).toHaveLength(200)
  expect(noted.at(-1)).toMatch(/^2026-10-20T09:21:\d\dZ local_own not sent: .*no connected MCP tool/)
})

test('doubles the wait while the calls for its own title fail, until a turn starts', async ($, on) => {
  const calls: number[] = []
  const clock = mock.clock(on, { now: NOW })
  on('session.id', () => ({ value: 'abc' }))
  on('process.run', ($, e) => {
    if (e.argv[1] === '--next') return ran(`${titleRow(0, 'This work', 'own', 'own')}\n`)
    if (e.argv[1] === '--titles') return ran('')
    return warmFor(60)
  })
  on('ui.status', () => ({ value: undefined }))
  on('fs.read', () => ({ value: JSON.stringify({ title: 'This work', titleSource: 'tool' }) }))
  on('mcp.call', () => {
    calls.push((clock.now() - NOW) / 1000)
    return { deny: 'not connected' }
  })
  on('session.start', () => ({ cwd: '/' }))
  on('turn.start', ($, e) => ({ turnId: e.turnId }))

  await $.session.start(START)
  await clock.advance(5 * 60_000)
  expect(calls).toEqual([0, 15, 45, 90, 180])

  await $.turn.start({ text: 'go', turnId: 't1' })
  await clock.advance(15_000)
  expect(calls.slice(5)).toEqual([300, 315])
})

test('ends the wait of a title Claude renames while the titles are read again', async ($, on) => {
  let title = 'Old work'
  let isDeclined = true
  let finish = () => {}
  const held = new Promise<void>(resolve => (finish = resolve))
  const clock = mock.clock(on, { now: NOW })
  on('session.id', () => ({ value: 'abc' }))
  on('process.run', ($, e) => {
    if (e.argv[1] === '--index') return ran(`${record('old')}\t\tOld work\n`)
    if (e.argv[1] === '--titles') return ran('')
    if (e.argv[1] === '--next') return ran(`${titleRow(0, 'Old work', 'title', 'old')}\n`)
    return warmFor(30)
  })
  on('ui.status', () => ({ value: undefined }))
  on('fs.read', ($, e) => (e.path === record('old') ? { value: JSON.stringify({ title, titleSource: 'tool' }) } : { deny: 'missing' }))
  on('mcp.call', ($, e) => {
    if (!isDeclined) title = String((e.args as { title: string }).title)
    return { value: { content: [], isError: isDeclined } }
  })
  on('tool.call', { tool: 'mcp__ccd_session_mgmt__set_session_title' }, async ($, e) => {
    await held
    title = e.title
    return { result: {} }
  })
  on('session.start', () => ({ cwd: '/' }))

  await $.session.start(START)
  await clock.advance(1_000)
  isDeclined = false
  const renaming = $.tool.call({ tool: 'mcp__ccd_session_mgmt__set_session_title', session_id: 'local_old', title: 'New work' })
  await clock.advance(75_000)
  finish()
  await renaming
  await clock.advance(1_000)
  expect(title).toBe(`${ICE} New work`)
})

test('lets a rename Claude makes through as written, then adds the mark with its own', async ($, on) => {
  const asked: string[] = []
  const records = new Map([
    [record('own'), { title: `${FIRE} 30m This work`, titleSource: 'tool' }],
    [record('old'), { title: `${ICE} Old work`, titleSource: 'tool' }],
  ])
  mock.clock(on, { now: NOW })
  on('session.id', () => ({ value: 'abc' }))
  on('process.run', ($, e) => {
    if (e.argv[1] === '--next')
      return ran(
        `${titleRow(0, `${FIRE} 30m This work`, 'own', 'own')}\n` +
          `${titleRow(NOW - 60_000, `${ICE} Old work`, 'title', 'old')}\n`,
      )
    if (e.argv[1] === '--titles') return ran('')
    return warmFor(30)
  })
  on('ui.status', () => ({ value: undefined }))
  on('fs.read', ($, e) => {
    const found = records.get(e.path)
    return found ? { value: JSON.stringify(found) } : { deny: 'missing' }
  })
  on('mcp.call', ($, e) => {
    const { session_id, title } = e.args as { session_id: string; title: string }
    asked.push(`mod ${session_id}: ${title}`)
    return { value: { content: [], isError: false } }
  })
  on('tool.call', { tool: 'mcp__ccd_session_mgmt__set_session_title' }, ($, e) => {
    asked.push(`${e.session_id}: ${e.title}`)
    records.set(record(e.session_id === 'self' ? 'own' : e.session_id.slice('local_'.length)), { title: e.title, titleSource: 'tool' })
    return { result: {} }
  })
  on('session.start', () => ({ cwd: '/' }))
  on('turn.start', ($, e) => ({ turnId: e.turnId }))

  const rename = async (session_id: string, title: string) => {
    await $.tool.call({ tool: 'mcp__ccd_session_mgmt__set_session_title', session_id, title })
    await new Promise(resolve => setTimeout(resolve, 20))
  }

  await $.session.start(START)
  await $.turn.start({ text: 'go', turnId: 't1' })
  await rename('self', `${FIRE} 3m Mod titles`)
  await rename('local_old', 'Older work')
  await rename('local_other', 'Other')

  expect(asked).toEqual([
    `self: ${FIRE} 3m Mod titles`,
    `mod local_own: ${FIRE} 30m Mod titles`,
    'local_old: Older work',
    `mod local_old: ${ICE} Older work`,
    'local_other: Other',
  ])
})

test('puts back a title Claude gave when another session writes the one it replaced', async ($, on) => {
  const records = new Map([[record('own'), { title: `${FIRE} 30m This work`, titleSource: 'tool' }]])
  const own = () => records.get(record('own'))!.title
  const clock = mock.clock(on, { now: NOW })
  on('session.id', () => ({ value: 'abc' }))
  on('process.run', ($, e) => {
    if (e.argv[1] === '--next') return ran(`${titleRow(0, own(), 'own', 'own')}\n`)
    if (e.argv[1] === '--titles') return ran('')
    return warmFor(30)
  })
  on('ui.status', () => ({ value: undefined }))
  on('fs.read', ($, e) => {
    const found = records.get(e.path)
    return found ? { value: JSON.stringify(found) } : { deny: 'missing' }
  })
  const write = (title: string) => records.set(record('own'), { title, titleSource: 'tool' })
  on('mcp.call', ($, e) => {
    write((e.args as { title: string }).title)
    return { value: { content: [], isError: false } }
  })
  on('tool.call', { tool: 'mcp__ccd_session_mgmt__set_session_title' }, ($, e) => {
    write(e.title)
    return { result: {} }
  })
  on('session.start', () => ({ cwd: '/' }))
  on('turn.start', ($, e) => ({ turnId: e.turnId }))
  on('turn.complete', () => ({ text: '' }))

  await $.session.start(START)
  await $.turn.start({ text: 'go', turnId: 't1' })
  await $.tool.call({ tool: 'mcp__ccd_session_mgmt__set_session_title', session_id: 'self', title: 'New work' })
  await $.turn.complete(TURN)
  expect(own()).toBe(`${FIRE} 30m New work`)

  write(`${FIRE} 30m This work`)
  await clock.advance(60_000)
  expect(own()).toBe(`${FIRE} 29m New work`)

  // A later rename from elsewhere stays.
  write(`${FIRE} 29m Other work`)
  await clock.advance(60_000)
  expect(own()).toBe(`${FIRE} 28m Other work`)
})

test('refuses a title longer than the sidebar shows, the emoji, minutes and hours not counted', async ($, on) => {
  const asked: string[] = []
  let width: number | undefined = 287
  on('env.get', ($, e) => ({ value: e.name === 'HOME' ? '/me' : undefined }))
  on('fs.read', ($, e) =>
    e.path === '/me/.config/Claude/config.json' && width !== undefined
      ? { value: JSON.stringify({ bootFrameLayout: { sidebarWidth: width } }) }
      : { deny: 'missing' },
  )
  on('tool.call', { tool: 'mcp__ccd_session_mgmt__set_session_title' }, ($, e) => {
    asked.push(e.title)
    return { result: {} }
  })

  const rename = (title: string) =>
    $.tool.call({ tool: 'mcp__ccd_session_mgmt__set_session_title', session_id: 'local_other', title })

  expect((await rename('IS 291 PR 294, säännöt')).deny).toBe(
    'The title is 22 characters. Keep it within 21, the emoji, minutes and hours not counted.',
  )
  expect((await rename(`${FIRE} 12m IS 291 PR 294 säännöt`)).deny).toBeUndefined()
  expect((await rename(`${ALARM} <1m IS 291 PR 294 säännöt`)).deny).toBeUndefined()
  expect((await rename(`${ICE} 1035h IS 291 PR 294 säännöt`)).deny).toBeUndefined()
  expect(asked).toEqual([
    `${FIRE} 12m IS 291 PR 294 säännöt`,
    `${ALARM} <1m IS 291 PR 294 säännöt`,
    `${ICE} 1035h IS 291 PR 294 säännöt`,
  ])

  // The widest sidebar holds more than the other machine's, which lists the
  // session too.
  width = 420
  expect((await rename('a'.repeat(27))).deny).toBe(
    'The title is 27 characters. Keep it within 26, the emoji, minutes and hours not counted.',
  )
  expect((await rename('a'.repeat(26))).deny).toBeUndefined()

  // The narrowest sidebar, and a machine whose app keeps no width, hold 16.
  width = 216
  expect((await rename('Pizza ja säännöt!')).deny).toBe(
    'The title is 17 characters. Keep it within 16, the emoji, minutes and hours not counted.',
  )
  width = undefined
  expect((await rename('Pizza ja säännöt!')).deny).toBe(
    'The title is 17 characters. Keep it within 16, the emoji, minutes and hours not counted.',
  )
  expect((await rename('Pizza ja sääntöä')).deny).toBeUndefined()
})

test('refuses a session start whose title is longer than the sidebar shows', async ($, on) => {
  const started: string[] = []
  on('env.get', ($, e) => ({ value: e.name === 'HOME' ? '/me' : undefined }))
  on('fs.read', ($, e) =>
    e.path === '/me/.config/Claude/config.json'
      ? { value: JSON.stringify({ bootFrameLayout: { sidebarWidth: 420 } }) }
      : { deny: 'missing' },
  )
  for (const tool of ['mcp__ccd_session__start_session', 'mcp__ccd_session__hand_off_to_session'])
    on('tool.call', { tool }, ($, e) => {
      started.push(String(e.title))
      return { result: {} }
    })

  const start = (tool: string, title?: string) => $.tool.call({ tool, initiation: 'user_asked', title })

  expect((await start('mcp__ccd_session__start_session', 'IS 293 Asetukset: Laitteet-etusivu ja työpöytäversio')).deny).toBe(
    'The title is 52 characters. Keep it within 26, the emoji, minutes and hours not counted.',
  )
  expect((await start('mcp__ccd_session__hand_off_to_session', 'a'.repeat(27))).deny).toBe(
    'The title is 27 characters. Keep it within 26, the emoji, minutes and hours not counted.',
  )
  expect((await start('mcp__ccd_session__start_session', 'IS 293 Laitteet-etusivu')).deny).toBeUndefined()
  expect((await start('mcp__ccd_session__start_session')).deny).toBeUndefined()
  expect(started).toEqual(['IS 293 Laitteet-etusivu', 'undefined'])
})

test('names the longest title the sidebar shows in each tool that takes one', async ($, on) => {
  on('env.get', ($, e) => ({ value: e.name === 'HOME' ? '/me' : undefined }))
  on('fs.read', ($, e) =>
    e.path === '/me/Library/Application Support/Claude/config.json'
      ? { value: JSON.stringify({ bootFrameLayout: { sidebarWidth: 315 } }) }
      : { deny: 'missing' },
  )
  on('tool.describe', ($, e) => ({ description: e.description }))
  const provider = { plugin: 'engine', tier: 'core' } as const
  const describe = (tool: string) => $.tool.describe({ tool, description: 'Does a thing.', provider })

  for (const tool of ['mcp__ccd_session_mgmt__set_session_title', 'mcp__ccd_session__start_session', 'mcp__ccd_session__hand_off_to_session'])
    expect((await describe(tool)).description).toBe(
      'Does a thing.\n\nA session title on this machine holds at most 25 characters, the emoji, minutes and hours not counted.',
    )
  expect((await describe('Bash')).description).toBe('Does a thing.')
})

test('refuses a title that another session title holds, or that holds one', async ($, on) => {
  const asked: string[] = []
  mock.clock(on, { now: NOW })
  on('session.id', () => ({ value: 'abc' }))
  on('process.run', ($, e) => {
    if (e.argv[1] === '--index')
      return ran(
        [
          indexRow('own', [`${FIRE} This work`]),
          indexRow('pizza', [`${FIRE} Mentoripizza`, 'Mentoripizza ja retry-sääntö']),
          indexRow('store', [`${ICE} 14h Store status`]),
        ].join('\n'),
      )
    if (e.argv[1] === '--next') return ran(`${titleRow(0, `${FIRE} This work`, 'own', 'own')}\n`)
    if (e.argv[1] === '--titles') return ran('')
    return warmFor(30)
  })
  on('ui.status', () => ({ value: undefined }))
  on('tool.call', { tool: 'mcp__ccd_session_mgmt__set_session_title' }, ($, e) => {
    asked.push(`${e.session_id}: ${e.title}`)
    return { result: {} }
  })
  on('session.start', () => ({ cwd: '/' }))

  const rename = (session_id: string, title: string) =>
    $.tool.call({ tool: 'mcp__ccd_session_mgmt__set_session_title', session_id, title })

  await $.session.start(START)
  expect((await rename('self', 'Retry sääntö')).deny).toBe(
    'Another session was titled "Mentoripizza ja retry-sääntö", which holds every word of this title, so Cmd+K would list both for it. Pick a word it lacks.',
  )
  expect((await rename('self', 'Store')).deny).toBe(
    'Another session is titled "Store status", which holds every word of this title, so Cmd+K would list both for it. Pick a word it lacks.',
  )
  expect((await rename('self', 'Store status fix')).deny).toBe(
    'This title holds every word of another session\'s title, "Store status", so Cmd+K would list both for that one. Pick other words.',
  )
  expect((await rename('self', 'Retry rule')).deny).toBeUndefined()
  expect((await rename('self', 'This work, part')).deny).toBeUndefined()
  expect((await rename('local_store', 'Store status 2')).deny).toBeUndefined()
  expect(asked).toEqual(['self: Retry rule', 'self: This work, part', 'local_store: Store status 2'])
})

const layoutOf = (isOnScreen: boolean, panes: string[] = []) => ({
  value: {
    content: [{ type: 'text', text: JSON.stringify({ views: isOnScreen ? [{ placement: 'primary' }] : [], open_panes: panes }) }],
    isError: false,
  },
})

test('shows the tasks pane each time a window starts showing the session', async ($, on) => {
  const clock = mock.clock(on, { now: NOW })
  let isOnScreen = false
  const shown: unknown[] = []
  on('mcp.call', ($, e) => {
    if (e.tool !== 'show_pane') return layoutOf(isOnScreen)
    shown.push(e.args.pane)
    return { value: { content: [], isError: false } }
  })
  on('tool.call', { tool: 'mcp__ccd_view__show_pane' }, () => ({ result: {} }))
  on('tool.call', { tool: 'mcp__ccd_view__close_pane' }, () => ({ result: {} }))
  const reopen = async () => {
    isOnScreen = false
    await clock.advance(5_000)
    isOnScreen = true
    await clock.advance(5_000)
    await clock.advance(5_000)
  }

  await $.tool.call({ tool: 'mcp__ccd_view__show_pane', pane: 'tasks' })
  await clock.advance(5_000)
  expect(shown).toEqual([])

  await reopen()
  expect(shown).toEqual(['tasks'])
  await reopen()
  expect(shown).toEqual(['tasks', 'tasks'])

  await $.tool.call({ tool: 'mcp__ccd_view__close_pane', pane: 'tasks' })
  await reopen()
  expect(shown).toEqual(['tasks', 'tasks'])
})

test('leaves the tasks pane alone while it is open or another pane was asked for', async ($, on) => {
  const clock = mock.clock(on, { now: NOW })
  let isOnScreen = false
  const shown: unknown[] = []
  on('mcp.call', ($, e) => {
    if (e.tool !== 'show_pane') return layoutOf(isOnScreen, ['tasks'])
    shown.push(e.args.pane)
    return { value: { content: [], isError: false } }
  })
  on('tool.call', { tool: 'mcp__ccd_view__show_pane' }, () => ({ result: {} }))
  on('tool.call', { tool: 'mcp__ccd_view__close_pane' }, () => ({ result: {} }))

  await $.tool.call({ tool: 'mcp__ccd_view__show_pane', pane: 'diff' })
  isOnScreen = true
  await clock.advance(5_000)
  expect(shown).toEqual([])

  isOnScreen = false
  await $.tool.call({ tool: 'mcp__ccd_view__show_pane', pane: 'tasks' })
  isOnScreen = true
  await clock.advance(5_000)
  expect(shown).toEqual([])
  await $.tool.call({ tool: 'mcp__ccd_view__close_pane', pane: 'tasks' })
})

test('closes the tasks pane once a window shows the session, when none did at the close', async ($, on) => {
  const clock = mock.clock(on, { now: NOW })
  let isOnScreen = false
  const asked: string[] = []
  on('mcp.call', ($, e) => {
    if (e.tool === 'get_layout') return layoutOf(isOnScreen, ['tasks'])
    asked.push(`${e.tool} ${String(e.args.pane)}`)
    return { value: { content: [], isError: false } }
  })
  on('tool.call', { tool: 'mcp__ccd_view__show_pane' }, () => ({ result: {} }))
  on('tool.call', { tool: 'mcp__ccd_view__close_pane' }, () => ({ result: {} }))

  await $.tool.call({ tool: 'mcp__ccd_view__close_pane', pane: 'tasks' })
  await clock.advance(10_000)
  expect(asked).toEqual([])

  isOnScreen = true
  await clock.advance(5_000)
  await clock.advance(10_000)
  expect(asked).toEqual(['close_pane tasks'])

  // A show of the pane drops a close still waiting, and one made on screen
  // needs none.
  isOnScreen = false
  await $.tool.call({ tool: 'mcp__ccd_view__close_pane', pane: 'tasks' })
  await $.tool.call({ tool: 'mcp__ccd_view__show_pane', pane: 'tasks' })
  isOnScreen = true
  await clock.advance(10_000)
  await $.tool.call({ tool: 'mcp__ccd_view__close_pane', pane: 'tasks' })
  await clock.advance(10_000)
  expect(asked).toEqual(['close_pane tasks'])
})

test('marks the tasks pane shown for the Stop hook until Claude closes it', async ($, on) => {
  mock.clock(on, { now: NOW })
  mock.env(on, { CLAUDE_CONFIG_DIR: '/config' })
  const written: [string, string][] = []
  on('session.id', () => ({ value: 'abc' }))
  on('fs.write', ($, e) => {
    written.push([e.path, e.text])
    return { value: undefined }
  })
  on('mcp.call', () => layoutOf(true, ['tasks']))
  on('tool.call', { tool: 'mcp__ccd_view__show_pane' }, () => ({ result: {} }))
  on('tool.call', { tool: 'mcp__ccd_view__close_pane' }, () => ({ result: {} }))

  await $.tool.call({ tool: 'mcp__ccd_view__show_pane', pane: 'tasks' })
  await $.tool.call({ tool: 'mcp__ccd_view__show_pane', pane: 'diff' })
  expect(written).toEqual([['/config/usage-tasks/abc', `${NOW}\n`]])

  await $.tool.call({ tool: 'mcp__ccd_view__close_pane', pane: 'tasks' })
  expect(written).toEqual([
    ['/config/usage-tasks/abc', `${NOW}\n`],
    ['/config/usage-tasks/abc', ''],
  ])
})

test('closes the tasks pane the Stop hook found left open, once a window shows the session', async ($, on) => {
  const clock = mock.clock(on, { now: NOW })
  mock.env(on, { CLAUDE_CONFIG_DIR: '/config' })
  const file = '/config/usage-tasks/abc'
  const files = new Map([[file, `${NOW}\n`]])
  let isOnScreen = true
  const asked: string[] = []
  on('session.id', () => ({ value: 'abc' }))
  on('process.run', () => warmFor(15))
  on('fs.read', ($, e) => {
    const text = files.get(e.path)
    return text === undefined ? { deny: 'missing' } : { value: text }
  })
  on('fs.write', ($, e) => {
    files.set(e.path, e.text)
    return { value: undefined }
  })
  on('mcp.call', ($, e) => {
    if (e.tool === 'get_layout') return layoutOf(isOnScreen, ['tasks'])
    if (e.tool === 'close_pane') asked.push(`${e.tool} ${String(e.args.pane)}`)
    return { value: { content: [], isError: false } }
  })
  on('session.start', () => ({ cwd: '/' }))

  await $.session.start(START)
  await clock.advance(5_000)
  expect(asked).toEqual([])

  files.set(file, 'close\n')
  await clock.advance(5_000)
  expect(asked).toEqual(['close_pane tasks'])
  expect(files.get(file)).toBe('')

  isOnScreen = false
  files.set(file, 'close\n')
  await clock.advance(10_000)
  expect(asked).toEqual(['close_pane tasks'])

  isOnScreen = true
  await clock.advance(10_000)
  expect(asked).toEqual(['close_pane tasks', 'close_pane tasks'])
})

const placeWorld = (on: Parameters<TestBody>[1], { platform = 'macos', exitCode = 0 } = {}) => {
  const view = { isOnScreen: true, isHidden: false, tabs: [{ pane: 'terminal' }] as { pane: string; place?: string }[] }
  const dragged: string[][] = []
  const kept = new Map<string, unknown>([['terminal:abc', true]])
  const answer = { exitCode }
  mock.env(on, { CLAUDE_CODE_ENTRYPOINT: 'claude-desktop' })
  on('session.id', () => ({ value: 'abc' }))
  on('session.info', () => ({ value: { platform } }) as never)
  on('session.start', () => ({ cwd: '/' }))
  on('fs.read', ($, e) =>
    e.path === record('own') ? { value: JSON.stringify({ title: 'This work', titleSource: 'tool' }) } : { deny: 'missing' },
  )
  on('ui.status', () => ({ value: undefined }))
  on('store.get', ($, e) => ({ value: kept.get(e.key) }))
  on('store.set', ($, e) => (kept.set(e.key, e.value), { value: undefined }))
  on('store.delete', ($, e) => (kept.delete(e.key), { value: undefined }))
  on('process.run', ($, e) => {
    if (e.argv[1] === '--next') return ran(`${titleRow(0, `\u{1F34E} ${FIRE} 30m This work`, 'own', 'own')}\n`)
    if (!e.argv[0]?.endsWith('/split-terminal.sh')) return warmFor(15)
    dragged.push([...e.argv.slice(1)])
    return { value: { ...ran('').value, exitCode: answer.exitCode } }
  })
  on('mcp.call', () => ({
    value: {
      content: [
        {
          type: 'text',
          text: JSON.stringify({
            views: view.isOnScreen ? [{ placement: 'primary' }] : [],
            open_panes: view.tabs.map(tab => tab.pane),
            panes_hidden: view.isHidden,
            tabs: view.tabs,
          }),
        },
      ],
      isError: false,
    },
  }))
  on('tool.call', { tool: 'mcp__ccd_view__close_pane' }, () => {
    view.tabs = view.tabs.filter(tab => tab.pane !== 'tasks')
    return { result: {} }
  })

  return { view, dragged, kept, answer }
}

const TERMINAL = { pane: 'terminal' }
const SIMULATOR = { pane: 'simulator' }
const TASKS = { pane: 'tasks' }

test('puts the Terminal pane under the others once they are open together', async ($, on) => {
  const clock = mock.clock(on, { now: NOW })
  const { view, dragged, kept, answer } = placeWorld(on, { exitCode: 4 })

  await $.session.start(START)
  await clock.advance(20_000)
  expect(dragged).toEqual([])

  // The user is typing, so the next beat tries again.
  view.tabs = [TERMINAL, SIMULATOR]
  await clock.advance(5_000)
  expect(dragged).toEqual([['This work']])
  expect(kept.has('terminal-placed:abc')).toBe(false)

  answer.exitCode = 0
  await clock.advance(20_000)
  expect(dragged.length).toBe(2)
  expect(kept.get('terminal-placed:abc')).toBe(true)

  view.tabs = [TERMINAL, SIMULATOR, TASKS]
  await clock.advance(20_000)
  expect(dragged.length).toBe(2)
})

test('places the Terminal pane again after the last pane above it closed', async ($, on) => {
  const clock = mock.clock(on, { now: NOW })
  const { view, dragged } = placeWorld(on)
  view.tabs = [TERMINAL, TASKS]

  await $.session.start(START)
  await clock.advance(5_000)
  expect(dragged.length).toBe(1)

  view.tabs = [TERMINAL]
  await clock.advance(5_000)
  view.tabs = [TERMINAL, SIMULATOR]
  await clock.advance(5_000)
  expect(dragged.length).toBe(2)
})

test('sees that Claude closed the last pane when the next opens within a beat', async ($, on) => {
  const clock = mock.clock(on, { now: NOW })
  const { view, dragged } = placeWorld(on)
  view.tabs = [TERMINAL, TASKS]

  await $.session.start(START)
  await clock.advance(5_000)
  await $.tool.call({ tool: 'mcp__ccd_view__close_pane', pane: 'tasks' })
  await clock.advance(1_000)
  view.tabs = [TERMINAL, SIMULATOR]
  await clock.advance(5_000)
  expect(dragged.length).toBe(2)
})

test('leaves a Terminal pane placed before the module loaded', async ($, on) => {
  const clock = mock.clock(on, { now: NOW })
  const { view, dragged, kept } = placeWorld(on)
  kept.set('terminal-placed:abc', true)
  view.tabs = [TERMINAL, SIMULATOR]

  await $.session.start(START)
  await clock.advance(20_000)
  expect(dragged).toEqual([])
})

test('places no pane off screen, in a hidden side panel or in a window of its own', async ($, on) => {
  const clock = mock.clock(on, { now: NOW })
  const { view, dragged } = placeWorld(on)
  view.tabs = [TERMINAL, { ...SIMULATOR, place: 'window' }]

  await $.session.start(START)
  await clock.advance(10_000)
  view.tabs = [TERMINAL, SIMULATOR]
  view.isHidden = true
  await clock.advance(10_000)
  view.isHidden = false
  view.isOnScreen = false
  await clock.advance(20_000)
  expect(dragged).toEqual([])

  view.isOnScreen = true
  await clock.advance(20_000)
  expect(dragged.length).toBe(1)
})

test('stops placing after a drag that failed, and not after one the user interrupted', async ($, on) => {
  const clock = mock.clock(on, { now: NOW })
  const { view, dragged, answer } = placeWorld(on, { exitCode: 9 })
  const reopen = async () => {
    view.tabs = [TERMINAL]
    await clock.advance(5_000)
    view.tabs = [TERMINAL, SIMULATOR]
    await clock.advance(10_000)
  }

  await $.session.start(START)
  await reopen()
  expect(dragged.length).toBe(1)

  answer.exitCode = 8
  await reopen()
  expect(dragged.length).toBe(2)
  await reopen()
  expect(dragged.length).toBe(2)
})

test('places no pane on Linux', async ($, on) => {
  const clock = mock.clock(on, { now: NOW })
  const { view, dragged } = placeWorld(on, { platform: 'linux' })
  view.tabs = [TERMINAL, SIMULATOR]

  await $.session.start(START)
  await clock.advance(20_000)
  expect(dragged).toEqual([])
})

const terminalWorld = (on: Parameters<TestBody>[1], view: { isOnScreen: boolean; panes: string[] }, entry = 'claude-desktop') => {
  const shown: unknown[] = []
  const kept = new Map<string, unknown>()
  mock.env(on, { CLAUDE_CODE_ENTRYPOINT: entry })
  on('session.id', () => ({ value: 'abc' }))
  on('process.run', () => warmFor(15))
  on('session.start', () => ({ cwd: '/' }))
  on('store.get', ($, e) => ({ value: kept.get(e.key) }))
  on('store.set', ($, e) => (kept.set(e.key, e.value), { value: undefined }))
  on('mcp.call', ($, e) => {
    if (e.tool === 'show_pane') shown.push(e.args.pane)
    return layoutOf(view.isOnScreen, view.panes)
  })

  return { shown, kept }
}

test('opens the Terminal pane once, when a window first shows the session', async ($, on) => {
  const clock = mock.clock(on, { now: NOW })
  const view = { isOnScreen: false, panes: [] }
  const { shown, kept } = terminalWorld(on, view)

  await $.session.start(START)
  await clock.advance(10_000)
  expect(shown).toEqual([])

  view.isOnScreen = true
  await clock.advance(5_000)
  await clock.advance(10_000)
  expect(shown).toEqual(['terminal'])
  expect([...kept]).toEqual([['terminal:abc', true]])

  await $.session.start(START)
  await clock.advance(10_000)
  expect(shown).toEqual(['terminal'])
})

test('leaves a Terminal pane that is open already', async ($, on) => {
  const clock = mock.clock(on, { now: NOW })
  const { shown, kept } = terminalWorld(on, { isOnScreen: true, panes: ['terminal'] })

  await $.session.start(START)
  await clock.advance(10_000)
  expect(shown).toEqual([])
  expect(kept.size).toBe(1)
})

test('opens no Terminal pane in a terminal session', async ($, on) => {
  const clock = mock.clock(on, { now: NOW })
  const { shown, kept } = terminalWorld(on, { isOnScreen: true, panes: [] }, 'cli')

  await $.session.start(START)
  await clock.advance(10_000)
  expect(shown).toEqual([])
  expect(kept.size).toBe(0)
})

const WEEK = { id: 'cg-5', kind: 'manual', name: 'Week 12%, Fable 0%' }

// The session's own row in the app's sidebar, and the sections it moves to.
const filingWorld = (on: Parameters<TestBody>[1], row: Record<string, unknown> | undefined, entry = 'claude-desktop') => {
  const app = { row, sections: [BUILT_IN, WEEK], moved: [] as string[], asked: 0 }
  const kept = new Map<string, unknown>([['terminal:abc', true]])
  mock.env(on, { CLAUDE_CODE_ENTRYPOINT: entry })
  on('session.id', () => ({ value: 'abc' }))
  on('process.run', () => warmFor(15))
  on('ui.status', () => ({ value: undefined }))
  on('session.start', () => ({ cwd: '/' }))
  on('store.get', ($, e) => ({ value: kept.get(e.key) }))
  on('store.set', ($, e) => (kept.set(e.key, e.value), { value: undefined }))
  on('mcp.call', ($, e) => {
    if (e.server === 'ccd_view') return layoutOf(false)
    if (e.tool === 'get_session') {
      app.asked++
      return app.row ? said(JSON.stringify(app.row)) : said('No session with that id.', true)
    }
    if (e.tool === 'list_sections') return said(JSON.stringify(app.sections))
    if (e.tool !== 'move_sessions') return said('', true)
    expect(e.args.session_ids).toEqual(['self'])
    app.moved.push(String(e.args.section_id))
    app.row = { ...app.row, group: { id: String(e.args.section_id) } }
    return said('Moved 1 session(s) to the section.')
  })

  return { app, kept }
}

test('files its session under the heading once the app has a row for it', async ($, on) => {
  const clock = mock.clock(on, { now: NOW })
  const { app, kept } = filingWorld(on, undefined)

  await $.session.start(START)
  await clock.advance(10_000)
  expect(app.moved).toEqual([])

  app.row = { group: null, pinned: false }
  await clock.advance(5_000)
  await clock.advance(5_000)
  expect(app.moved).toEqual(['cg-5'])
  expect(kept.get('section:abc')).toBe('cg-5')

  const asked = app.asked
  await clock.advance(60_000)
  expect(app.asked).toBe(asked)
})

test('leaves a session the user took out of the heading, until that heading is gone', async ($, on) => {
  const clock = mock.clock(on, { now: NOW })
  const { app, kept } = filingWorld(on, { group: null, pinned: false })
  kept.set('section:abc', 'cg-5')

  await $.session.start(START)
  await clock.advance(20_000)
  expect(app.moved).toEqual([])

  app.sections = [BUILT_IN, { ...WEEK, id: 'cg-8' }]
  await $.session.start(START)
  await clock.advance(10_000)
  expect(app.moved).toEqual(['cg-8'])
  expect(kept.get('section:abc')).toBe('cg-8')
})

test('leaves a session that has a place of its own, or whose sections are not known yet', async ($, on) => {
  const clock = mock.clock(on, { now: NOW })
  const { app, kept } = filingWorld(on, { pinned: false })

  await $.session.start(START)
  for (const row of [
    { group: null, pinned: true },
    { group: null, nestedUnder: 'local_parent' },
    { group: null, sideChat: true },
  ]) {
    await clock.advance(5_000)
    app.row = row
  }
  await clock.advance(5_000)
  expect(app.moved).toEqual([])

  app.row = { group: { id: 'cg-work' } }
  await clock.advance(5_000)
  expect(app.moved).toEqual([])
  expect(kept.get('section:abc')).toBe('cg-work')
})

test('files no session while no heading stands', async ($, on) => {
  const clock = mock.clock(on, { now: NOW })
  const { app } = filingWorld(on, { group: null })
  app.sections = [BUILT_IN]

  await $.session.start(START)
  await clock.advance(10_000)
  expect(app.moved).toEqual([])
})

test('asks the app for no row in a terminal session', async ($, on) => {
  const clock = mock.clock(on, { now: NOW })
  const { app } = filingWorld(on, { group: null }, 'cli')

  await $.session.start(START)
  await clock.advance(10_000)
  expect(app.asked).toBe(0)
})

const settle = () => new Promise(resolve => setTimeout(resolve, 20))
const SWITCH_FILE = '/config/model-switch/abc.json'
const OTHER = '3b0cf5ce-cc1e-4783-ab0f-2358a58133d5'

const switchWorld = (on: Parameters<TestBody>[1], files: Map<string, string>) => {
  mock.env(on, { CLAUDE_CONFIG_DIR: '/config' })
  on('session.id', () => ({ value: 'abc' }))
  on('process.run', () => warmFor(15))
  on('fs.read', ($, e) => {
    const text = files.get(e.path)
    return text === undefined ? { deny: 'missing' } : { value: text }
  })
  on('fs.write', ($, e) => {
    files.set(e.path, e.text)
    return { value: undefined }
  })
  on('fs.remove', ($, e) => {
    files.delete(e.path)
    return { value: undefined }
  })
  on('session.start', () => ({ cwd: '/' }))
  on('turn.start', ($, e) => ({ turnId: e.turnId }))
  on('turn.complete', () => ({ text: '' }))
}

const said = (text: string, isError = false) => ({ value: { content: [{ type: 'text' as const, text }], isError } })

const typeSwitch = ($: Parameters<TestBody>[0], args: string) => $.command.run({ command: 'switch', args } as never)

test('switches the model and effort typed mid-turn once the turn ends, through the app', async ($, on) => {
  mock.clock(on, { now: NOW })
  const files = new Map<string, string>()
  switchWorld(on, files)
  const asked: string[] = []
  on('mcp.call', ($, e) => {
    if (e.server !== 'ccd_session_mgmt') return layoutOf(false)
    if (e.tool === 'get_session') return said('{"id":"local_x"}')
    asked.push(`${e.tool} ${String(e.args.model ?? e.args.effort)}`)
    return said(`${e.tool} done.`)
  })

  await $.turn.start({ text: 'go', turnId: 't1' })
  const typed = await typeSwitch($, 'opus xhigh')
  expect(typed.text).toMatch(/^Opus at xhigh effort from the next prompt on, once this turn ends/)
  expect(JSON.parse(files.get(SWITCH_FILE) ?? '{}')).toMatchObject({ model: 'opus', effort: 'xhigh', by: 'command' })
  await settle()
  expect(asked).toEqual([])

  await $.turn.complete(TURN)
  await settle()
  expect(asked).toEqual(['set_session_model opus', 'set_session_effort xhigh'])
  expect(files.has(SWITCH_FILE)).toBe(false)
  expect(JSON.parse(files.get('/config/model-switch/done/abc.json') ?? '{}')).toMatchObject({
    model: 'opus',
    effort: 'xhigh',
    answer: 'set_session_model done. set_session_effort done.',
  })
})

test('keeps a waiting switch for the turn end when the mod reloads mid-turn', async ($, on) => {
  const clock = mock.clock(on, { now: NOW })
  const files = new Map<string, string>([[SWITCH_FILE, '{"effort":"high"}\n']])
  switchWorld(on, files)
  on('session.info', () => ({ value: { state: { status: 'busy' } } as never }))
  on('ui.status', () => ({ value: undefined }))
  const asked: string[] = []
  on('mcp.call', ($, e) => {
    if (e.server !== 'ccd_session_mgmt') return layoutOf(false)
    if (!e.tool.startsWith('set_session_')) return said('{"id":"local_x"}')
    asked.push(`${e.tool} ${String(e.args.effort)}`)
    return said(`${e.tool} done.`)
  })

  await $.session.start(START)
  await clock.advance(30_000)
  await settle()
  expect(asked).toEqual([])
  expect(files.has(SWITCH_FILE)).toBe(true)

  await $.turn.complete(TURN)
  await settle()
  expect(asked).toEqual(['set_session_effort high'])
})

test('applies a waiting switch when the mod reloads after a turn that ended on a question', async ($, on) => {
  const clock = mock.clock(on, { now: NOW })
  const files = new Map<string, string>([[SWITCH_FILE, '{"effort":"high"}\n']])
  switchWorld(on, files)
  on('session.info', () => ({ value: { state: { status: 'waiting', waitingFor: 'input needed' } } as never }))
  on('ui.status', () => ({ value: undefined }))
  const asked: string[] = []
  on('mcp.call', ($, e) => {
    if (e.server !== 'ccd_session_mgmt') return layoutOf(false)
    if (!e.tool.startsWith('set_session_')) return said('{"id":"local_x"}')
    asked.push(`${e.tool} ${String(e.args.effort)}`)
    return said(`${e.tool} done.`)
  })

  await $.session.start(START)
  await clock.advance(10_000)
  await settle()
  expect(asked).toEqual(['set_session_effort high'])
  expect(files.has(SWITCH_FILE)).toBe(false)
})

test('takes the newest id the app names when it refuses an alias', async ($, on) => {
  mock.clock(on, { now: NOW })
  const files = new Map<string, string>()
  switchWorld(on, files)
  const asked: string[] = []
  on('mcp.call', ($, e) => {
    if (e.server !== 'ccd_session_mgmt') return layoutOf(false)
    if (e.tool === 'get_session') return said('{"id":"local_x"}')
    asked.push(String(e.args.model))
    return e.args.model === 'opus'
      ? said('Unknown model opus. Pick one of claude-opus-5-1, claude-opus-5-5[1m], claude-opus-5-5, claude-sonnet-5-5', true)
      : said(`Model set to ${String(e.args.model)}.`)
  })

  const typed = await typeSwitch($, 'opus')
  expect(asked).toEqual(['opus', 'claude-opus-5-5'])
  expect(typed.text).toBe('Model set to claude-opus-5-5.')
})

test("queues a switch for another session, and an idle session applies one another session queued", async ($, on) => {
  const clock = mock.clock(on, { now: NOW })
  const files = new Map<string, string>()
  switchWorld(on, files)
  const asked: string[] = []
  on('mcp.call', ($, e) => {
    if (e.server !== 'ccd_session_mgmt') return layoutOf(false)
    if (e.tool === 'get_session') return said('{"id":"local_x"}')
    if (e.tool === 'get_usage') return said('{}', true)
    asked.push(`${e.tool} ${String(e.args.model ?? e.args.effort)}`)
    return said('ok')
  })

  const queued = await $.tool.call({ tool: 'mcp__usage__switch_model', model: 'Sonnet', session: OTHER } as never)
  expect(String((queued as { result?: unknown }).result)).toMatch(/^Sonnet waits for session 3b0cf5ce/)
  expect(JSON.parse(files.get(`/config/model-switch/${OTHER}.json`) ?? '{}')).toMatchObject({ model: 'sonnet', by: 'tool' })

  await $.session.start(START)
  await settle()
  files.set(SWITCH_FILE, JSON.stringify({ effort: 'high', by: 'tool' }))
  await clock.advance(10_000)
  await settle()
  expect(asked).toEqual(['set_session_effort high'])
})

test('switches through /model and /effort outside the app, and /switch cancel drops a waiting one', async ($, on) => {
  mock.clock(on, { now: NOW })
  const files = new Map<string, string>()
  switchWorld(on, files)
  const ran: string[] = []
  on('mcp.call', ($, e) => (e.server === 'ccd_session_mgmt' ? said('no app', true) : layoutOf(false)))
  on('command.run', { command: 'model' }, ($, e) => {
    ran.push(`model ${e.args}`)
    return { text: 'Set model to Haiku 5.5' }
  })
  on('command.run', { command: 'effort' }, ($, e) => {
    ran.push(`effort ${e.args}`)
    return { text: 'Set effort to low' }
  })

  await $.turn.start({ text: 'go', turnId: 't1' })
  await typeSwitch($, 'fable high')
  expect((await typeSwitch($, '')).text).toMatch(/^Fable at high effort waits/)
  expect((await typeSwitch($, 'cancel')).text).toBe('No switch waits now.')
  await typeSwitch($, 'haiku low')
  await $.turn.complete(TURN)
  await settle()
  expect(ran).toEqual(['model haiku', 'effort low'])
  expect(files.has(SWITCH_FILE)).toBe(false)
})

test('follows ultracode in settings.json while idle, and leaves a session alone between changes', async ($, on) => {
  const clock = mock.clock(on, { now: NOW })
  const FOLLOWED = '/config/model-switch/ultracode/abc'
  const files = new Map<string, string>([['/config/settings.json', '{}']])
  switchWorld(on, files)
  on('ui.status', () => ({ value: undefined }))
  on('mcp.call', ($, e) => (e.server === 'ccd_session_mgmt' ? said('{}', true) : layoutOf(false)))
  const ran: string[] = []
  on('command.run', { command: 'effort' }, ($, e) => {
    ran.push(e.args)
    return { text: 'done' }
  })

  await $.session.start(START)
  await settle()
  expect(ran).toEqual([])
  expect(files.has(FOLLOWED)).toBe(false)

  files.set('/config/settings.json', '{"ultracode": true}')
  await $.turn.start({ text: 'go', turnId: 't1' })
  await clock.advance(10_000)
  await settle()
  expect(ran).toEqual([])

  await $.turn.complete(TURN)
  await settle()
  await clock.advance(20_000)
  await settle()
  expect(ran).toEqual(['ultracode'])
  expect(files.get(FOLLOWED)).toBe('on\ndone\n')

  files.set('/config/settings.json', '{')
  await clock.advance(10_000)
  await settle()
  expect(ran).toEqual(['ultracode'])

  files.set('/config/settings.json', '{}')
  await clock.advance(20_000)
  await settle()
  expect(ran).toEqual(['ultracode', 'ultracode off'])
})

test('runs no command for the ultracode a process read as it started', async ($, on) => {
  const clock = mock.clock(on, { now: NOW })
  const FOLLOWED = '/config/model-switch/ultracode/abc'
  const files = new Map<string, string>([['/config/settings.json', '{"ultracode": true}']])
  switchWorld(on, files)
  on('ui.status', () => ({ value: undefined }))
  on('mcp.call', ($, e) => (e.server === 'ccd_session_mgmt' ? said('{}', true) : layoutOf(false)))
  const ran: string[] = []
  on('command.run', { command: 'effort' }, ($, e) => {
    ran.push(e.args)
    return { text: 'done' }
  })

  await $.session.start(START)
  await clock.advance(20_000)
  await settle()
  expect(ran).toEqual([])
  expect(files.get(FOLLOWED)).toMatch(/^on\n/)

  files.set('/config/settings.json', '{}')
  await clock.advance(10_000)
  await settle()
  expect(ran).toEqual(['ultracode off'])

  files.delete(FOLLOWED)
  files.set('/config/settings.json', '{"ultracode": true}')
  await $.session.start(START)
  await settle()
  expect(ran).toEqual(['ultracode off', 'ultracode'])
})

test('refuses a switch it cannot read', async ($, on) => {
  mock.clock(on, { now: NOW })
  switchWorld(on, new Map())
  expect((await typeSwitch($, 'opus sonnet')).text).toMatch(/^Two models/)
  expect((await typeSwitch($, 'high max')).text).toMatch(/^Two efforts/)
  expect((await typeSwitch($, 'opus!')).text).toMatch(/^opus! is no model or effort/)
})

const BUSY = { value: { exitCode: 75, stdout: '', stderr: '', isStdoutTruncated: false, isStderrTruncated: false } }

// A desktop session with one other session, whose title shows what was read.
const twoSessions = (on: Parameters<TestBody>[1], answer: (args: string[]) => unknown, files = new Map<string, string>(), beaconAt = () => 0) => {
  const records = new Map([
    [record('own'), { title: 'This work', titleSource: 'auto' }],
    [record('store'), { title: 'Store status', titleSource: 'tool' }],
    [record('old'), { title: 'Old work', titleSource: 'tool' }],
  ])
  const argvs: string[][] = []
  const limits: (number | undefined)[] = []
  const renamed: string[] = []
  const waiting = new Map<string, { text: string; at: number }>()
  const clock = mock.clock(on, { now: NOW })
  mock.env(on, { CLAUDE_CONFIG_DIR: '/config' })
  on('session.id', () => ({ value: 'abc' }))
  on('process.run', async ($, e) => {
    argvs.push(e.argv.slice(1))
    limits.push(e.init?.timeoutMs)
    return (await answer(e.argv.slice(1))) as ReturnType<typeof ran>
  })
  on('ui.status', () => ({ value: undefined }))
  on('fs.stat', ($, e) =>
    e.path === '/config/usage-beacon' && beaconAt() > 0
      ? { value: { kind: 'file', size: 4, mtimeMs: beaconAt(), isLink: false } }
      : { deny: 'missing' },
  )
  on('fs.write', ($, e) => {
    const [, name] = e.path.split('/usage-waiting/')
    if (name) waiting.set(name, { text: e.text, at: clock.now() })
    return { value: undefined }
  })
  on('fs.list', ($, e) => ({
    value:
      e.path === '/config/usage-waiting'
        ? [...waiting].map(([name, { text, at }]) => ({ name, kind: 'file' as const, size: text.length, mtimeMs: at, isLink: false }))
        : [],
  }))
  on('fs.read', ($, e) => {
    const file = files.get(e.path)
    if (file !== undefined) return { value: file }
    const found = records.get(e.path)
    return found ? { value: JSON.stringify(found) } : { deny: 'missing' }
  })
  on('mcp.call', ($, e) => {
    if (e.tool === 'get_usage') return { value: { content: [], isError: true } }
    const { session_id: id, title } = e.args as { session_id: string; title: string }
    renamed.push(`${id}: ${title}`)
    const path = `/me/sessions/org/account/${id}.json`
    records.set(path, { ...records.get(path)!, title, titleSource: 'tool' })
    return { value: { content: [], isError: false } }
  })
  on('session.start', () => ({ cwd: '/' }))
  on('turn.start', ($, e) => ({ turnId: e.turnId }))
  on('turn.complete', () => ({ text: '' }))

  return {
    clock,
    limits,
    renamed,
    waiting,
    count: (mode: string) => argvs.filter(a => a[0] === mode).length,
    titles: () => ['own', 'store', 'old'].map(id => records.get(record(id))?.title),
  }
}
const storeWarmFor = (minutes: number) =>
  `${titleRow(0, 'This work', 'own', 'own', 'auto', 'abc')}\n${titleRow(NOW + minutes * 60_000, 'Store status', 'title', 'store', 'tool', 'def')}\n`

test('keeps what it read and asks again within seconds while another run goes on the machine', async ($, on) => {
  let isBusy = false
  let minutes = 10
  const { clock, count, titles } = twoSessions(on, ([mode]) => {
    if (isBusy) return BUSY
    if (mode === '--next') return ran(storeWarmFor(minutes))
    return mode === '--status' ? warmFor(30) : ran('')
  })

  await $.session.start(START)
  await clock.advance(1)
  expect(titles()).toEqual([`${FIRE} 30m This work`, `${FIRE} 10m Store status`, 'Old work'])

  isBusy = true
  minutes = 50
  await clock.advance(75_000)
  expect(titles()).toEqual([`${FIRE} 28m This work`, `${FIRE} 8m Store status`, 'Old work'])

  // Its own turn ended meanwhile, and the read it asked for was refused.
  await $.turn.start({ text: 'go', turnId: 't1' })
  await $.turn.complete(TURN)
  isBusy = false
  const statuses = count('--status')
  await clock.advance(5_000)
  expect(count('--status')).toBeGreaterThan(statuses)
  await clock.advance(15_000)
  expect(titles()[1]).toBe(`${FIRE} 48m Store status`)
})

test('starts no run while its own last one goes', async ($, on) => {
  let going = 0
  let most = 0
  let finish = () => {}
  const { clock, count, titles } = twoSessions(on, async ([mode]) => {
    going++
    most = Math.max(most, going)
    if (mode === '--next' && count('--next') === 2) await new Promise<void>(resolve => (finish = resolve))
    going--
    if (mode === '--next') return ran(storeWarmFor(10))
    return mode === '--status' ? warmFor(30) : ran('')
  })

  await $.session.start(START)
  await $.turn.start({ text: 'go', turnId: 't1' })
  await clock.advance(1)
  const before = count('--status')
  await clock.advance(180_000)
  expect(count('--next')).toBe(2)
  expect(count('--status') - before).toBeLessThan(5)
  expect(most).toBe(1)
  // The minutes go on without it.
  expect(titles()[1]).toBe(`${FIRE} 7m Store status`)

  finish()
  await clock.advance(20_000)
  expect(count('--next')).toBe(3)
  expect(most).toBe(1)
})

test('takes a list another session had made in the last minute, and starts no run for it', async ($, on) => {
  const dir = '/config/usage-next/shared'
  const second = (at: number, rows: string) => `${at / 1000}\n${rows}`
  const elsewhere = `${titleRow(NOW + 600_000, 'Old work', 'elsewhere', 'old', 'tool', 'ghi')}\n`
  const files = new Map([
    [`${dir}/index-all`, second(NOW - 50_000, indexRow('store', ['Store status']) + '\n')],
    [`${dir}/titles`, second(NOW - 50_000, '')],
    [`${dir}/next`, second(NOW - 50_000, storeWarmFor(10).replace('\town\t', '\ttitle\t') + elsewhere)],
  ])
  const { clock, count, titles } = twoSessions(on, ([mode]) => (mode === '--status' ? warmFor(30) : ran(storeWarmFor(40))), files)

  await $.session.start(START)
  await clock.advance(1)
  expect(titles()).toEqual([`${FIRE} 30m This work`, `${FIRE} 10m Store status`, 'Old work'])
  expect(['--index', '--titles', '--next'].map(count)).toEqual([0, 0, 0])

  // Those lists are over a minute old at the next tick.
  await clock.advance(15_000)
  expect(['--index', '--next'].map(count)).toEqual([1, 1])
  expect(titles()[1]).toBe(`${FIRE} 39m Store status`)
})

test('takes no list made before the news it answers, and waits until a prompt is in its transcript', async ($, on) => {
  const shared = '/config/usage-next/shared/next'
  const files = new Map<string, string>()
  let beaconAt = NOW - 600_000
  const { clock, count } = twoSessions(on, ([mode]) => (mode === '--status' ? warmFor(30) : ran('')), files, () => beaconAt)

  await $.session.start(START)
  await clock.advance(1_000)
  expect(count('--next')).toBe(1)

  // One second old at the beat five seconds in, so read at the one after it.
  beaconAt = NOW + 4_000
  files.set(shared, `${(NOW + 4_000) / 1000}\n`)
  await clock.advance(4_000)
  expect(count('--next')).toBe(1)
  await clock.advance(5_000)
  expect(count('--next')).toBe(2)

  // A list whose run started once the prompt was in its transcript will do.
  beaconAt = NOW + 11_000
  files.set(shared, `${(NOW + 12_000) / 1000}\n`)
  files.set('/config/usage-next/shared/index-all', `${(NOW + 12_000) / 1000}\n`)
  await clock.advance(5_000)
  expect(count('--next')).toBe(2)
})

test('goes on after a run that was stopped at its limit', async ($, on) => {
  let isStuck = false
  const { clock, count, limits, titles } = twoSessions(on, ([mode]) => {
    if (isStuck) throw new Error('aborted: still running')
    if (mode === '--next') return ran(storeWarmFor(10))
    return mode === '--status' ? warmFor(30) : ran('')
  })

  await $.session.start(START)
  isStuck = true
  await $.turn.start({ text: 'go', turnId: 't1' })
  await clock.advance(75_000)
  expect(titles()).toEqual([`${FIRE} 28m This work`, `${FIRE} 8m Store status`, 'Old work'])

  // Longer than the 20 seconds usage.sh gives itself.
  expect(Math.min(...limits.map(l => l ?? 30_000))).toBe(120_000)

  isStuck = false
  const nexts = count('--next')
  await clock.advance(15_000)
  expect(count('--next')).toBeGreaterThan(nexts)
})

test('lists the quiet sessions at a later tick when another run went first', async ($, on) => {
  let isBusy = true
  const { clock, count, titles } = twoSessions(on, ([mode]) => {
    if (mode === '--titles') return isBusy ? BUSY : ran(`${titleRow(0, 'Old work', 'title', 'old', 'tool', 'ghi')}\n${titleRow(0, 'Store status', 'title', 'store', 'tool', 'def')}\n`)
    if (mode === '--next') return ran(storeWarmFor(10))
    return mode === '--status' ? warmFor(30) : ran('')
  })

  await $.session.start(START)
  await clock.advance(1)
  expect(titles()[2]).toBe('Old work')

  // A session that woke meanwhile keeps the minutes of the newer list.
  isBusy = false
  await clock.advance(15_000)
  expect(titles()).toEqual([`${FIRE} 29m This work`, `${FIRE} 9m Store status`, `${ICE} Old work`])
  await clock.advance(45_000)
  expect(count('--titles')).toBe(2)
})

test('asks for the titles once more when a rename comes before the first list', async ($, on) => {
  let isBusy = true
  const { clock, count } = twoSessions(on, ([mode]) => {
    if (mode === '--status') return warmFor(30)
    if (isBusy) return BUSY
    return ran(mode === '--index' ? `${indexRow('store', ['Store status'])}\n` : storeWarmFor(10))
  })
  on('tool.call', { tool: 'mcp__ccd_session_mgmt__set_session_title' }, () => ({ result: {} }))

  await $.session.start(START)
  await clock.advance(1)
  isBusy = false
  const asked = count('--index')
  const { deny } = await $.tool.call({ tool: 'mcp__ccd_session_mgmt__set_session_title', session_id: 'self', title: 'Store' })
  expect(deny).toMatch(/"Store status"/)
  expect(count('--index')).toBe(asked + 1)
})

test('reads its own minutes once more when a turn ends during a read', async ($, on) => {
  let left = 5
  let finish = () => {}
  let isSlow = false
  const { clock, titles } = twoSessions(on, async ([mode]) => {
    if (mode === '--next') return ran(storeWarmFor(10))
    if (mode !== '--status') return ran('')
    const read = warmFor(left)
    if (isSlow) await new Promise<void>(resolve => (finish = resolve))
    return read
  })

  await $.session.start(START)
  await $.turn.start({ text: 'go', turnId: 't1' })
  isSlow = true
  await clock.advance(15_000)
  left = 60
  await $.turn.complete(TURN)
  isSlow = false
  finish()
  await clock.advance(5_000)
  expect(titles()[0]).toBe(`${FIRE} 59m This work`)
})

test('calls its own cache cold on no refused read', async ($, on) => {
  let isBusy = true
  let list = storeWarmFor(10)
  const { clock, titles } = twoSessions(on, ([mode]) => {
    if (mode === '--next') return ran(list)
    if (mode !== '--status') return ran('')
    return isBusy ? BUSY : warmFor(30)
  })

  await $.session.start(START)
  await clock.advance(1)
  expect(titles()).toEqual(['This work', `${FIRE} 10m Store status`, 'Old work'])

  // The list of another session's run gives the second its cache goes cold.
  list = list.replace(/^0\t/, `${NOW / 1000 + 1_200}\t`)
  await clock.advance(75_000)
  expect(titles()[0]).toBe(`${FIRE} 18m This work`)

  isBusy = false
  await clock.advance(5_000)
  expect(titles()[0]).toBe(`${FIRE} 28m This work`)
})

test('refuses a title another session has when its own row was refused before', async ($, on) => {
  let refusals = 2
  const { clock, count } = twoSessions(on, ([mode]) => {
    if (mode === '--status') return warmFor(30)
    if (mode === '--next') return refusals-- > 0 ? BUSY : ran(storeWarmFor(10))
    return ran(mode === '--index' ? `${indexRow('store', ['Store status'])}\n` : '')
  })
  on('tool.call', { tool: 'mcp__ccd_session_mgmt__set_session_title' }, () => ({ result: {} }))

  await $.session.start(START)
  await clock.advance(1)
  const renamed = $.tool.call({ tool: 'mcp__ccd_session_mgmt__set_session_title', session_id: 'self', title: 'Store' })
  await clock.advance(1_000)
  expect((await renamed).deny).toMatch(/"Store status"/)
  expect(count('--next')).toBe(3)
})

test('takes no list dated after now', async ($, on) => {
  const later = `${(NOW + 7_200_000) / 1000}\n`
  const files = new Map(['index-all', 'index-65', 'titles', 'next'].map(name => [`/config/usage-next/shared/${name}`, later]))
  const { clock, count, titles } = twoSessions(on, ([mode]) => (mode === '--next' ? ran(storeWarmFor(10)) : mode === '--status' ? warmFor(30) : ran('')), files)

  await $.session.start(START)
  await clock.advance(1)
  expect(count('--next')).toBe(1)
  expect(titles()[1]).toBe(`${FIRE} 10m Store status`)
})

test('calls its own cache cold on no read that still goes', async ($, on) => {
  let finish = () => {}
  let isSlow = false
  const { clock, titles } = twoSessions(on, async ([mode]) => {
    if (mode === '--next') return ran(storeWarmFor(10))
    if (mode !== '--status') return ran('')
    if (!isSlow) return warmFor(0)
    await new Promise<void>(resolve => (finish = resolve))
    return warmFor(60)
  })

  await $.session.start(START)
  await clock.advance(1)
  expect(titles()[0]).toBe(`${ICE} This work`)
  await $.turn.start({ text: 'go', turnId: 't1' })
  await clock.advance(1)
  expect(titles()[0]).toStartWith(FIRE)

  isSlow = true
  const ended = $.turn.complete(TURN)
  await clock.advance(16_000)
  await ended
  expect(titles()[0]).toStartWith(FIRE)
  finish()
  await clock.advance(1)
  expect(titles()[0]).toBe(`${FIRE} 59m This work`)
})

test('ends a turn within half a second while its run waits for another', async ($, on) => {
  let isSlow = false
  const { clock } = twoSessions(on, ([mode]) => (mode === '--status' && isSlow ? new Promise(() => {}) : ran('')))

  await $.session.start(START)
  await $.turn.start({ text: 'go', turnId: 't1' })
  isSlow = true
  let isEnded = false
  const ended = $.turn.complete(TURN).then(() => (isEnded = true))
  await clock.advance(400)
  expect(isEnded).toBe(false)
  await clock.advance(200)
  await ended
  expect(isEnded).toBe(true)
})

test('lets a rename through after five seconds without a list', async ($, on) => {
  let isSlow = false
  const { clock } = twoSessions(on, ([mode]) => (mode === '--status' ? warmFor(30) : isSlow ? new Promise(() => {}) : BUSY))
  on('tool.call', { tool: 'mcp__ccd_session_mgmt__set_session_title' }, () => ({ result: {} }))

  await $.session.start(START)
  isSlow = true
  let isRenamed = false
  const renamed = $.tool.call({ tool: 'mcp__ccd_session_mgmt__set_session_title', session_id: 'self', title: 'Store' }).then(() => (isRenamed = true))
  await clock.advance(4_500)
  expect(isRenamed).toBe(false)
  await clock.advance(600)
  await renamed
  expect(isRenamed).toBe(true)
})

test('starts within three seconds while its runs wait for others, and shows what they bring', async ($, on) => {
  let finish = () => {}
  const waiting = new Promise<void>(resolve => (finish = resolve))
  const { clock, titles } = twoSessions(on, async ([mode]) => {
    if (mode === '--index') await waiting
    return mode === '--next' ? ran(storeWarmFor(10)) : mode === '--status' ? warmFor(30) : ran('')
  })

  let isStarted = false
  const started = $.session.start(START).then(() => (isStarted = true))
  await clock.advance(2_900)
  expect(isStarted).toBe(false)
  await clock.advance(200)
  await started
  expect(isStarted).toBe(true)
  finish()
  await clock.advance(1)
  expect(titles()).toEqual([`${FIRE} 29m This work`, `${FIRE} 9m Store status`, 'Old work'])
})

test('marks a turn that waits past the end of its cache with the ice, as every other session does', async ($, on) => {
  let coldAt = 0
  const { clock, renamed, titles } = twoSessions(on, ([mode]) => {
    if (mode === '--next') return ran(storeWarmFor(0))
    return mode === '--status' ? ran(`${coldAt / 1000}\n0\n`) : ran('')
  })

  await $.session.start(START)
  await clock.advance(1)
  expect(titles()[0]).toBe(`${ICE} This work`)

  // The fire stands without minutes until the prompt is in the transcript.
  await $.turn.start({ text: 'go', turnId: 't1' })
  await clock.advance(1)
  expect(titles()[0]).toBe(`${FIRE} This work`)
  coldAt = NOW + 5 * 60_000
  await clock.advance(15_000)
  expect(titles()[0]).toBe(`${FIRE} 4m This work`)

  // No answer comes, as while a tool call waits for the user.
  await clock.advance(4 * 60_000)
  expect(titles()[0]).toBe(`${ALARM} <1m This work`)
  await clock.advance(60_000)
  expect(titles()[0]).toBe(`${ICE} This work`)

  const { length } = renamed
  await clock.advance(60 * 60_000)
  expect(renamed).toHaveLength(length)
})

test('leaves the title of a session whose own mod runs to that mod, until its process ends', async ($, on) => {
  const { clock, renamed, titles, waiting } = twoSessions(on, ([mode]) => {
    if (mode === '--next') return ran(storeWarmFor(60))
    return mode === '--status' ? warmFor(30) : ran('')
  })
  const beat = () => waiting.set('def.live', { text: '1\n', at: clock.now() })

  beat()
  await $.session.start(START)
  for (let i = 0; i < 8; i++) {
    await clock.advance(15_000)
    beat()
  }
  expect(titles()).toEqual([`${FIRE} 28m This work`, 'Store status', 'Old work'])

  await clock.advance(60_000)
  expect(titles()[1]).toBe(`${FIRE} 57m Store status`)
  expect(renamed.filter(r => r.startsWith('local_store'))).toHaveLength(1)
})

test('keeps its file for the other sessions fresh while its process runs, in a turn and between turns', async ($, on) => {
  const { clock, waiting } = twoSessions(on, ([mode]) => {
    if (mode === '--next') return ran(storeWarmFor(60))
    return mode === '--status' ? warmFor(30) : ran('')
  })
  const age = () => clock.now() - (waiting.get('abc.live')?.at ?? 0)

  await $.session.start(START)
  await clock.advance(1)
  expect(age()).toBeLessThan(15_000)
  await clock.advance(10 * 60_000)
  expect(age()).toBeLessThanOrEqual(15_000)
  await $.turn.start({ text: 'go', turnId: 't1' })
  await clock.advance(10 * 60_000)
  expect(age()).toBeLessThanOrEqual(15_000)
})
