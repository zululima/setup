// Searches an index that recall.py cannot write, as in the Bash tool's sandbox, in a throwaway home folder.
// Usage: node src/test/recall/checks.mjs [path to recall.py]
import { spawn, spawnSync } from 'node:child_process'
import fs from 'node:fs'
import os from 'node:os'
import path from 'node:path'

const RECALL = path.resolve(process.argv[2] || new URL('../../skills/recall/recall.py', import.meta.url).pathname)
const home = fs.realpathSync(fs.mkdtempSync(path.join(os.tmpdir(), 'recall-checks-')))
const state = path.join(home, '.claude/state/recall')
const index = path.join(state, 'index.db')
const notes = path.join(home, '.claude/projects/-home-app/memory')
const ENV = { PATH: process.env.PATH, HOME: home, LANG: 'en_US.UTF-8', OLLAMA_HOST: '127.0.0.1:9', RECALL_BUDGET: '0' }

const recall = (...args) => spawnSync('python3', [RECALL, ...args], { env: ENV, encoding: 'utf8', timeout: 60000 })
const files = () => ['', '-wal', '-shm'].map(end => index + end).filter(file => fs.existsSync(file))
const lock = () => { for (const file of files()) fs.chmodSync(file, 0o444); fs.chmodSync(state, 0o555) }
const unlock = () => { fs.chmodSync(state, 0o755); for (const file of files()) fs.chmodSync(file, 0o644) }
const finds = (word, name) => {
  const r = recall(word)
  if (r.status === 0 && r.stdout.includes(name) && /could not be updated/.test(r.stdout + r.stderr)) return true
  console.log(`${r.stdout}${r.stderr}`.trim().split('\n').slice(-4).join('\n'))
  return false
}

// Adds a row and stays open without folding its log into the index, until its input ends.
const WRITER = `
import sqlite3, sys
db = sqlite3.connect(sys.argv[1])
db.execute("PRAGMA wal_autocheckpoint=0")
cid = db.execute("INSERT INTO chunks(path, kind, project, session, ts, role, line, part, hash, embed)"
                 " SELECT path, kind, project, session, ts, role, line + 1, 0, 'x', embed FROM chunks LIMIT 1").lastrowid
db.execute("INSERT INTO fts(rowid, text) VALUES(?, 'the marmalade note')", (cid,))
db.commit()
print("ready", flush=True)
sys.stdin.read()
`

const checks = [
  ['a search finds text once the last writer has closed', () => {
    // Linux removes both files when the last writer closes. The python3 of macOS leaves them.
    for (const end of ['-wal', '-shm']) fs.rmSync(index + end, { force: true })
    lock()
    try { return finds('tamarind', 'tamarind') } finally { unlock() }
  }],
  ['a search finds what a writer still holds in its log', async () => {
    const writer = spawn('python3', ['-c', WRITER, index], { env: ENV, stdio: ['pipe', 'pipe', 'inherit'] })
    const ready = await new Promise(done => { writer.stdout.once('data', () => done(true)); writer.once('exit', () => done(false)) })
    if (!ready) return false
    lock()
    try { return finds('marmalade', 'marmalade') } finally { unlock(); writer.stdin.end() }
  }],
]

let failed = 0
try {
  fs.mkdirSync(notes, { recursive: true })
  fs.writeFileSync(path.join(notes, 'note.md'), 'The tamarind note.\n')
  const first = recall('index')
  if (!fs.existsSync(index)) throw new Error(first.stderr || 'recall.py made no index')
  const db = spawnSync('python3', ['-c', 'import sqlite3, sys; db = sqlite3.connect(sys.argv[1]); db.execute("PRAGMA wal_checkpoint(TRUNCATE)")', index], { encoding: 'utf8' })
  if (db.status !== 0) throw new Error(db.stderr)
  for (const [name, check] of checks) {
    const ok = await check()
    if (!ok) failed++
    console.log(`  ${ok ? 'PASS' : 'FAIL'}: ${name}`)
  }
} finally { fs.rmSync(home, { recursive: true, force: true }) }
process.exit(failed ? 1 : 0)
