// Discrete-event simulation of a dream run: fake agents with durations and costs, a simulated
// clock, a 5-hour window where an agent that reaches the limit fails, and a weekly window.
import fs from 'node:fs'

const H = 3600000, M = 60000
export const HISTORY = '{"date":"2026-10-14","model":"claude-opus-5-5","effort":"xhigh","margin":5,"proposals":30,"checked":30,"unchecked":0,"skippedSources":0,"start":[],"end":[],"ledger":{"gather":{"5-hour limit":{"units":18,"delta":23},"Weekly · all models":{"units":18,"delta":4}},"merge":{"5-hour limit":{"units":1,"delta":1},"Weekly · all models":{"units":1,"delta":0}},"verify":{"5-hour limit":{"units":30,"delta":36},"Weekly · all models":{"units":30,"delta":6}},"report":{"5-hour limit":{"units":1,"delta":5},"Weekly · all models":{"units":1,"delta":1}}}}'

export async function loadWorkflow(file) {
  const src = fs.readFileSync(file, 'utf8').replace(/^export const meta/m, 'const meta')
  const body = `export default async function wf(args, agent, parallel, pipeline, phase, log) {\n${src}\n}`
  return (await import(`data:text/javascript,${encodeURIComponent(body)}`)).default
}

export async function simulate(wf, sc) {
  const st = {
    now: Date.parse(sc.now), five: sc.five, fiveReset: Date.parse(sc.fiveReset), week: sc.week, weekReset: Date.parse(sc.weekReset),
    windowStart: Date.parse(sc.fiveReset) - 5 * H, windows: [], hits: 0, afterWeekReset: 0, maxWeek: sc.week, lastUse: 0, labels: {}, prompts: {}, started: [],
  }
  // A scenario can set how many 5-hour points move the weekly limit one point, and scale what every agent costs, as on a smaller plan.
  const RATIO = 1 / (sc.ratio || 5.9)
  const timers = []
  const waiting = []
  let running = 0

  function use(cost) {
    if (st.now >= st.weekReset) { st.week = 0; st.weekReset += 7 * 24 * H; st.weekResetHappened = true }
    if (st.weekResetHappened) st.afterWeekReset += cost * RATIO
    if (st.now >= st.fiveReset) { st.windows.push([st.windowStart, st.fiveReset]); st.five = 0; st.windowStart = st.now; st.fiveReset = st.now + 5 * H }
    if (st.five + cost > 100 || st.week + cost * RATIO > 100) { st.hits++; st.five = Math.min(100, st.five + cost); return false }
    st.five += cost
    st.week += cost * RATIO
    if (sc.weekJumpAt && st.now >= Date.parse(sc.weekJumpAt) && !st.jumped) { st.jumped = true; st.week = 0; st.weekReset = st.now + 7 * 24 * H; st.weekResetHappened = true }
    st.maxWeek = Math.max(st.maxWeek, st.week)
    st.lastUse = st.now
    return true
  }

  function usageCard(label) {
    // The limits can be out of reach for the whole run, or from a time on.
    if (sc.unreadable || (sc.unreadableFrom && st.now >= Date.parse(sc.unreadableFrom))) return { available: false, windows: [], now: new Date(st.now).toISOString() }
    // The readings sc.foreignReadings numbers get another account's limits, as the fallback file can hold them.
    if ((sc.foreignReadings || []).includes(Number((/^usage (\d+)/.exec(label || '') || [])[1]))) return {
      available: true, now: new Date(st.now).toISOString(), windows: [
        { label: '5-hour limit', percentUsed: 40, resetsAt: new Date(st.now + 3 * H).toISOString() },
        { label: 'Weekly · all models', percentUsed: 97, resetsAt: new Date(st.weekReset + 33 * H).toISOString() },
      ],
    }
    const active = st.now < st.fiveReset
    const weekDone = st.now >= st.weekReset
    return {
      available: true, now: new Date(st.now).toISOString(), windows: [
        { label: '5-hour limit', percentUsed: active ? Math.floor(st.five) : 0, resetsAt: new Date(active ? st.fiveReset : st.now + 5 * H).toISOString() },
        { label: 'Weekly · all models', percentUsed: weekDone ? 0 : Math.floor(st.week), resetsAt: new Date(weekDone ? st.weekReset + 7 * 24 * H : st.weekReset).toISOString() },
        { label: 'Weekly · Fable', percentUsed: 49, resetsAt: new Date(st.weekReset).toISOString() },
      ],
    }
  }

  // With dupes, a symlinked project folder shows the first three files of each list a second time, and the last run carried one over under that path.
  const linked = list => list.concat(sc.dupes ? list.slice(0, 3).map(s => ({ ...s, path: s.path.replace(/^\/(\w+)\//, '/$1/link/'), project: 'link' })) : [])
  const history = sc.dupes ? JSON.stringify({ ...JSON.parse(HISTORY), pending: [{ path: '/t/link/s5.jsonl', project: 'link', bytes: 1e6, mtime: sc.since, from: '2026-10-12T00:00:00Z' }] }) : HISTORY
  const allHistory = (sc.earlierHistory || []).concat(sc.history || [history], sc.extraHistory || [])
  // The scout writes each history line with the count of its carried transcripts in their place, and the last run's list only when its prompt asks for it; with shortPending that file holds one too few.
  const counted = l => { const { pending, ...r } = JSON.parse(l); return pending === undefined ? l : JSON.stringify({ ...r, pendingCount: (pending || []).length }) }
  const lastPending = () => (allHistory.map(l => JSON.parse(l)).filter(r => r.ledger).pop() || {}).pending || []
  // sc.earlierHistory goes before the last run's line, so the window still starts from that run.
  const fit = { verdict: 'keep', reason: 'ok', finalProposal: '', script: 'echo', exactChange: 'a line', exampleWrong: 'it broke', exampleFixed: 'it works' }
  // The scout and the lister of older transcripts write their long lists to files and return each file's size, and agents read them back a page at a time with sed.
  const files = {}
  const writeLists = lists => Object.entries(lists).map(([name, rows]) => {
    files[name] = rows.map(r => typeof r === 'string' ? r : JSON.stringify(r))
    return { name, lines: files[name].length, bytes: files[name].reduce((n, l) => n + Buffer.byteLength(l) + 1, 0) }
  })
  function respond(label, prompt) {
    st.prompts[label] = prompt
    if (label === 'review setup') return { today: sc.now.slice(0, 10), report: '~/.claude/dream/2026-10-17.md', backlog: sc.backlog || { valid: true, open: [], closed: [], unchecked: [] }, shown: sc.shown || '', weeklyResetsAt: new Date(st.weekReset).toISOString(), machine: sc.machine || 'mac', resetsRecord: sc.resetsRecord || '', newFeed: sc.newFeed || 0 }
    if (label === 'scout') {
      const backlog = sc.backlog || { valid: true, open: [], closed: [], unchecked: [] }
      return {
        now: sc.now, today: sc.now.slice(0, 10), utcOffset: sc.utcOffset || '+0300', machine: sc.machine || 'mac', runId: sc.now.slice(0, 10), since: sc.since, lookbackFrom: new Date(Date.parse(sc.since) - 7 * 24 * H).toISOString(),
        oldestTranscript: '2026-09-21T08:00:00Z', installedVersion: '2.1.299', previousReports: [], localWaiting: sc.localWaiting || 0,
        skillRepos: sc.skillRepos || [], model: 'claude-opus-5-5', effort: 'xhigh', usage: usageCard(), backlogValid: backlog.valid,
        lists: writeLists({
          sessions: linked(Array.from({ length: sc.sessions }, (_, i) => ({ path: `/t/s${i}.jsonl`, project: `p${i % 5}`, bytes: 1e6 + i, mtime: new Date(Date.parse(sc.now) - i * H).toISOString(), lastActivity: new Date(Date.parse(sc.now) - i * H).toISOString() }))),
          pending: /'\.\[\]' > \S+\/pending\.jsonl/.test(prompt) ? lastPending().slice(0, sc.shortPending ? -1 : undefined) : [],
          history: allHistory.map(counted),
          weeks: sc.weekLines || [],
          backlog: backlog.valid ? ['open', 'closed', 'unchecked'].flatMap(list => backlog[list].map(item => ({ list, item }))) : [],
          'work-sessions': [],
          'work-pending': [],
        }),
        ruleSections: ['Git', 'Remote', 'Commands', 'Commits', 'PRs', 'Prose', 'Feedback', 'Comments', 'Running', 'Permissions', 'Public', 'Memory'],
        repos: sc.repos || [1, 2, 3, 4, 5].map(i => ({ path: `~/Projects/r${i}`, projectDirs: [`-r${i}`] })),
        upstreams: sc.upstreams || [],
        prs: [1, 2, 3, 4].map(i => ({ url: `https://github.com/o/r/pull/${i}`, repo: 'o/r', number: i, title: `pr ${i}`, isDraft: true, updatedAt: `2026-10-1${i}T00:00:00Z` })),
      }
    }
    if (label.startsWith('read ')) {
      const [, a, b, name] = /sed -n '(\d+),(\d+|\$)p' \S+\/([\w-]+)\.jsonl/.exec(prompt)
      const lines = (files[name] || []).slice(a - 1, b === '$' ? undefined : Number(b))
      // sc.shortPages gives for a list how many lines of a page its reader manages: of a longer page it returns two.
      return { lines: lines.length > (sc.shortPages?.[name] ?? Infinity) ? lines.slice(0, 2) : lines }
    }
    // sc.marker is the line another run's marker holds while that run gives signs of life.
    // Its history lines are what the jq in its prompt prints: each run's machine and ledger.
    if (label === 'usage before the scout') return {
      ...usageCard(), utcOffset: sc.utcOffset || '+0300', machine: sc.machine || 'mac', running: sc.marker || '', weekLines: sc.weekLines || [], resetsRecord: sc.resetsRecord || '',
      historyLines: allHistory.map(l => JSON.parse(l)).filter(r => r.ledger).map(r => JSON.stringify({ machine: r.machine ?? null, ledger: r.ledger })),
    }
    if (label === 'record reading') { st.weekLine = prompt.split('\n').find(x => x.startsWith('{')); return { ok: true } }
    if (label === 'clear marker') return { ok: true }
    // The run checks its id before its first write: a scenario can have another run hold it by then.
    if (label === 'run id') return { runId: sc.heldId || sc.now.slice(0, 10) }
    if (label.startsWith('usage')) return usageCard(label)
    if (/^(timer|clock)/.test(label)) return { now: new Date(st.now).toISOString() }
    if (label === 'backlog check') return { items: sc.checks || [] }
    // A scenario can leave the lister no older transcripts to find, so no agent reads that list back.
    if (label === 'list older') return { lists: writeLists({
      older: linked(Array.from({ length: sc.older ?? 12 }, (_, i) => ({ path: `/old/o${i}.jsonl`, project: 'p', bytes: 2e6, mtime: new Date(Date.parse('2026-10-06T00:00:00Z') - i * 30 * H).toISOString() }))),
      subagents: linked(Array.from({ length: 40 }, (_, i) => ({ path: `/sub/a${i}.jsonl`, project: 'p', bytes: 3e5, mtime: new Date(Date.parse(sc.now) - i * 5 * H).toISOString() }))),
    }) }
    if (label.startsWith('merge')) {
      const findings = JSON.parse(prompt.split('Findings, as JSON:\n')[1].split('\n')[0])
      const prefix = /starts with (\w+),/.exec(prompt)[1]
      return { proposals: findings.filter((_, i) => i % 2 === 0).slice(0, 50).map((f, i) => ({ ...f, id: `${prefix}${i + 1}`, sources: [f.source] })), updates: [], dropped: [] }
    }
    if (label.startsWith('evidence')) return { holds: true, recurring: true, notes: '' }
    if (label.startsWith('fit')) return fit
    if (label.startsWith('review')) return { findings: [{ file: 'a.js', line: 1, severity: 'high', summary: 's', scenario: 'x', fix: 'y' }], coverage: 'c' }
    if (label.startsWith('check')) return { verdicts: [{ index: 0, real: true, note: '' }] }
    // A scenario can have the browser out of the feed reader's reach, or a session that does not know the reader and starts no agent.
    if (label === 'linkedin feed') return sc.noReader ? null : { findings: [], coverage: 'c', read: !sc.noFeed }
    if (label === 'monday brief') return { brief: '- pr 1: draft' }
    if (/^scripts \d/.test(label)) {
      const items = JSON.parse(prompt.split('Proposals, as JSON:\n')[1].split('\n')[0])
      return { steps: items.map(i => ({ id: i.id, key: i.key, status: 'runs', command: `bash ~/.claude/dream/x/${i.id}.sh`, file: `~/.claude/dream/x/${i.id}.sh`, note: '' })) }
    }
    if (label === 'report') return { path: '/tmp/r.md', summary: 's' }
    // With cutRecord(label) true, the agent keeps only the first line of its part, as one once did, and returns what the command counts in that.
    if (label.startsWith('record list')) {
      const given = prompt.split("<<'EOF'\n")[1].split('\nEOF')[0].split('\n')
      const rows = sc.cutRecord && sc.cutRecord(label) ? given.slice(0, 1) : given
      const [list, n] = label.split(' ')[2].split('-')
      st.recordParts = { ...st.recordParts, [list]: { ...(st.recordParts || {})[list], [n]: rows } }
      const chars = [...rows.join('\n')]
      return { printed: `${chars.length} ${chars.reduce((sum, c) => sum + c.codePointAt(0), 0)}` }
    }
    if (label === 'record run') {
      [st.historyLine, st.weekLine] = prompt.split('\n').filter(x => x.startsWith('{'))
      const parts = list => Object.values((st.recordParts || {})[list] || {}).flat().map(l => JSON.parse(l))
      // The jq in a run that reads no transcripts copies the list the file's last line holds into the new line; in one that reads them it takes the parts.
      if (prompt.includes(`'.pending = $p'`)) st.historyLine = JSON.stringify({ ...JSON.parse(st.historyLine), pending: lastPending() })
      else if (prompt.includes('.pending = $p[0]')) st.historyLine = JSON.stringify({ ...JSON.parse(st.historyLine), pending: parts('pending'), ...(parts('workPending').length ? { workPending: parts('workPending') } : {}) })
      const line = JSON.parse(st.historyLine)
      return { ok: true, printed: JSON.stringify([line.runId, (line.pending || []).length]) }
    }
    // A scenario can refuse a write by its label, as a hook refuses a command for what it says.
    if (/^(backlog patch|backlog items|write backlog)/.test(label)) return { ok: !(sc.refuse && sc.refuse(label)) }
    return { findings: [{ kind: 'hook', title: `${label} a`, problem: 'p', proposal: 'q', target: '~/x', evidence: [], impact: 'low' }, { kind: 'hook', title: `${label} b`, problem: 'p', proposal: 'q', target: '~/x', evidence: [], impact: 'low' }], coverage: 'c' }
  }

  const COST = { scout: [3, 0.5], 'record reading': [0.05, 1], 'clear marker': [0.05, 1], 'run id': [0.05, 1], usage: [0.05, 1], timer: [0.05, 1], clock: [0.05, 1], read: [0.05, 1], 'backlog check': [1, 4], 'list older': [0.3, 2], merge: [1, 6], evidence: [0.6, 8], fit: [0.6, 10], review: [2.6, 20], check: [1, 8], report: [2, 10] }
  const agent = (prompt, o = {}) => new Promise(resolve => {
    const go = () => {
      running++
      const label = o.label || 'x'
      const kind = label.split(' ')[0]
      st.labels[kind] = (st.labels[kind] || 0) + 1
      let [cost, minutes] = COST[label] || COST[kind] || [1.3, 15]
      // A scenario can set how long agents run, by label or by kind, such as one check far slower than the others.
      minutes = (sc.minutes || {})[label] || (sc.minutes || {})[kind] || minutes
      if (/^scripts \d/.test(label)) { const n = (prompt.match(/"id":"p\d+"/g) || []).length; cost = 1.5 * n; minutes = 3 * n }
      if (o.model === 'haiku') cost = Math.min(cost, 0.1)
      cost *= sc.costScale || 1
      // A usage reading told to wait until a time returns once that time has come, and a timer after nine minutes at most.
      const until = /^Wait until (\S+),/m.exec(prompt)
      const most = /nine minutes at most/.test(prompt) ? st.now + 9 * M : Infinity
      st.started.push({ label, at: st.now, type: o.agentType })
      timers.push({ at: Math.max(st.now + minutes * M, until ? Math.min(Date.parse(until[1]), most) : 0), fire: () => {
        const ok = use(cost)
        running--
        if (waiting.length) waiting.shift()()
        resolve(ok ? respond(label, prompt) : null)
      } })
    }
    if (running < 8) go()
    else waiting.push(go)
  })
  const parallel = t => Promise.all(t.map(x => x().catch(() => null)))
  const pipeline = (items, ...stages) => Promise.all(items.map(async (it, i) => { let v = it; for (const s of stages) v = await s(v, it, i); return v }))
  const logs = []
  let done = false, result
  wf(sc.args || {}, agent, parallel, pipeline, () => {}, m => logs.push(m)).then(r => { result = r; done = true }, e => { result = { crash: String(e.stack) }; done = true })
  for (let guard = 0; !done && guard < 200000; guard++) {
    await new Promise(r => setImmediate(r))
    if (timers.length) {
      timers.sort((a, b) => a.at - b.at)
      const t = timers.shift()
      st.now = Math.max(st.now, t.at)
      t.fire()
    }
  }
  st.windows.push([st.windowStart, st.fiveReset])
  return { st, logs, result }
}
