// Runs sync.sh between a throwaway remote, checkout and configuration directory, in the states a second computer
// leaves them in when a file sync shares the configuration directory with it, and checks what a run pulls and copies.
// No real remote is touched: gh is a stub, and every repository lives in the throwaway home folder.
// Usage: node src/test/sync/checks.mjs [path to sync.sh]
import { spawnSync } from 'node:child_process'
import fs from 'node:fs'
import os from 'node:os'
import path from 'node:path'

const ROOT = new URL('../../..', import.meta.url).pathname
// The sandbox commits under the git identity configured outside it, read at run time so that no file of the checkout names it.
const gitConfig = key => (spawnSync('git', ['config', '--global', ['user', key].join('.')], { encoding: 'utf8' }).stdout || '').trim()
const [gitName, gitEmail] = [gitConfig('name'), gitConfig('email')]
if (!gitName || !gitEmail) { console.error('Set a git user name and email with git config --global first: the sandbox commits under them.'); process.exit(1) }
const SYNC = path.resolve(process.argv[2] || path.join(ROOT, 'src/sync.sh'))
const FILE = 'CLAUDE.md'
// Where the checkout keeps a file of the configuration directory, and the README GitHub shows at its top.
const inRepo = file => (file === 'README.md' ? file : `src/${file}`)
const GFILE = inRepo(FILE)
const home = fs.realpathSync(fs.mkdtempSync(path.join(os.tmpdir(), 'sync-checks-')))
const bin = path.join(home, 'bin')
const ENV = { PATH: `${bin}:${process.env.PATH}`, HOME: home, TMPDIR: path.join(home, 'tmp'), LANG: 'en_US.UTF-8', GIT_CONFIG_NOSYSTEM: '1', GIT_TERMINAL_PROMPT: '0' }

const write = (file, text) => { fs.mkdirSync(path.dirname(file), { recursive: true }); fs.writeFileSync(file, text); return file }
const read = file => fs.readFileSync(file, 'utf8')
const q = s => `'${s.replace(/'/g, `'\\''`)}'`
function sh(cmd, cwd = home) {
  const r = spawnSync('bash', ['-c', cmd], { cwd, env: ENV, encoding: 'utf8' })
  if (r.status !== 0) throw new Error(`setup failed: ${cmd}\n${r.stderr}`)
  return r.stdout.trim()
}

fs.mkdirSync(ENV.TMPDIR, { recursive: true })
write(path.join(home, '.gitconfig'), `[user]\n\tname = ${gitName}\n\temail = ${gitEmail}\n[init]\n\tdefaultBranch = main\n[protocol "file"]\n\tallow = always\n[commit]\n\tgpgsign = false\n`)
write(path.join(bin, 'gh'), '#!/bin/sh\nexit 0\n')
fs.chmodSync(path.join(bin, 'gh'), 0o755)

const rule = n => `- Rule ${n} stands as first written.`
const text = lines => lines.join('\n') + '\n'
const base = Array.from({ length: 12 }, (_, i) => rule(i + 1))
const change = (lines, edits) => lines.flatMap((line, i) => (i + 1 in edits ? edits[i + 1] : [line]))
// What the other computer commits: rule 3 rewritten, a rule added after rule 8 and rule 11 removed.
const first = change(base, { 3: ['- Rule 3 as the other computer rewrote it.'] })
const pulled = change(first, { 8: [rule(8), '- A rule the other computer added.'], 11: [] })
// What a session adds on top without committing it: far from the pulled lines, and right beside them.
const apart = change(pulled, { 6: ['- Rule 6 as a session rewrote it.'] })
const beside = change(pulled, { 4: ['- Rule 4 as a session rewrote it.'], 9: ['- A rule the other computer added.', '- A rule a session added.'] })
const MESSAGE = 'Rewrite rule 6\n\nPrompts behind this commit, as given to Claude Code\n(model a-model, effort high):\n\n1.\n> rewrite rule 6\n'

// The seed holds the files of this work tree, with the sync.sh under test and a short rules file.
const seed = path.join(home, 'seed')
const listed = spawnSync('git', ['-C', ROOT, 'ls-files', '-z', '--cached', '--others', '--exclude-standard'], { encoding: 'utf8' })
for (const file of listed.stdout.split('\0').filter(Boolean)) {
  if (file === 'src/PROMPTS.md' || !/^(src\/|README\.md$|LICENSE)/.test(file) || !fs.existsSync(path.join(ROOT, file))) continue
  fs.mkdirSync(path.dirname(path.join(seed, file)), { recursive: true })
  fs.copyFileSync(path.join(ROOT, file), path.join(seed, file))
}
fs.copyFileSync(SYNC, path.join(seed, 'src/sync.sh'))
write(path.join(seed, GFILE), text(base))
sh(`git init -q ${q(seed)} && cd ${q(seed)} && git add -A && git commit -q -m seed && git clone -q --bare ${q(seed)} ${q(seed + '.git')}`)

let scenes = 0
// A remote, this computer's checkout and configuration directory after a first run, and the other computer's checkout.
function scene() {
  const dir = path.join(home, `scene-${++scenes}`)
  const s = { remote: path.join(dir, 'remote.git'), checkout: path.join(dir, 'checkout'), other: path.join(dir, 'other'), config: path.join(dir, 'config') }
  sh(`git clone -q --bare ${q(seed + '.git')} ${q(s.remote)} && git clone -q ${q(s.remote)} ${q(s.checkout)} && git clone -q ${q(s.remote)} ${q(s.other)}`)
  s.local = path.join(s.config, FILE)
  s.copy = path.join(s.checkout, GFILE)
  s.lock = path.join(s.checkout, '.git/sync.lock')
  s.first = sync(s)
  return s
}
function sync(s, args = [], env = {}) {
  const r = spawnSync('bash', [path.join(s.checkout, 'src/sync.sh'), ...args], { cwd: home, env: { ...ENV, CLAUDE_CONFIG_DIR: s.config, ...env }, encoding: 'utf8', timeout: 120000 })
  return { code: r.status, out: r.stdout, err: r.stderr }
}
const git = (s, cmd, dir = s.checkout) => sh(`git -C ${q(dir)} ${cmd}`)
// The file sync brings the other computer's file into the configuration directory.
const arrives = (s, lines) => write(s.local, text(lines))
// The other computer commits and pushes.
const pushes = (s, lines, file = FILE) => { write(path.join(s.other, inRepo(file)), text(lines)); git(s, `commit -q -am ${q('a commit of the other computer')}`, s.other); git(s, 'push -q', s.other) }
const pulledAll = s => git(s, 'rev-parse HEAD') === git(s, 'rev-parse HEAD', s.remote)
const installs = s => read(path.join(s.checkout, '.git/sync-installed.log')).split('\n').filter(l => l.endsWith(` ${s.local}`)).length
const refusedPull = r => /pull refused/.test(r.err)
const changedBoth = r => /changed both locally and in the pulled commits/.test(r.err)
// The state the file sync leaves when the other computer commits first: its file arrives, a run copies it into the
// checkout as a local change, and only then does the commit reach the remote.
function ahead(s, local, commits = [pulled]) {
  arrives(s, local)
  const copied = sync(s)
  const before = installs(s)
  for (const lines of commits) pushes(s, lines)
  const r = sync(s)
  return { ...r, copied: !refusedPull(copied) && read(s.copy) === text(local), kept: read(s.local) === text(local) && installs(s) === before && !fs.existsSync(s.lock) }
}

const suites = [
  ['sync.sh --commit and an open PR that links the checkout at an older commit', () => [
    ['leaves a link whose commit has the rules of the commit just pushed, so a push of other files edits no PR', () => {
      const s = scene(), stub = path.join(home, `gh-${scenes}`), old = git(s, 'rev-parse HEAD')
      write(path.join(stub, 'body'), `A change.\n\n\`\`\`\n${s.remote.replace(/\.git$/, '')}/tree/${old}/me\n\`\`\`\n`)
      write(path.join(stub, 'gh'), '#!/bin/sh\nd="$(dirname "$0")"\ncase "$1 $2" in\n  "api graphql") echo https://github.invalid/o/r/pull/1; base64 < "$d/body" | tr -d "\\n"; echo ;;\n  "pr view") : > "$d/viewed"; cat "$d/body" ;;\n  "pr edit") cat > "$d/edited" ;;\nesac\n')
      fs.chmodSync(path.join(stub, 'gh'), 0o755)
      fs.appendFileSync(path.join(s.checkout, 'README.md'), '\nA line a session added.\n')
      const r = sync(s, ['--commit', write(path.join(home, 'message'), MESSAGE), 'README.md'], { PATH: `${stub}:${ENV.PATH}` })
      return r.code === 0 && git(s, 'rev-parse HEAD', s.remote) !== old && !r.err.includes('re-pinned') &&
        !fs.existsSync(path.join(stub, 'edited')) && !fs.existsSync(path.join(stub, 'viewed')) && !/pinned before a change/.test(r.out)
    }],
    ['pins the link to the commit just pushed and writes the body back without the newlines gh adds', () => {
      const s = scene(), stub = path.join(home, `gh-${scenes}`), old = 'a'.repeat(40)
      const body = `A change.\n\n\`\`\`\n${s.remote.replace(/\.git$/, '')}/tree/${old}/me\n\`\`\`\n\nThe rest.`
      write(path.join(stub, 'body'), `${body}\n\n`)
      write(path.join(stub, 'gh'), '#!/bin/sh\nd="$(dirname "$0")"\ncase "$1 $2" in\n  "api graphql") echo https://github.invalid/o/r/pull/1; base64 < "$d/body" | tr -d "\\n"; echo ;;\n  "pr view") cat "$d/body"; echo ;;\n  "pr edit") cat > "$d/edited" ;;\nesac\n')
      fs.chmodSync(path.join(stub, 'gh'), 0o755)
      arrives(s, change(base, { 6: ['- Rule 6 as a session rewrote it.'] }))
      const r = sync(s, ['--commit', write(path.join(home, 'message'), MESSAGE), FILE], { PATH: `${stub}:${ENV.PATH}` })
      return r.code === 0 && r.err.includes('sync: re-pinned https://github.invalid/o/r/pull/1') && !/pinned before a change/.test(r.out) &&
        read(path.join(stub, 'edited')) === body.replace(old, git(s, 'rev-parse HEAD', s.remote))
    }],
  ]],

  ['a first run', () => {
    const s = scene()
    return [
      ['fills the configuration directory from the checkout', () => read(s.local) === text(base) && !refusedPull(s.first) && !fs.existsSync(s.lock)],
      ['copies a local change into the checkout', () => { arrives(s, apart); sync(s); return read(s.copy) === text(apart) && git(s, `status --porcelain -- ${GFILE}`) === `M ${GFILE}` }],
    ]
  }],

  ['a checkout whose .git cannot be written, as in the sandbox of the Bash tool', () => [
    ['stops at once, says why and copies nothing', () => {
      const s = scene(), dir = path.dirname(s.lock)
      arrives(s, apart)
      fs.chmodSync(dir, 0o555)
      const r = sync(s)
      fs.chmodSync(dir, 0o755)
      return r.code === 1 && /\.git is not writable/.test(r.err) && read(s.copy) === text(base)
    }],
  ]],

  ['the top of the repository, which holds only what GitHub reads there', () => [
    ['fails a run once a commit puts a file there, and names it', () => {
      const s = scene()
      write(path.join(s.other, 'notes.md'), 'a file at the top\n')
      git(s, `add notes.md && git -C ${q(s.other)} commit -q -m ${q('a file at the top')} && git -C ${q(s.other)} push -q`, s.other)
      const r = sync(s)
      return r.code === 1 && pulledAll(s) && /move these into src\//.test(r.err) && /^  notes\.md$/m.test(r.err) && !fs.existsSync(s.lock)
    }],
    ['moves a list file left there into src/', () => {
      // Built at run time, since the scan reads this file too.
      const s = scene(), term = ['a', 'term', 'to', 'deny'].join('-')
      write(path.join(s.checkout, 'sync-deny.txt'), `${term}\n`)
      const r = sync(s)
      return r.code === 0 && !fs.existsSync(path.join(s.checkout, 'sync-deny.txt')) &&
        read(path.join(s.checkout, 'src/sync-deny.txt')) === `${term}\n`
    }],
    ['rewrites a commit-msg hook that runs sync.sh from there', () => {
      const s = scene(), hook = write(path.join(s.checkout, '.git/hooks/commit-msg'), '#!/bin/sh\nexec "$HOME/Projects/setup/sync.sh" --check-message "$1"\n')
      fs.chmodSync(hook, 0o755)
      sync(s)
      return read(hook) === '#!/bin/sh\nexec "$HOME/Projects/setup/src/sync.sh" --check-message "$1"\n' && (fs.statSync(hook).mode & 0o111) !== 0
    }],
  ]],

  ['a pull that the checkout copy of a mirrored file stands in the way of', () => [
    ['runs when both copies hold the pulled version, and leaves the file clean', () => {
      const s = scene(), r = ahead(s, pulled)
      return r.copied && !refusedPull(r) && !changedBoth(r) && pulledAll(s) && git(s, 'status --porcelain') === '' && r.kept
    }],
    ['says which file it put back to HEAD', () => {
      const s = scene(), r = ahead(s, pulled)
      return r.out.includes(`sync: ${FILE} put back to HEAD for the pull`)
    }],
    ['copies back a hunk the local copy holds on top of the pulled commits', () => {
      const s = scene(), r = ahead(s, apart)
      return r.copied && !refusedPull(r) && !changedBoth(r) && pulledAll(s) && r.kept && read(s.copy) === text(apart) &&
        git(s, `diff --numstat HEAD -- ${GFILE}`) === `1\t1\t${GFILE}`
    }],
    ['copies back hunks that sit right beside the pulled lines', () => {
      const s = scene(), r = ahead(s, beside)
      return !refusedPull(r) && !changedBoth(r) && pulledAll(s) && r.kept && read(s.copy) === text(beside) &&
        git(s, `diff --numstat HEAD -- ${GFILE}`) === `2\t1\t${GFILE}`
    }],
    ['runs over two pulled commits', () => {
      const s = scene(), r = ahead(s, apart, [first, pulled])
      return !refusedPull(r) && !changedBoth(r) && pulledAll(s) && r.kept && read(s.copy) === text(apart)
    }],
    ['stops on a local copy that lacks the pulled change, and overwrites neither copy with the other', () => {
      const s = scene(), mine = change(base, { 6: ['- Rule 6 as a session rewrote it.'] }), r = ahead(s, mine)
      return r.code === 1 && changedBoth(r) && pulledAll(s) && r.kept && read(s.copy) === text(pulled)
    }],
    ['stops on a local copy that holds only the first of two pulled commits', () => {
      const s = scene(), r = ahead(s, change(first, { 6: ['- Rule 6 as a session rewrote it.'] }), [first, pulled])
      return r.code === 1 && changedBoth(r) && r.kept
    }],
    ['stops on a local copy that brings back a line the pull removed', () => {
      const s = scene(), r = ahead(s, change(pulled, { 12: [rule(11), rule(12)] }))
      return r.code === 1 && changedBoth(r) && r.kept
    }],
    ['runs in the same run when the local copy changed since HEAD and differs from the copy here, and ends clean', () => {
      const s = scene()
      arrives(s, first); sync(s); arrives(s, pulled); pushes(s, pulled)
      const r = sync(s)
      return r.code === 0 && !refusedPull(r) && !changedBoth(r) && pulledAll(s) && read(s.local) === text(pulled) &&
        git(s, 'status --porcelain') === '' && r.out.includes(`sync: ${FILE} took the local copy for the pull`)
    }],
    ['copies back a hunk the local copy holds on top, when it differed from the copy here', () => {
      const s = scene()
      arrives(s, first); sync(s); arrives(s, apart); pushes(s, pulled)
      const r = sync(s)
      return r.code === 0 && !refusedPull(r) && !changedBoth(r) && pulledAll(s) && read(s.local) === text(apart) &&
        read(s.copy) === text(apart) && git(s, `diff --numstat HEAD -- ${GFILE}`) === `1\t1\t${GFILE}`
    }],
    ['stays refused over a change made only in the copy here, its local copy still as committed', () => {
      const s = scene()
      write(s.copy, text(first)); pushes(s, pulled)
      const head = git(s, 'rev-parse HEAD'), r = sync(s)
      return r.code === 1 && refusedPull(r) && git(s, 'rev-parse HEAD') === head && read(s.copy) === text(first)
    }],
    ['stays refused when a file that is not mirrored is in the way too, and puts nothing back', () => {
      const s = scene()
      arrives(s, pulled); sync(s)
      fs.appendFileSync(path.join(s.checkout, 'README.md'), '\nA line a session added here.\n')
      fs.appendFileSync(path.join(s.other, 'README.md'), '\nA line the other computer added.\n')
      pushes(s, pulled)
      const r = sync(s)
      return r.code === 1 && refusedPull(r) && !pulledAll(s) && read(s.copy) === text(pulled) && read(s.local) === text(pulled) &&
        git(s, 'status --porcelain') === `M README.md\n M ${GFILE}` && !fs.existsSync(s.lock)
    }],
    ['stays refused when this checkout holds a commit the remote lacks', () => {
      const s = scene()
      arrives(s, pulled); sync(s)
      git(s, `commit -q --allow-empty -m ${q('a commit made here')}`)
      pushes(s, pulled)
      const r = sync(s)
      return r.code === 1 && refusedPull(r) && read(s.copy) === text(pulled) && read(s.local) === text(pulled)
    }],
    ['leaves out a mirrored file the remote deleted once the file sync removed it, and one the remote kept that no pull changed', () => {
      const s = scene(), gone = 'hooks/calendar-free-busy-only.sh', kept = 'hooks/check-not-piped.sh'
      fs.appendFileSync(path.join(s.checkout, 'README.md'), '\nA line a session added here.\n')
      fs.appendFileSync(path.join(s.other, 'README.md'), '\nA line the other computer added.\n')
      git(s, `rm -q ${inRepo(gone)}`, s.other); pushes(s, pulled)
      for (const file of [gone, kept]) fs.rmSync(path.join(s.config, file))
      const r = sync(s)
      return r.code === 1 && refusedPull(r) && r.out.includes(`sync: ${gone} is gone upstream`) &&
        r.out.includes(`so left out: ${kept}`) && !fs.existsSync(path.join(s.config, gone)) && !fs.existsSync(path.join(s.config, kept))
    }],
  ]],

  ['a pull that nothing stands in the way of', () => [
    ['copies in a local copy that holds the pulled change and a hunk on top of it', () => {
      const s = scene()
      pushes(s, pulled); arrives(s, beside)
      const r = sync(s)
      return !changedBoth(r) && pulledAll(s) && read(s.local) === text(beside) && read(s.copy) === text(beside)
    }],
    ['installs the pulled version over a local copy still as committed', () => {
      const s = scene()
      pushes(s, pulled)
      const r = sync(s)
      return !changedBoth(r) && pulledAll(s) && read(s.local) === text(pulled) && git(s, 'status --porcelain') === ''
    }],
    ['keeps a file deleted locally that the other computer has not committed yet, and names it', () => {
      const s = scene(), file = 'hooks/check-not-piped.sh'
      fs.rmSync(path.join(s.config, file))
      pushes(s, pulled)
      const r = sync(s), again = sync(s)
      return r.code === 0 && pulledAll(s) && r.out.includes(`so left out: ${file}`) && again.out.includes(`so left out: ${file}`) &&
        !fs.existsSync(path.join(s.config, file)) && fs.existsSync(path.join(s.checkout, inRepo(file))) && git(s, 'status --porcelain') === ''
    }],
    ['installs a file deleted locally once a pull changes it', () => {
      const s = scene(), file = 'hooks/check-not-piped.sh', lines = ['#!/bin/sh', 'echo the other computer rewrote this']
      fs.rmSync(path.join(s.config, file))
      pushes(s, lines, file)
      const r = sync(s)
      return pulledAll(s) && !r.out.includes('so left out') && read(path.join(s.config, file)) === text(lines)
    }],
    ['installs a file missing locally that the checkout holds uncommitted', () => {
      const s = scene(), file = 'hooks/check-not-piped.sh', lines = ['#!/bin/sh', 'echo a session wrote this in the checkout']
      fs.rmSync(path.join(s.config, file))
      write(path.join(s.checkout, inRepo(file)), text(lines))
      const r = sync(s)
      return !r.out.includes('so left out') && read(path.join(s.config, file)) === text(lines)
    }],
    ['stops on a local copy that changed without the pulled change', () => {
      const s = scene(), mine = change(base, { 6: ['- Rule 6 as a session rewrote it.'] })
      pushes(s, pulled); arrives(s, mine)
      const r = sync(s)
      return r.code === 1 && changedBoth(r) && read(s.local) === text(mine) && read(s.copy) === text(pulled)
    }],
  ]],

  ['a local change taken back before its commit', () => {
    const mine = change(base, { 6: ['- Rule 6 as a session rewrote it.'] })
    const commits = s => { git(s, "commit -q -am 'a commit made here'"); git(s, 'push -q') }
    return [
      ['takes it back in the checkout too, and names the blob that keeps it', () => {
        const s = scene()
        arrives(s, mine)
        const copied = sync(s) && read(s.copy) === text(mine)
        arrives(s, base)
        const r = sync(s), blob = /CLAUDE\.md was put back locally.* git blob ([0-9a-f]{40})/.exec(r.out)?.[1]
        return copied && r.code === 0 && read(s.local) === text(base) && git(s, 'status --porcelain') === '' &&
          git(s, `cat-file -p ${blob}`) === text(mine).trim()
      }],
      ['still installs an edit made in the checkout alone', () => {
        const s = scene()
        write(s.copy, text(mine))
        const r = sync(s)
        return r.code === 0 && /changed only in the checkout, installed locally/.test(r.out) && read(s.local) === text(mine)
      }],
      ['still installs an older version put back in the checkout after its commit', () => {
        const s = scene()
        arrives(s, mine); sync(s); commits(s)
        arrives(s, first); sync(s); commits(s)
        write(s.copy, text(mine))
        const r = sync(s)
        return r.code === 0 && read(s.local) === text(mine) && read(s.copy) === text(mine)
      }],
    ]
  }],

  ['sync.sh --commit after such a pull', () => [
    ['commits the session\'s own hunk on top of the pulled commits and leaves another session\'s in the work tree', () => {
      const s = scene(), own = change(base, { 6: ['- Rule 6 as a session rewrote it.'] })
      const both = change(apart, { 11: ['- Rule 10 as another session rewrote it.'] })
      const blob = lines => git(s, `hash-object -w ${q(write(path.join(home, 'blob'), text(lines)))}`)
      const records = path.join(s.checkout, '.git/own-hunks/s1')
      write(records, `${blob(base)} ${blob(own)} ${FILE}\n`)
      arrives(s, both); sync(s); pushes(s, pulled)
      const message = write(path.join(home, 'message'), MESSAGE)
      const r = sync(s, ['--commit', message, FILE], { CLAUDE_CODE_SESSION_ID: 's1' })
      return !refusedPull(r) && !changedBoth(r) && /pushed/.test(r.out) && pulledAll(s) &&
        git(s, `show HEAD:${GFILE}`, s.remote) === text(apart).trim() && git(s, 'log -1 --format=%s') === 'Rewrite rule 6' &&
        read(s.copy) === text(both) && read(s.local) === text(both) && git(s, `diff --numstat HEAD -- ${GFILE}`) === `1\t1\t${GFILE}` &&
        !fs.existsSync(records) && !fs.existsSync(s.lock)
    }],
  ]],

  ['sync.sh --commit with a message that has no prompts section', () => [
    ['stops before the sync, commits nothing and names the command that prints the section', () => {
      const s = scene()
      arrives(s, change(base, { 6: ['- Rule 6 as a session rewrote it.'] }))
      const r = sync(s, ['--commit', write(path.join(home, 'message'), 'Rewrite rule 6\n'), FILE])
      return r.code === 2 && /the message has no prompts section/.test(r.err) && /prompt-log\.sh print --commit/.test(r.err) &&
        git(s, `show HEAD:${GFILE}`, s.remote) === text(base).trim() && read(s.copy) === text(base) && !fs.existsSync(s.lock)
    }],
  ]],

  ['sync.sh --commit beside another session\'s edits of the same file', () => {
    const own = change(base, { 6: ['- Rule 6 as a session rewrote it.'] })
    const theirs = change(base, { 10: ['- Rule 10 as another session rewrote it.'] })
    const both = change(own, { 10: ['- Rule 10 as another session rewrote it.'] })
    const blob = (s, lines) => git(s, `hash-object -w ${q(write(path.join(home, 'blob'), text(lines)))}`)
    const record = (s, session, from, to) => {
      const file = path.join(s.checkout, '.git/own-hunks', session)
      fs.mkdirSync(path.dirname(file), { recursive: true })
      fs.appendFileSync(file, `${blob(s, from)} ${blob(s, to)} ${FILE}\n`)
    }
    // A tool call of session s2 that still runs and saw the file as it was at its start.
    const running = (s, seen) => write(path.join(s.checkout, '.git/own-hunks/pending/s2.toolu_x'),
      `${Math.floor(Date.now() / 1000)}\n${git(s, 'rev-parse HEAD')}\n${blob(s, seen)}\t${FILE}\t${s.local}\n`)
    const holding = lines => { const s = scene(); arrives(s, lines); sync(s); return s }
    const commit = s => sync(s, ['--commit', write(path.join(home, 'message'), MESSAGE), FILE], { CLAUDE_CODE_SESSION_ID: 's1' })
    const remote = s => git(s, `show HEAD:${GFILE}`, s.remote)
    const refused = (s, r, named = 'session s2') => r.code === 1 && r.err.includes(named) && /nothing committed/.test(r.err) &&
      remote(s) === text(base).trim() && read(s.copy) === read(s.local) && !fs.existsSync(s.lock)
    return [
      ['commits its own edit and leaves the edit the other session recorded in the work tree', () => {
        const s = holding(both)
        record(s, 's1', base, own); record(s, 's2', base, theirs)
        const r = commit(s)
        return r.code === 0 && remote(s) === text(own).trim() && read(s.copy) === text(both) && !/Could not access/.test(r.err)
      }],
      ['stops when a line of its own took the other session\'s edit, as one made while a long call of its own ran', () => {
        const s = holding(both)
        record(s, 's1', base, own); record(s, 's1', own, both); record(s, 's2', own, both)
        return refused(s, commit(s)) && fs.existsSync(path.join(s.checkout, '.git/own-hunks/s1'))
      }],
      ['stops on a file that goes in whole while the other session\'s edit of it waits uncommitted', () => {
        const s = holding(both)
        record(s, 's2', base, theirs)
        return refused(s, commit(s))
      }],
      ['takes a file whole once HEAD holds the edit the other session recorded', () => {
        const s = scene()
        pushes(s, theirs); sync(s); arrives(s, both); sync(s)
        record(s, 's2', base, theirs)
        const r = commit(s)
        return r.code === 0 && remote(s) === text(both).trim()
      }],
      ['stops on a file that goes in whole and changed since a running call of the other session began', () => {
        const s = holding(own)
        running(s, base)
        return refused(s, commit(s), '.git/own-hunks/pending/s2.toolu_x')
      }],
      ['takes a file whole while that call has seen it as it is', () => {
        const s = holding(own)
        running(s, own)
        const r = commit(s)
        return r.code === 0 && remote(s) === text(own).trim()
      }],
    ]
  }],

  ['sync.sh --commit and the dream simulation', () => {
    const s = scene(), dream = path.join(s.config, 'workflows/dream.js'), good = read(dream)
    const commit = () => sync(s, ['--commit', write(path.join(home, 'message'), MESSAGE), 'workflows/dream.js'])
    return [
      ['refuses workflows/dream.js while a check fails on it, with each failing check', () => {
        const old = git(s, 'rev-parse HEAD', s.remote)
        write(dream, good.replace('const OVERRUN = 1.5', 'const OVERRUN = 9'))
        const r = commit()
        return r.code !== 0 && r.err.includes('the dream simulation fails on') && /^\s*FAIL: /m.test(r.err) &&
          git(s, 'rev-parse HEAD', s.remote) === old
      }],
      ['commits it once the checks pass', () => {
        write(dream, `${good}// A line a session added.\n`)
        const r = commit()
        return r.code === 0 && git(s, 'show HEAD:src/workflows/dream.js', s.remote).endsWith('// A line a session added.')
      }],
    ]
  }],

  ['a mirror in a clone that hooks/share-memories.sh commits in too', () => {
    // A scene whose checkout lists a folder of a second clone in sync-mirrors.txt, as the shared library is.
    const mirrored = () => {
      const s = scene(), dir = path.dirname(s.checkout)
      s.mirrorRemote = path.join(dir, 'mirror.git'); s.mirror = path.join(dir, 'mirror'); s.peer = path.join(dir, 'mirror-peer')
      sh(`git init -q --bare ${q(s.mirrorRemote)} && git clone -q ${q(s.mirrorRemote)} ${q(s.mirror)} 2>/dev/null && cd ${q(s.mirror)} && git commit -q --allow-empty -m seed && git push -q -u origin main && git clone -q ${q(s.mirrorRemote)} ${q(s.peer)}`)
      write(path.join(s.checkout, 'src/sync-mirrors.txt'), `${s.mirror}/me\n`)
      s.mirrored = path.join(s.mirror, 'me', FILE)
      fs.mkdirSync(path.dirname(s.mirrored))
      s.cloneLock = path.join(s.mirror, '.git/claude-clone.lock')
      return s
    }
    const message = () => write(path.join(home, 'message'), MESSAGE)
    const own = change(base, { 6: ['- Rule 6 as a session rewrote it.'] })
    // The mirror holds what src/ holds at its top, so the README links there without src/.
    const mirroredReadme = s => read(path.join(s.checkout, 'README.md')).replaceAll('](src/', '](')
    return [
      ['copies into the mirror and lets the clone lock go', () => {
        const s = mirrored(), r = sync(s)
        return r.code === 0 && read(s.mirrored) === text(base) && !fs.existsSync(s.cloneLock) && !fs.existsSync(s.lock)
      }],
      ['copies src/ to the top of the mirror and the README with its links to src/ shortened', () => {
        const s = mirrored(), r = sync(s)
        return r.code === 0 && fs.existsSync(path.join(s.mirror, 'me/sync.sh')) && !fs.existsSync(path.join(s.mirror, 'me/src')) &&
          read(path.join(s.checkout, 'README.md')).includes('](src/') && read(path.join(s.mirror, 'me/README.md')) === mirroredReadme(s)
      }],
      ['waits while the hook holds the clone lock, then copies', () => {
        const s = mirrored()
        fs.mkdirSync(s.cloneLock)
        sh(`(sleep 2; rmdir ${q(s.cloneLock)}) > /dev/null 2>&1 &`)
        const start = Date.now(), r = sync(s)
        return r.code === 0 && Date.now() - start >= 1500 && read(s.mirrored) === text(base) && !fs.existsSync(s.cloneLock)
      }],
      ['stops on a rebase stopped halfway in the mirror, and copies nothing there', () => {
        const s = mirrored()
        sync(s)
        fs.mkdirSync(path.join(s.mirror, '.git/rebase-merge'))
        arrives(s, own)
        const r = sync(s)
        return r.code === 1 && /a rebase stopped halfway/.test(r.err) && read(s.mirrored) === text(base) && !fs.existsSync(s.cloneLock)
      }],
      ['under --commit, undoes a mirror rebase that stops, commits nothing there and lets the lock go', () => {
        const s = mirrored()
        sync(s)
        git(s, `add -A && git -C ${q(s.mirror)} commit -q -m ${q('the first copy')}`, s.mirror)
        write(path.join(s.mirror, 'me/notes.md'), 'a line committed here\n')
        git(s, `add -A && git -C ${q(s.mirror)} commit -q -m ${q('a commit made here')}`, s.mirror)
        write(path.join(s.peer, 'me/notes.md'), 'a line the hook pushed from elsewhere\n')
        git(s, `add -A && git -C ${q(s.peer)} commit -q -m ${q('a commit pushed meanwhile')} && git -C ${q(s.peer)} push -q`, s.peer)
        const head = git(s, 'rev-parse HEAD', s.mirror)
        arrives(s, own)
        const r = sync(s, ['--commit', message(), FILE])
        return r.code === 1 && /stopped in .* and is undone/.test(r.err) && git(s, `show HEAD:${GFILE}`, s.remote) === text(own).trim() &&
          git(s, 'rev-parse HEAD', s.mirror) === head && !fs.existsSync(path.join(s.mirror, '.git/rebase-merge')) && !fs.existsSync(s.cloneLock) &&
          read(s.mirrored) === text(own)
      }],
      ['under --commit, gets past an untracked copy of a file the other computer pushed to the mirror first', () => {
        const s = mirrored()
        sync(s)
        git(s, `add -A -- . ':!me/README.md' && git -C ${q(s.mirror)} commit -q -m ${q('the first copy')} && git -C ${q(s.mirror)} push -q`, s.mirror)
        git(s, 'pull -q', s.peer)
        write(path.join(s.peer, 'me/README.md'), mirroredReadme(s))
        git(s, `add -A && git -C ${q(s.peer)} commit -q -m ${q('a new file the other computer pushed first')} && git -C ${q(s.peer)} push -q`, s.peer)
        arrives(s, own)
        const r = sync(s, ['--commit', message(), FILE])
        return r.code === 0 && /pushed in /.test(r.out) && git(s, `show HEAD:me/${FILE}`, s.mirror) === text(own).trim() &&
          git(s, 'status --porcelain', s.mirror) === '' && git(s, 'stash list', s.mirror) === '' && !fs.existsSync(s.cloneLock)
      }],
      ['under --commit, leaves no stash behind when the fetched commits changed lines that a copy changes too', () => {
        const s = mirrored()
        sync(s)
        git(s, `add -A && git -C ${q(s.mirror)} commit -q -m ${q('the first copy')} && git -C ${q(s.mirror)} push -q`, s.mirror)
        git(s, 'pull -q', s.peer)
        fs.appendFileSync(path.join(s.peer, 'me/README.md'), '\nA line the other computer added.\n')
        git(s, `commit -q -am ${q('a change the other computer pushed first')} && git -C ${q(s.peer)} push -q`, s.peer)
        fs.appendFileSync(path.join(s.checkout, 'README.md'), '\nA line a session added here.\n')
        arrives(s, own)
        const r = sync(s, ['--commit', message(), FILE])
        return r.code === 0 && git(s, `show HEAD:me/${FILE}`, s.mirror) === text(own).trim() && git(s, 'stash list', s.mirror) === '' &&
          read(path.join(s.mirror, 'me/README.md')) === mirroredReadme(s) &&
          git(s, 'status --porcelain', s.mirror) === 'M me/README.md' && !fs.existsSync(s.cloneLock)
      }],
      ['leaves a link of an open PR to the mirror while the rules there stand, and pins it once they change', () => {
        const s = mirrored(), stub = path.join(home, `gh-${scenes}`), url = s.mirrorRemote.replace(/\.git$/, '')
        sync(s)
        git(s, `add -A && git -C ${q(s.mirror)} commit -q -m ${q('the first copy')} && git -C ${q(s.mirror)} push -q`, s.mirror)
        const old = git(s, 'rev-parse HEAD', s.mirrorRemote), body = `A change.\n\n${url}/tree/${old}/me\n`
        write(path.join(stub, 'body'), body)
        write(path.join(stub, 'gh'), '#!/bin/sh\nd="$(dirname "$0")"\ncase "$1 $2" in\n  "api graphql") echo https://github.invalid/o/r/pull/1; base64 < "$d/body" | tr -d "\\n"; echo ;;\n  "pr view") cat "$d/body" ;;\n  "pr edit") cat > "$d/edited" ;;\nesac\n')
        fs.chmodSync(path.join(stub, 'gh'), 0o755)
        const commit = file => sync(s, ['--commit', message(), file], { PATH: `${stub}:${ENV.PATH}` })
        fs.appendFileSync(path.join(s.checkout, 'README.md'), '\nA line a session added.\n')
        const other = commit('README.md'), left = !fs.existsSync(path.join(stub, 'edited')), moved = git(s, 'rev-parse HEAD', s.mirrorRemote) !== old
        arrives(s, own)
        const rules = commit(FILE)
        return other.code === 0 && moved && left && !/pinned before a change/.test(other.out) && rules.code === 0 &&
          read(path.join(stub, 'edited')) === body.replace(old, git(s, 'rev-parse HEAD', s.mirrorRemote)).trimEnd()
      }],
    ]
  }],
]

let failed = 0
let total = 0
for (const [name, make] of suites) {
  console.log(`== ${name}`)
  let checks = []
  try { checks = make() } catch (e) { checks = [['sets up', () => { throw e }]] }
  for (const [desc, check] of checks) {
    let pass = false, note = ''
    try { pass = Boolean(check()) } catch (e) { note = `\n    ${String(e.message).split('\n').join('\n    ')}` }
    total++
    if (!pass) failed++
    console.log(`  ${pass ? 'PASS' : 'FAIL'}: ${desc}${note}`)
  }
}
fs.rmSync(home, { recursive: true, force: true })
console.log(failed ? `${failed} of ${total} checks failed` : `all ${total} checks passed`)
process.exit(failed ? 1 : 0)
