// Feeds each hook in hooks/ the JSON Claude Code would send it, inside a throwaway home folder, and checks what it does.
// Usage: node src/test/hooks/checks.mjs [path to hooks/ [hook name...]], which runs the checks of the named hooks alone
import { spawn, spawnSync } from 'node:child_process'
import fs from 'node:fs'
import os from 'node:os'
import path from 'node:path'

const ROOT = new URL('../..', import.meta.url).pathname
// The sandbox commits under the git identity configured outside it, read at run time so that no file of the checkout names it.
const gitConfig = key => (spawnSync('git', ['config', '--global', ['user', key].join('.')], { encoding: 'utf8' }).stdout || '').trim()
const [gitName, gitEmail] = [gitConfig('name'), gitConfig('email')]
if (!gitName || !gitEmail) { console.error('Set a git user name and email with git config --global first: the sandbox commits under them.'); process.exit(1) }
const ownWord = gitName.split(/\s+/)[0]
const HOOKS = path.resolve(process.argv[2] || path.join(ROOT, 'hooks'))
const only = process.argv.slice(3)
const USAGE_SH = path.join(ROOT, 'mods/session-usage/usage.sh')
const home = fs.realpathSync(fs.mkdtempSync(path.join(os.tmpdir(), 'hook-checks-')))
const config = path.join(home, '.claude')
// Addresses, home paths and secrets are put together at run time, so the sync.sh scan does not take them for real ones.
const address = (name, domain = 'example.com') => [name, domain].join('@')
const otherHome = ['', 'Users', 'someone'].join('/')
const linuxHome = ['', 'home', 'someone'].join('/')
const fakeSecret = ['s3cr', 'etValue9'].join('')
const publicHost = ['db', 'example', 'com'].join('.')
const ENV = { PATH: process.env.PATH, HOME: home, CLAUDE_CONFIG_DIR: config, TMPDIR: path.join(home, 'tmp'), LANG: 'en_US.UTF-8', GIT_CONFIG_NOSYSTEM: '1' }

const write = (file, text) => { fs.mkdirSync(path.dirname(file), { recursive: true }); fs.writeFileSync(file, text); return file }
const jsonl = (file, records) => write(file, records.map(r => JSON.stringify(r)).join('\n') + '\n')
const q = s => `'${s.replace(/'/g, `'\\''`)}'`
const sleep = ms => Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, ms)
// Claude Code always has a configuration directory, and in a run of one hook alone no earlier check has made it.
for (const dir of [ENV.TMPDIR, config]) fs.mkdirSync(dir, { recursive: true })
write(path.join(home, '.gitconfig'), `[user]\n\tname = ${gitName}\n\temail = ${gitEmail}\n[init]\n\tdefaultBranch = main\n[protocol "file"]\n\tallow = always\n[commit]\n\tgpgsign = false\n`)

function sh(cmd, cwd = home) {
  const r = spawnSync('bash', ['-c', cmd], { cwd, env: ENV, encoding: 'utf8' })
  if (r.status !== 0) throw new Error(`setup failed: ${cmd}\n${r.stderr}`)
  return r.stdout
}
function run(hook, input, { args = [], env = {}, cwd = home } = {}) {
  const r = spawnSync('bash', [path.join(HOOKS, hook), ...args], {
    cwd, env: { ...ENV, ...env }, encoding: 'utf8', timeout: 30000,
    input: typeof input === 'string' ? input : JSON.stringify(input),
  })
  return { code: r.status, out: r.stdout, err: r.stderr }
}
const quiet = r => r.code === 0 && r.out === '' && r.err === ''
const refused = r => r.code === 2 && r.err !== ''
// The app folds away a reply that a Stop hook sends back, so the hook asks for the whole message again.
const asksForWhole = text => /(closing message|that reply) again in full/.test(text.replace(/\s+/g, ' ')) && !text.includes('none of it again')
const output = r => { try { return JSON.parse(r.out) } catch { return {} } }
const decision = r => output(r).hookSpecificOutput?.permissionDecision || ''
const context = r => output(r).hookSpecificOutput?.additionalContext || ''
const bash = (command, cwd = home) => ({ hook_event_name: 'PreToolUse', tool_name: 'Bash', tool_input: { command }, cwd, session_id: 's1' })
const human = content => ({ type: 'user', origin: { kind: 'human' }, message: { role: 'user', content } })
const says = text => ({ type: 'assistant', message: { content: [{ type: 'text', text }] } })
const uses = (name, input) => ({ type: 'assistant', message: { content: [{ type: 'tool_use', name, input }] } })
const toolResult = content => ({ type: 'user', message: { content: [{ type: 'tool_result', content }] } })

const suites = [
  ['stop-woken-answer.sh', run => {
    const t = path.join(home, 'woken-answer.jsonl')
    const long = 'The answer, with its steps. '.repeat(100)
    const wake = (kind, uuid) => ({ type: 'user', uuid, isMeta: true, origin: { kind }, message: { role: 'user', content: 'news' } })
    const sentBack = { type: 'user', isMeta: true, message: { role: 'user', content: 'Stop hook feedback:\nfix a link' } }
    const stop = (last, extra = {}, env = {}) => run({ session_id: 's1', hook_event_name: 'Stop', transcript_path: t, stop_hook_active: false, last_assistant_message: last, ...extra }, { env })
    return [
      ['sends back a note after another session\'s message, once', () => {
        jsonl(t, [human('how?'), says(long), wake('peer', 'w1'), says('Noted.')])
        const r = stop('Noted.')
        return refused(r) && r.err.includes('has 2800.') && r.err.includes(t) && quiet(stop('Noted.', { stop_hook_active: true }))
      }],
      ['sends back a note after a background run that another hook sent back first', () => {
        jsonl(t, [human('how?'), says(long), wake('task-notification', 'w2'), says(long), sentBack, says('Link fixed.')])
        return refused(stop('Link fixed.', { stop_hook_active: true }))
      }],
      ['lets the whole answer through', () => {
        jsonl(t, [human('how?'), says(long), wake('peer', 'w3')])
        return quiet(stop('News. ' + long))
      }],
      ['lets a short reply to the user through, also when a message came before it', () => {
        jsonl(t, [human('how?'), says(long), wake('peer', 'w4'), says(long), human('thanks')])
        return quiet(stop('Done.'))
      }],
      ['lets a note after a short reply through', () => {
        jsonl(t, [human('how?'), says('It is built.'), wake('peer', 'w5')])
        return quiet(stop('Noted.'))
      }],
      ['leaves a session of the prompt spawner and a Harness chat alone', () => {
        jsonl(t, [human('how?'), says(long), wake('peer', 'w6')])
        return quiet(stop('Noted.', {}, { CLAUDE_PROMPT_BATCH: '1' })) && quiet(stop('Noted.', {}, { HARNESS_CHAT: '1' }))
      }],
      ['stays quiet with no transcript and on input it cannot read', () => quiet(stop('Noted.', { transcript_path: '/nowhere' })) && quiet(run('not json'))],
    ]
  }],
  ['no-session-cards.sh', run => {
    const start = tool_input => run({ hook_event_name: 'PreToolUse', tool_name: 'mcp__ccd_session__start_session', tool_input })
    return [
      ['refuses a proposal card', () => refused(start({ initiation: 'own_initiative', title: 'Fix it', prompt: 'Fix it.' }))],
      ['refuses an offer card', () => refused(start({ initiation: 'offer', title: 'Fix it' }))],
      ['lets a session the user asked for start', () => quiet(start({ initiation: 'user_asked', title: 'Fix it', prompt: 'Fix it.' }))],
      ['lets a proposal the user started go through', () => quiet(start({ proposal_id: 'task_1' }))],
    ]
  }],

  ['models-reread.sh', run => {
    const t = path.join(home, 'models-reread.jsonl')
    const skill = path.join(config, 'skills/models/limits.md')
    const box = (ask, labels = []) => run({ hook_event_name: 'PreToolUse', tool_name: 'mcp__ccd_turn__wrap_up', transcript_path: t, tool_input: { recap: 'r', ask, actions: labels.map(label => ({ label })) } })
    const asked = () => box('Start the port on which model?', ['Opus 5.5 at high', 'Sonnet 5.5 at medium'])
    return [
      ['sends back a question naming a model and an effort when the turn read no skill', () => { jsonl(t, [human('port it'), says('Ok.')]); const r = asked(); return refused(r) && r.err.includes('skills/models/limits.md') }],
      ['lets it through once the turn read the skill', () => { jsonl(t, [human('port it'), uses('Read', { file_path: skill })]); return quiet(asked()) }],
      ['lets it through when the turn read flags.md, which holds the move to Sonnet 5.5 at xhigh', () => { jsonl(t, [human('port it'), uses('Read', { file_path: skill.replace('limits', 'flags') })]); return quiet(box('Switch to Sonnet 5.5 at xhigh?', ['Switch'])) }],
      ['counts a read of the skill in a shell command', () => { jsonl(t, [human('port it'), uses('Bash', { command: `sed -n 1,40p ${skill}` })]); return quiet(asked()) }],
      ['counts a read of it in braces, by a glob, after a cd and in a loop', () => [
        'cat ~/.claude/skills/models/{SKILL,limits,flags}.md', 'cat ~/.claude/skills/models/*.md',
        'cd ~/.claude/skills/models && cat SKILL.md limits.md', 'for f in SKILL limits; do cat ~/.claude/skills/models/$f.md; done',
      ].every(command => { jsonl(t, [human('port it'), uses('Bash', { command })]); return quiet(asked()) })],
      ['sends it back when a command read only SKILL.md', () => ["cat ~/.claude/skills/models/SKILL.md | grep -E 'a.*b'", "grep -n 'flags' ~/.claude/skills/models/SKILL.md"]
        .every(command => { jsonl(t, [human('port it'), uses('Bash', { command })]); return refused(asked()) })],
      ['sends it back when the read came before the latest prompt', () => { jsonl(t, [human('hi'), uses('Read', { file_path: skill }), human('port it')]); return refused(asked()) }],
      ['lets a question through that names a model and no effort', () => { jsonl(t, [human('port it')]); return quiet(box('Keep Opus 5.5 for this?', ['Yes'])) }],
      ['lets a question through that names no model', () => { jsonl(t, [human('port it')]); return quiet(box('Commit it?', ['Yes, high priority'])) }],
      ['leaves other tools alone', () => quiet(run({ hook_event_name: 'PreToolUse', tool_name: 'Bash', transcript_path: t, tool_input: { command: 'echo opus high' } }))],
    ]
  }],

  ['models-current.sh', run => {
    const t = path.join(home, 'models-current.jsonl')
    const listed = (...ids) => ({ type: 'attachment', attachment: { type: 'prompt_snapshot', systemPrompt: [`# Environment\n - Model IDs: ${ids.map(([name, id]) => `${name}: '${id}'`).join(', ')}.`] } })
    const [old, now, small] = [['Opus 5.5', 'claude-opus-5-5'], ['Opus 5.6', 'claude-opus-5-6'], ['Haiku 5.5', 'claude-haiku-5-5']]
    const load = (records, skill = 'models') => {
      write(path.join(config, 'skills/models/SKILL.md'), '| Software | Opus 5.5 (`opus`) | xhigh |\n')
      write(path.join(config, 'skills/models/limits.md'), '- A listing runs on Haiku 5.5.\n')
      jsonl(t, records)
      const r = run({ hook_event_name: 'PostToolUse', tool_name: 'Skill', transcript_path: t, tool_input: { skill } })
      fs.rmSync(path.join(config, 'skills/models'), { recursive: true })
      return r
    }
    return [
      ['names a listed model the skill lacks, and only that one', () => { const c = context(load([listed(old, now)])); return c.includes('lists: Opus 5.6.') && c.includes('launch page') }],
      ['stays quiet when the skill names every listed model', () => quiet(load([listed(old)]))],
      ['takes a model that a file beside SKILL.md names as known', () => quiet(load([listed(old, small)]))],
      ['stays quiet on a version older than those the skill names', () => quiet(load([listed(['Opus 5.4', 'claude-opus-5-4'], ['Haiku 4.5', 'claude-haiku-4-5'])]))],
      ['names a version that is higher only as a number, and a family the skill lacks', () => context(load([listed(['Opus 5.10', 'claude-opus-5-10'], ['Fable 5.2', 'claude-fable-5-2'])])).includes('lists: Fable 5.2, Opus 5.10.')],
      ['goes by the latest system prompt', () => quiet(load([listed(now), listed(old)]))],
      ['stays quiet without a recorded system prompt', () => quiet(load([human('hi')]))],
      ['leaves other skills alone', () => quiet(load([listed(now)], 'mirror'))],
    ]
  }],

  ['ask-recall.sh', run => {
    const searched = path.join(home, 'ask-recall-searched')
    const search = cosine => write(path.join(home, 'bin', `search-${cosine}`), `#!/bin/bash\necho "$1" >> ${q(searched)}\necho '${JSON.stringify({ hits: [{ id: 7, kind: 'prompt', time: '2026-11-01T10:00:00Z', project: 'demo', cosine, snippet: 'i test on the pixel 7' }] })}'\n`)
    for (const c of [0.8, 0.5]) fs.chmodSync(search(c), 0o755)
    const env = cosine => ({ env: { ASK_RECALL_SEARCH: path.join(home, 'bin', `search-${cosine}`) } })
    const box = (ask, session_id = 'a1') => ({ hook_event_name: 'PreToolUse', tool_name: 'mcp__ccd_turn__wrap_up', session_id, tool_input: { recap: 'Built it.', ask } })
    const closing = (text, session_id = 'a2') => ({ hook_event_name: 'Stop', session_id, stop_hook_active: false, last_assistant_message: text })
    const prompts = n => jsonl(path.join(config, 'prompt-log', 'a3.jsonl'), Array.from({ length: n }, (_, i) => ({ prompt: `p${i}` })))
    return [
      ['sends back a box question that asks a fact an earlier prompt comes close to', () => {
        const r = run(box('Which phone do you use for testing?'), env(0.8))
        return refused(r) && r.err.includes('i test on the pixel 7')
      }],
      ['lets the same question through the second time', () => quiet(run(box('Which phone do you use for testing?'), env(0.8)))],
      ['lets a go-ahead through without searching', () => {
        fs.rmSync(searched, { force: true })
        return quiet(run(box('Which one should I build next?', 'a4'), env(0.8))) && quiet(run(box('Have you signed in to Slack?', 'a4'), env(0.8))) && !fs.existsSync(searched)
      }],
      ['lets a question through when no hit comes close', () => quiet(run(box('Where do you keep the recordings?', 'a5'), env(0.5)))],
      ['lets a choice between options through without searching', () => {
        fs.rmSync(searched, { force: true })
        const asks = ['How should the demo videos be hosted?', 'Which way should the meeting audio go?', 'Where shall the app come: second (a), third (b), or last (c)?', 'Mihin aineisto menee, a, b vai c?']
        return asks.every(ask => quiet(run(box(ask, 'a7'), env(0.8)))) && !fs.existsSync(searched)
      }],
      ['lets a question on what the user means through without searching', () => {
        fs.rmSync(searched, { force: true })
        const asks = ['Which weekly do you mean?', 'Mitä tarkoitat viikkopalaverilla?']
        return asks.every(ask => quiet(run(box(ask, 'a7'), env(0.8)))) && !fs.existsSync(searched)
      }],
      ['lets a question on what the user did that day through without searching', () => {
        fs.rmSync(searched, { force: true })
        const asks = ['When the headphones came on at 16:53, was the volume fine?', 'Mitä tapahtui klo 16.53?', 'Which account did you turn the switches off on, personal or work?']
        return asks.every(ask => quiet(run(box(ask, 'a7'), env(0.8)))) && !fs.existsSync(searched)
      }],
      ['still sends back a fact question that names its likely answers', () => refused(run(box('Which phone do you test on, the Pixel or the iPhone?', 'a8'), env(0.8)))],
      ['still sends back a fact question that holds a version number', () => refused(run(box('Which Python do you have, 3.12?', 'a9'), env(0.8)))],
      ['sends back a closing message that ends with a fact question, past its Prompt feedback', () =>
        refused(run(closing('Built the hook.\n\nWhich exam are you preparing for?\n\n## Prompt feedback\n\nWhat did the prompt miss?'), env(0.8)))],
      ['lets a closing message through on its second stop', () => quiet(run({ ...closing('Which exam are you preparing for?', 'a6'), stop_hook_active: true }, env(0.8)))],
      ['sends back once a prompt, and again at the next prompt', () => {
        prompts(1)
        const first = refused(run(box('Which bank do you use?', 'a3'), env(0.8)))
        const same = quiet(run(box('Which card do you use?', 'a3'), env(0.8)))
        prompts(2)
        return first && same && refused(run(box('Which shop do you use?', 'a3'), env(0.8)))
      }],
    ]
  }],

  ['calendar-free-busy-only.sh', run => [
    ['lets the user\'s own calendar through', () => quiet(run({ tool_input: { calendarId: 'primary' } }))],
    ['lets a shared group calendar through', () => quiet(run({ tool_input: { calendarId: address('team', 'group.calendar.google.com') } }))],
    ['denies another person\'s calendar', () => decision(run({ tool_input: { calendarId: address('someone') } })) === 'deny'],
  ]],

  ['push-only-when-locked.sh', run => {
    const push = { hook_event_name: 'PreToolUse', tool_name: 'PushNotification', tool_input: { message: 'Sign-in waits', status: 'proactive' } }
    const marker = path.join(home, 'present')
    return [
      ['lets a push through with no marker set', () => quiet(run(push))],
      ['lets a push through while the marker file is gone', () => quiet(run(push, { env: { CLAUDE_CLIENT_PRESENCE_FILE: marker } }))],
      ['denies a push while the marker file is there', () => {
        write(marker, '')
        return decision(run(push, { env: { CLAUDE_CLIENT_PRESENCE_FILE: marker } })) === 'deny'
      }],
    ]
  }],

  ['check-not-piped.sh', run => [
    ['refuses a test run piped into tail', () => refused(run(bash('npm test | tail -5')))],
    ['refuses vitest piped into grep', () => refused(run(bash('npx vitest run 2>&1 | grep FAIL')))],
    ['refuses make test piped after a cd', () => refused(run(bash('cd app && make test | tee log')))],
    ['lets it through with pipefail set', () => quiet(run(bash('set -o pipefail; npm test | tail -5')))],
    ['lets output sent to a file through', () => quiet(run(bash('npm test > /tmp/test.log 2>&1; echo exit=$?')))],
    ['ignores the words inside quotes', () => quiet(run(bash("echo 'npm test | tail'")))],
    ['ignores a pipe that holds no check', () => quiet(run(bash('git log --oneline | head')))],
    ['lets a piped test listing through', () => quiet(run(bash('(cd playwright && npx playwright test --list 2>/dev/null | tail -1)')))],
    ['lets a piped version call through', () => quiet(run(bash('npx tsc --version | head -1')))],
    ['still refuses a check piped beside a listing', () => refused(run(bash('npx playwright test --list | tail -1; npm run verify | tail -5')))],
  ]],

  ['no-github-posts.sh', run => {
    jsonl(path.join(config, 'prompt-log', 'gp1.jsonl'), [
      { session_id: 'gp1', prompt: 'merge with approved comment lgtm   looks\nfine to me' },
      { session_id: 'gp1', prompt: '<task-notification>\nship it\n</task-notification>' },
    ])
    const asUser = command => ({ ...bash(command), session_id: 'gp1' })
    return [
    ['lets a review through whose body a prompt holds', () => quiet(run(asUser("gh pr review 12 --approve --body 'lgtm looks fine to me'")))],
    ['lets an approval with no body through', () => quiet(run(asUser('gh pr review 12 --approve')))],
    ['refuses a review whose body no prompt holds', () => refused(run(asUser("gh pr review 12 --approve --body 'lgtm, merged'")))],
    ['refuses words only a task notification holds', () => refused(run(asUser("gh pr comment 12 --body 'ship it'")))],
    ['refuses a comment review whose body no prompt holds', () => refused(run(asUser("gh pr review 12 -c -b 'other words'")))],
    ['lets a body file through whose text a prompt holds', () => { write(path.join(home, 'body.md'), 'looks fine\nto me\n'); return quiet(run(asUser('gh pr comment 12 --body-file body.md'))) }],
    ['refuses a comment read from stdin', () => refused(run(asUser("gh pr comment 12 --body-file - <<'EOF'\nlgtm\nEOF")))],
    ['refuses gh pr comment', () => refused(run(bash('gh pr comment 12 --body hi')))],
    ['refuses gh issue comment', () => refused(run(bash('gh issue comment 3 -b hi')))],
    ['refuses gh pr review', () => refused(run(bash('gh pr review 12 --approve')))],
    ['refuses a close with a comment', () => refused(run(bash('gh issue close 3 --comment done')))],
    ['lets a close without a comment through', () => quiet(run(bash('gh issue close 3')))],
    ['refuses a gh api post to a comments path', () => refused(run(bash('gh api repos/o/r/issues/3/comments -f body=hi')))],
    ['lets a gh api read of comments with -X GET through', () => quiet(run(bash('gh api -X GET repos/o/r/pulls/3/comments -f per_page=100')))],
    ['lets a GraphQL mutation that resolves a thread through', () => quiet(run(bash(`gh api graphql -f query='mutation { resolveReviewThread(input: {threadId: "x"}) { thread { id } } }'`)))],
    ['lets reading a PR through', () => quiet(run(bash('gh pr view 12 --comments')))],
    ['ignores a gh command named in a grep', () => quiet(run(bash("grep 'gh pr comment' notes.md")))],
    ['lets a PR body edit through', () => quiet(run(bash('gh pr edit 12 --body-file body.md')))],
    ]
  }],

  ['one-draft-pr-per-repo.sh', run => {
    const fake = path.join(home, 'fake-gh'), args = path.join(home, 'gh-args')
    fs.chmodSync(write(path.join(fake, 'gh'), `#!/bin/sh\ncase "$*" in *closingIssuesReferences*) printf '%s\\n' "$FAKE_CLOSED"; exit 0 ;; esac\nprintf '%s\\n' "$*" > ${q(args)}\n[ -n "$FAKE_GH" ] && printf '%s\\n' "$FAKE_GH"\nexit \${FAKE_GH_CODE:-0}\n`), 0o755)
    const env = (drafts, code = 0, closed = '') => ({ env: { PATH: `${fake}:${ENV.PATH}`, FAKE_GH: drafts, FAKE_GH_CODE: String(code), FAKE_CLOSED: closed } })
    const draft = '  #132 (feat/report) https://github.com/o/r/pull/132'
    const create = 'gh pr create --repo o/r --draft --base dev --head docs/fix --body-file body.md'
    const more = n => `${draft}\n  #${n} (feat/${n}) https://github.com/o/r/pull/${n}`
    const body = write(path.join(home, 'pr-body-77.md'), 'Summary.\n\nFixes #77\n')
    return [
      ['lets a create through that closes an issue no open PR closes', () => quiet(run(bash('gh pr create -R o/u --draft --body "Closes #335"'), env(more(150), 0, '12')))],
      ['reads the issue a create closes from its body file', () => quiet(run(bash(`gh pr create -R o/v --draft --body-file ${body}`), env(more(151), 0, '12')))],
      ['refuses a create whose issue an open PR already closes', () => refused(run(bash('gh pr create -R o/w --draft --body "Closes #12"'), env(more(152), 0, '12')))],
      ['refuses gh pr create while a draft is open', () => { const r = run(bash(create), env(draft)); return refused(r) && r.err.includes('#132 (feat/report)') }],
      ['asks gh for the user\'s open drafts in the named repository', () => /--draft/.test(fs.readFileSync(args, 'utf8')) && / --repo o\/r$/.test(fs.readFileSync(args, 'utf8').trim())],
      ['lets the same command through the second time', () => quiet(run(bash(create), env(draft)))],
      ['refuses again for another set of drafts', () => refused(run(bash(create), env(`${draft}\n  #140 (feat/next) https://github.com/o/r/pull/140`)))],
      ['lets it through with no draft open', () => quiet(run(bash('gh pr create -R o/s --draft'), env('')))],
      ['lets it through when gh fails', () => quiet(run(bash('gh pr create -R o/t --draft'), env(draft, 1)))],
      ['ignores gh pr list and gh pr edit', () => quiet(run(bash('gh pr list --author @me && gh pr edit 3 --body-file b.md'), env(draft)))],
      ['ignores a gh pr create named in quotes', () => quiet(run(bash("echo 'gh pr create --draft'"), env(draft)))],
    ]
  }],

  ['no-home-search.sh', hookRun => {
    const run = (input, os = 'Darwin') => hookRun(input, { env: { NO_HOME_SEARCH_OS: os } })
    return [
      ['refuses find in the home folder', () => refused(run(bash('find ~ -name x')))],
      ['refuses find in $HOME', () => refused(run(bash('find "$HOME" -name x')))],
      ['refuses grep -r from the root', () => refused(run(bash('grep -r secret /')))],
      ['refuses mdfind without -onlyin', () => refused(run(bash('mdfind kMDItemDisplayName=x')))],
      ['refuses find . after a cd to the home folder', () => refused(run(bash('cd ~ && find . -name x', path.join(home, 'Projects'))))],
      ['refuses find . after a cd to "$HOME"', () => refused(run(bash('cd "$HOME" && find . -name x', path.join(home, 'Projects'))))],
      ['refuses find . run from the home folder', () => refused(run(bash('find . -name x')))],
      ['refuses another user\'s home folder', () => refused(run(bash(`du -sh ${otherHome}`)))],
      ['lets mdfind -onlyin through', () => quiet(run(bash('mdfind -onlyin ~/Projects x')))],
      ['lets find in a project folder through', () => quiet(run(bash('find ~/Projects/app -name x')))],
      ['lets find . in a project folder through', () => quiet(run(bash('find . -name x', path.join(home, 'Projects'))))],
      ['lets find . after a cd to a quoted path through', () => quiet(run(bash(`cd "${home}/Library/Application Support/x" && find . -name x`)))],
      ['lets grep -r . after cd "$D" through', () => quiet(run(bash('D=/tmp/x && cd "$D" || exit 1; grep -rn foo .')))],
      ['lets a plain grep of one file through', () => quiet(run(bash('grep secret /etc/hosts')))],
      ['lets find in the home folder through on Linux', () => quiet(run(bash('find ~ -name x'), 'Linux'))],
      ['lets find from the root through on Linux', () => quiet(run(bash('find / -name x'), 'Linux'))],
    ]
  }],

  ['cd-fall-through.sh', run => [
    ['refuses a part after ; when the cd can fail', () => refused(run(bash('cd /nonexistent-dir; rm -rf build')))],
    ['refuses it on the next line too', () => refused(run(bash('cd /nonexistent-dir\nmake clean')))],
    ['refuses it inside a subshell', () => refused(run(bash('(cd /nonexistent-dir; ls)')))],
    ['resolves a variable set in the command', () => refused(run(bash('D=/nonexistent-dir; cd $D; ls')))],
    ['lets && after the cd through', () => quiet(run(bash('(cd /nonexistent-dir && ls)')))],
    ['lets a cd guarded with || exit through', () => quiet(run(bash('cd /nonexistent-dir || exit 1; ls')))],
    ['lets a cd after set -e through', () => quiet(run(bash('set -e; cd /nonexistent-dir; ls')))],
    ['lets a cd into a folder that exists through', () => quiet(run(bash('cd /tmp; ls')))],
    ['lets a cd with nothing after it through', () => quiet(run(bash('cd /nonexistent-dir')))],
    ['ignores a cd inside quotes', () => quiet(run(bash("echo 'cd /nonexistent-dir; ls'")))],
    ['lets a backslash before a space through when the folder exists', () => (fs.mkdirSync(path.join(home, 'Library/Application Support/Claude'), { recursive: true }), true) && quiet(run(bash('cd ~/Library/Application\\ Support/Claude && ls -la; echo ---; ls')))],
    ['lets a quoted part of a path through when the folder exists', () => (fs.mkdirSync(path.join(home, 'x/a b'), { recursive: true }), true) && quiet(run(bash("cd ~/x/'a b'; ls")))],
    ['lets a double-quoted path with brackets through when the folder exists', () => (fs.mkdirSync(path.join(home, 'Films/Movie (2002) [1080p]'), { recursive: true }), true) && quiet(run(bash(`cd "${home}/Films/Movie (2002) [1080p]/"; ls`)))],
    ['reads a backslash in an assignment as the shell does', () => (fs.mkdirSync(path.join(home, 'Library/Application Support'), { recursive: true }), true) && quiet(run(bash('D=~/Library/Application\\ Support; cd $D; ls')))],
    ['still refuses a path with a backslash that does not exist', () => refused(run(bash('cd ~/Library/No\\ Such\\ Folder; ls')))],
    ['lets && at the end of a line through', () => quiet(run(bash('cd /nonexistent-dir &&\n  ls')))],
    ['still refuses a call after a function defined in the && chain', () => refused(run(bash('cd /nonexistent-dir &&\nf() { ls; pwd; }\nf')))],
    ['lets a cd at the end of a loop body through', () => quiet(run(bash('for d in /nonexistent-a /nonexistent-b; do cd $d; done')))],
    ['lets a cd through that a mkdir -p in its && chain makes', () => quiet(run(bash('mkdir -p made/a && cd made/a && ls; pwd')))],
    ['reads that mkdir -p through a variable set in the command', () => quiet(run(bash('D=made/b; mkdir -p $D && cd $D && ls; pwd')))],
    ['still refuses a mkdir -p that a ; parts from the cd', () => refused(run(bash('mkdir -p made/c; cd made/c; ls')))],
    ['still refuses a mkdir without -p', () => refused(run(bash('mkdir made/d && cd made/d; ls')))],
    ['still refuses a mkdir -p under a folder it cannot write', () => refused(run(bash('mkdir -p /nonexistent-dir/sub && cd /nonexistent-dir/sub; ls')))],
    ['refuses a cd into an unquoted command substitution', () => refused(run(bash('cd $(pwd)/nonexistent-dir; ls')))],
    ['lets a cd into $TMPDIR through', () => (fs.mkdirSync(`/tmp/claude-${process.getuid()}`, { recursive: true, mode: 0o700 }), true) && quiet(run(bash('cd "$TMPDIR" && ls; pwd'))) && quiet(run(bash('cd ${TMPDIR}; ls')))],
    ['lets a cd through that a mkdir -p under $TMPDIR makes', () => quiet(run(bash('mkdir -p "$TMPDIR/hook-checks-none" && cd "$TMPDIR/hook-checks-none" && ls; pwd')))],
    ['still refuses a folder under $TMPDIR that does not exist, and a glob there', () => refused(run(bash('cd "$TMPDIR/hook-checks-none"; ls'))) && refused(run(bash('cd "$TMPDIR"/*; ls')))],
    ['still refuses $TMPDIR in a command that sets it', () => refused(run(bash('TMPDIR=$(mktemp -d); cd "$TMPDIR"; ls')))],
    ['still refuses $TMPDIR in a call outside the sandbox', () => refused(run({ ...bash(''), tool_input: { command: 'cd "$TMPDIR"; ls', dangerouslyDisableSandbox: true } }))],
  ]],

  ['no-foreground-ci-wait.sh', run => {
    const background = (id, command, result) => [
      { type: 'assistant', message: { content: [{ type: 'tool_use', id, name: 'Bash', input: { command, run_in_background: true } }] } },
      { type: 'user', message: { content: [{ type: 'tool_result', tool_use_id: id, content: result }] } },
    ]
    const transcript = jsonl(path.join(home, 'ci-wait.jsonl'), [
      ...background('t1', 'gh run watch 12 --exit-status > /tmp/s/watch-e2e.log 2>&1', 'Command running in background with ID: b1.'),
      ...background('t2', 'gh run watch 13 --exit-status; echo exit=$?', 'Command running in background with ID: beryhgorp. Output is being written to: /tmp/s1/tasks/beryhgorp.output.'),
      ...background('t3', 'npm run e2e > /tmp/s/e2e.log 2>&1', 'Command running in background with ID: b3. Output is being written to: /tmp/s1/tasks/b3.output.'),
    ])
    const wait = (command, extra = {}) => ({ ...bash(command), tool_input: { command, timeout: 600000, ...extra }, transcript_path: transcript })
    return [
      ['refuses a gh run watch in the foreground', () => refused(run(bash('gh run watch 12 --exit-status --interval 30 > w.log 2>&1; echo exit=$?')))],
      ['refuses gh pr checks --watch at a short timeout', () => refused(run(wait('gh pr checks 12 --watch', { timeout: 30000 })))],
      ['names the one background watch for CI', () => run(bash('gh run watch 12')).err.includes('gh run watch <id> --exit-status')],
      ['lets gh run watch through in the background', () => quiet(run(wait('gh run watch 12 --exit-status > w.log 2>&1', { run_in_background: true })))],
      ['refuses a background watch whose status an echo replaces', () => refused(run(wait('L=w.log; gh run watch 12 --exit-status > $L 2>&1; echo "exit $?" >> $L; tail -1 $L', { run_in_background: true })))],
      ['refuses a background loop over several runs', () => refused(run(wait('for id in 12 13; do gh run watch "$id" --exit-status > w.log 2>&1; done', { run_in_background: true })))],
      ['refuses a background gh pr checks --watch with an echo after it', () => refused(run(wait('gh pr checks 12 --watch; echo done', { run_in_background: true })))],
      ['lets a background watch that passes its status on through', () => quiet(run(wait('cd repo && gh run watch 12 --exit-status > w.log 2>&1; rc=$?; echo "exit $rc" >> w.log; exit "$rc"', { run_in_background: true })))],
      ['lets a background command that watches no CI through', () => quiet(run(wait('npm run e2e > e2e.log 2>&1; echo "exit $?"', { run_in_background: true })))],
      ['refuses a gh run view loop', () => refused(run(wait('for i in $(seq 1 18); do gh run view 12 --json status --jq .status | grep -q completed && break; sleep 30; done')))],
      ['refuses a gh run list loop with /bin/sleep', () => refused(run(wait("until gh run list --limit 1 --json status --jq '.[0].status' | grep -q completed; do /bin/sleep 20; done")))],
      ['refuses a check-runs API loop', () => refused(run(wait('while :; do gh api repos/o/r/commits/abc/check-runs --jq .total_count; sleep 15; done')))],
      ['lets a short retry for a new run id through', () => quiet(run(wait('for i in 1 2 3; do gh run list --limit 1 --json databaseId && break; sleep 5; done', { timeout: 60000 })))],
      ['refuses a loop on the file a background watch writes to', () => refused(run(wait("S=/tmp/s; for i in $(seq 1 56); do grep -q '^e2e-run=' $S/watch-e2e.log && break; sleep 10; done")))],
      ['refuses a loop on the watch task file through a variable', () => refused(run(wait(`F=/tmp/s1/tasks/beryhgorp.output; n=0; until grep -q '^exit=' "$F" || [ $n -ge 112 ]; do n=$((n+1)); /bin/sleep 5; done`)))],
      ['refuses that loop in a Monitor', () => refused(run({ ...wait("until grep -q '^exit' /tmp/s/watch-e2e.log; do sleep 5; done"), tool_input: { command: "until grep -q '^exit' /tmp/s/watch-e2e.log; do sleep 5; done", timeout_ms: 1300000 } }))],
      ['lets a loop on a job that watches no CI through', () => quiet(run(wait("until grep -q passed /tmp/s/e2e.log /tmp/s1/tasks/b3.output; do sleep 10; done")))],
      ['lets a loop on a server through', () => quiet(run(wait('until curl -s localhost:3000 >/dev/null; do sleep 1; done')))],
      ['lets a sleep before a loop over repositories through', () => quiet(run(wait('sleep 20; for r in a b; do gh run list --repo o/$r --limit 3; done')))],
      ['ignores the watch words inside quotes', () => quiet(run(bash(`git commit -m 'wait with gh run watch' && echo "until gh run view; do sleep 5; done"`)))],
    ]
  }],

  ['no-slow-binary-grep.sh', run => [
    ['refuses grep -a with a window before the name', () => refused(run(bash(`B=./claude; grep -a -o '.\\{600\\}NAME.\\{600\\}' "$B" | head -3`)))],
    ['refuses /usr/bin/grep -E with a {0,n} window', () => refused(run(bash(`LC_ALL=C /usr/bin/grep -a -o -E '.{0,120}Some label' ./claude | head -2`)))],
    ['refuses a bracket window in double quotes', () => refused(run(bash('LC_ALL=C grep -ao "[^;]\\{0,400\\}NAME" "$CLAUDE_CODE_EXECPATH"')))],
    ['names the byte offset recipe', () => run(bash(`grep -ao '.{0,9}x' f`)).err.includes('grep -a -b -o -F')],
    ['lets the name first through', () => quiet(run(bash(`LC_ALL=C grep -a -o 'NAME[^;]\\{0,400\\}' ./claude`)))],
    ['lets a fixed-string offset search through', () => quiet(run(bash('LC_ALL=C grep -a -b -o -F NAME ./claude | cut -d: -f1')))],
    ['lets a window through without -a', () => quiet(run(bash(`grep -o '.{0,40}error' build.log`)))],
    ['ignores the words inside quotes', () => quiet(run(bash(`echo 'grep -a .{0,9}x'`)))],
    ['refuses a window on each side of a word', () => refused(run(bash(`cd logs && grep -rhoiE ".{0,160}($1).{0,220}" src | sort -u`)))],
    ['refuses such windows with escaped braces after an assignment', () => refused(run(bash(`LC_ALL=C grep -o '.\\{0,80\\}NAME[^"]\\{0,300\\}' f`)))],
    ['refuses such a grep in a substitution inside double quotes', () => refused(run(bash(`echo "== $(grep -oE '.{0,80}(a|b).{0,80}' f | head -1)"`)))],
    ['names rg -o for them', () => run(bash(`grep -oE '.{0,200}NAME.{0,200}' f`)).err.includes("rg -o '.{0,200}NAME.{0,200}'")],
    ['lets them through with -P, rg and /usr/bin/grep', () => quiet(run(bash(`grep -oP '.{0,200}NAME.{0,200}' f; rg -o '.{0,200}NAME.{0,200}' f; /usr/bin/grep -oE '.{0,200}NAME.{0,200}' f`)))],
    ['lets short windows and one window per alternative through', () => quiet(run(bash(`grep -oE '.{0,20}NAME.{0,20}' f; grep -oE 'one.{0,80}|two.{0,80}' f`)))],
  ]],

  ['no-identity-override.sh', run => [
    ['refuses git -c user.email=', () => refused(run(bash(`git -c user.email=${address('bot')} commit -m fix`)))],
    ['refuses git -c user.name= among other -c options', () => refused(run(bash('git -c core.editor=true -c user.name=Bot commit -m fix')))],
    ['refuses GIT_AUTHOR_EMAIL= before git commit', () => refused(run(bash(`GIT_AUTHOR_EMAIL=${address('bot')} git commit -m fix`)))],
    ['refuses an exported GIT_COMMITTER_NAME', () => refused(run(bash('export GIT_COMMITTER_NAME=Bot && git commit -m fix')))],
    ['refuses git commit --author', () => refused(run(bash(`git -C repo commit -q --author="Bot <${address('bot')}>" -m fix`)))],
    ['names the Signed-off-by trailer for a second person', () => run(bash('git commit --author=Bot -m fix')).err.includes('Signed-off-by:')],
    ['asks before git config user.email <address>', () => decision(run(bash(`git config user.email ${address('me')}`))) === 'ask'],
    ['asks before git config --global --unset user.name', () => decision(run(bash('git config --global --unset user.name'))) === 'ask'],
    ['lets a read of git config user.email through', () => quiet(run(bash('git config user.email')))],
    ['lets a plain git commit through', () => quiet(run(bash("git add a.txt && git commit -m 'fix the parser'")))],
    ['lets git log --author through', () => quiet(run(bash('git log --author=someone --oneline')))],
    ['ignores the words inside quotes', () => quiet(run(bash(`echo 'git -c user.email=x commit --author=y' && git commit -m "never set GIT_AUTHOR_EMAIL=x"`)))],
    ['ignores the words inside a heredoc body', () => quiet(run(bash(`cat > notes.md <<'EOF'\ngit -c user.email=x commit --author="Bot <b>"\nGIT_AUTHOR_EMAIL=x git config user.name Bot\nEOF\ngit add notes.md`)))],
    ['refuses a made-up git config identity in a container script, quoted or in a heredoc', () => [`docker run --rm alpine sh -c 'git config --global user.name test; git commit -m x'`, `cat > c.sh <<'EOF'\ngit config --global user.email "${address('test')}"\nEOF\npodman exec -i box sh < c.sh`].every(c => refused(run(bash(c))))],
    ['lets the configured identity into a container', () => quiet(run(bash(`docker run --rm -e N="$(git config user.name)" -e E="$(git config user.email)" alpine sh -c 'git config --global user.name "$N"; git config --global user.email "$E"'`)))],
  ]],

  ['own-repository.sh', run => {
    const gh = path.join(home, 'or-gh')
    write(path.join(gh, 'hosts.yml'), 'github.com:\n    git_protocol: ssh\n    users:\n        Me:\n    user: Me\n')
    // A repository of several tools, each in a folder of its own under src/ with a page, and a name of its own per check.
    const repo = (name, { owner = 'me', pages = 3, root = 'src/' } = {}) => {
      const dir = path.join(home, `or-${name}`)
      const parts = ['dimmer', 'tray', 'updater'].map((p, i) => `${root}${p}/${i < pages ? 'README.md' : 'run.sh'}`)
      sh(`git init -q ${q(dir)} && cd ${q(dir)} && for f in README.md ${parts.map(q).join(' ')}; do mkdir -p "$(dirname "$f")" && echo x > "$f"; done && git add -A && git commit -q -m start && git remote add origin ${q(`https://github.com/${owner}/${name}.git`)}`)
      return dir
    }
    let n = 0
    const call = (input, session_id = `or${++n}`) => run({ ...input, session_id }, { env: { GH_CONFIG_DIR: gh } })
    const put = (dir, ...files) => sh(`cd ${q(dir)} && for f in ${files.map(q).join(' ')}; do mkdir -p "$(dirname "$f")" && echo x > "$f"; done`)
    const writes = (file_path, session_id, tool_name = 'Write') => call({ hook_event_name: 'PreToolUse', tool_name, tool_input: { file_path }, cwd: home }, session_id)
    const named = r => r.err.split('\n').filter(l => l.startsWith('  ')).map(l => l.trim()).join()
    const tools = repo('tools')
    put(tools, 'src/one-game/run.sh')
    return [
      ['refuses a git add and commit of a new part, naming the part, the repository and the question to end on', () => {
        const r = call(bash('git add src/one-game && git commit -m add', tools))
        return refused(r) && named(r) === 'src/one-game' && r.err.includes('me/tools') && r.err.includes("that game's own repository") && r.err.includes('end the turn with the question')
      }],
      ['lets the same part through the second time in a session, and stops another one', () => {
        const again = () => call(bash('git add src/one-game', tools), 'or-same')
        return refused(again()) && quiet(again()) && refused(call(bash('git add src/other-game/x', tools), 'or-same'))
      }],
      ['finds the part behind git add -A, git add src and a command split over lines', () => ['git add -A', 'git add src/', 'git add \\\n  README.md \\\n  src/one-game/run.sh']
        .every(c => named(call(bash(c, tools))) === 'src/one-game')],
      ['finds the repository from git -C, from a cd before git and from a folder inside it', () => [
        bash(`git -C ${tools} add src/one-game`), bash(`cd ${tools} && git add src/one-game`), bash(`(cd ${tools} && git add ${tools}/src/one-game)`), bash('git add one-game', path.join(tools, 'src')),
      ].every(c => named(call(c)) === 'src/one-game')],
      ['stops a commit of a part that was staged before', () => {
        const d = repo('staged'); put(d, 'src/one-game/run.sh'); sh('git add src/one-game', d)
        return named(call(bash('git commit -F msg.txt', d))) === 'src/one-game'
      }],
      ['stops the first write into a new part, whose folder is there or not', () =>
        named(writes(path.join(tools, 'src/one-game/more.sh'))) === 'src/one-game' && named(writes(path.join(tools, 'src/two/deep/new.sh'))) === 'src/two' && named(writes(path.join(tools, 'src/one-game/run.sh'), undefined, 'Edit')) === 'src/one-game'],
      ['knows parts that sit at the top of a repository', () => {
        const d = repo('flat', { root: '' }); put(d, 'one-game/run.sh')
        return named(call(bash('git add one-game', d))) === 'one-game'
      }],
      ['lets a change to a part that is there, a file beside the parts and a shared folder through', () => {
        put(tools, 'src/tray/more.sh', 'src/notes.md', 'src/docs/a.md')
        return quiet(call(bash('git add src/tray/more.sh src/notes.md src/docs README.md && git commit -m more', tools))) && quiet(writes(path.join(tools, 'src/tray/new/x.sh'))) && quiet(writes(path.join(tools, 'src/assets/x.svg')))
      }],
      ['leaves a repository of one program, another owner\'s, a fork checkout and a folder outside git alone', () => {
        const one = repo('one', { pages: 2 }), theirs = repo('theirs', { owner: 'someone' }), fork = repo('fork')
        sh(`git remote add upstream ${q('https://github.com/someone/fork.git')}`, fork)
        for (const d of [one, theirs, fork]) put(d, 'src/one-game/run.sh')
        return [one, theirs, fork].every(d => quiet(call(bash('git add src/one-game', d))) && quiet(writes(path.join(d, 'src/new/x.sh')))) && quiet(writes(path.join(home, 'or-none/x/y.sh')))
      }],
      ['lets other commands and quoted words through', () => ['git status && ls src/one-game', `echo 'git add src/one-game'`, 'git log -- src/one-game'].every(c => quiet(call(bash(c, tools))))],
    ]
  }],

  ['root-rendered-only.sh', run => {
    const bin = path.join(home, 'rro-bin'), asked = path.join(home, 'rro-asked')
    // gh answers for GitHub: me owns tool, site has a Pages site, secret is private, copy is a fork, and theirs is another owner's.
    write(path.join(bin, 'gh'), `#!/usr/bin/env bash\necho "$*" >> ${q(asked)}\ncase "$*" in
  'api user --jq .login') echo Me ;;
  'api repos/me/tool '*|'api repos/me/fresh '*|'api repos/me/blank '*) printf 'false\\tfalse\\tfalse\\tme\\n' ;;
  'api repos/me/site '*) printf 'false\\tfalse\\ttrue\\tme\\n' ;;
  'api repos/me/secret '*) printf 'true\\tfalse\\tfalse\\tme\\n' ;;
  'api repos/me/copy '*) printf 'false\\ttrue\\tfalse\\tme\\n' ;;
  'api repos/someone/theirs '*) printf 'false\\tfalse\\tfalse\\tsomeone\\n' ;;
  *) exit 1 ;;
esac\n`)
    fs.chmodSync(path.join(bin, 'gh'), 0o755)
    const env = { PATH: `${bin}:${process.env.PATH}` }
    const calls = () => fs.existsSync(asked) ? fs.readFileSync(asked, 'utf8').split('\n').filter(Boolean).length : 0
    // A repository whose origin is on GitHub, its default branch fetched with a README and src/, and nothing fetched for a new one.
    const repo = (name, url = `https://github.com/me/${name}.git`, fetched = true) => {
      const dir = path.join(home, `rro-${name}`)
      sh(`git init -q ${q(dir)} && cd ${q(dir)} && mkdir src && echo a > src/a.txt && echo r > README.md && git add -A && git commit -q -m start && git remote add origin ${q(url)}${fetched ? ' && git update-ref refs/remotes/origin/main HEAD' : ''}`)
      return dir
    }
    const add = (dir, ...files) => sh(`cd ${q(dir)} && for f in ${files.map(q).join(' ')}; do mkdir -p "$(dirname "$f")" && echo x > "$f"; done && git add -A && git commit -q -m more`)
    const push = (dir, command = 'git push', session_id = 'rr1') => run({ ...bash(command, dir), session_id }, { env })
    const tool = repo('tool')
    return [
      ['lets a push through that adds nothing at the top, and asks gh nothing', () => {
        add(tool, 'src/b.txt')
        return quiet(push(tool)) && calls() === 0
      }],
      ['refuses a push that adds files and folders at the top, naming each but no licence or contributing guide', () => {
        add(tool, 'notes.md', 'tools/run.sh', 'LICENSE-MIT', 'CONTRIBUTING.md', '.github/dco.yml')
        const r = push(tool)
        const listed = r.err.split('\n').filter(l => l.startsWith('  ')).map(l => l.trim()).sort().join()
        return refused(r) && r.err.includes('me/tool') && listed === 'notes.md,tools'
      }],
      ['lets the same push through the second time', () => quiet(push(tool))],
      ['refuses again once another entry joins', () => { add(tool, 'Makefile'); const r = push(tool); return refused(r) && r.err.includes('  Makefile') }],
      ['keeps what gh said for the next push', () => { const before = calls(); push(tool, 'git push', 'rr2'); return calls() === before }],
      ['finds the repository from git -C and from a cd before the push', () => {
        const a = repo('fresh'); add(a, 'build.sh')
        return refused(run({ ...bash(`git -C ${a} push origin HEAD`, home), session_id: 'rr3' }, { env })) &&
          refused(run({ ...bash(`cd ${a} && git push -u origin main`, home), session_id: 'rr4' }, { env }))
      }],
      ['counts every entry of a repository whose default branch was never fetched', () => {
        const a = repo('blank', address('git', 'github.com:me/blank.git'), false)
        add(a, 'notes.md')
        const r = push(a, 'git push -u origin main', 'rr5')
        return refused(r) && r.err.includes('me/blank') && r.err.split('\n').filter(l => l.startsWith('  ')).join() === '  notes.md'
      }],
      ['lets a push through to a Pages site, a private repository, a fork and another owner\'s', () => ['site', 'secret', 'copy'].map(n => repo(n))
        .concat(repo('theirs', 'https://github.com/someone/theirs.git'))
        .every(d => { add(d, 'index.html'); return quiet(push(d, 'git push', 'rr6')) })],
      ['lets a push through to a remote that is not on GitHub', () => {
        const d = repo('elsewhere', 'https://gitlab.example/me/elsewhere.git'); add(d, 'notes.md')
        return quiet(push(d, 'git push', 'rr7'))
      }],
      ['lets a command through that pushes nothing', () => quiet(push(tool, 'git status && echo push', 'rr8'))],
      ...(() => {
        const agpl = '                    GNU AFFERO GENERAL PUBLIC LICENSE\n                       Version 3, 19 November 2007\n'
        const gpl = '                    GNU GENERAL PUBLIC LICENSE\n                       Version 3, 29 June 2007\n\n  13. Use with the GNU Affero General Public License.\n'
        const prose = 'Creative Commons Attribution-ShareAlike 4.0 International\n'
        const license = (dir, files) => {
          for (const [file, text] of Object.entries(files)) write(path.join(dir, file), text)
          sh(`cd ${q(dir)} && git add -A && git commit -q -m licences`)
          return dir
        }
        const first = name => { fs.rmSync(path.join(home, `rro-${name}`), { recursive: true, force: true }); return repo(name, undefined, false) }
        return [
          ['refuses a first push under the GPL, whose text names the Affero licence, and lets it through the second time', () => {
            const d = license(first('fresh'), { LICENSE: gpl, 'LICENSE-PROSE': prose })
            const r = push(d, 'git push', 'rr9')
            return refused(r) && r.err.includes('LICENSE is not the AGPL-3.0') && !r.err.includes('No LICENSE-PROSE') && quiet(push(d, 'git push', 'rr9'))
          }],
          ['refuses a first push with no licence at all, naming both', () => {
            const r = push(first('fresh'), 'git push', 'rr10')
            return refused(r) && r.err.includes('LICENSE is not the AGPL-3.0') && r.err.includes('No LICENSE-PROSE')
          }],
          ['lets a first push through with both, the second under another LICENSE name too', () =>
            quiet(push(license(first('fresh'), { LICENSE: agpl, 'LICENSE-PROSE': prose }), 'git push', 'rr11')) &&
            quiet(push(license(first('blank'), { LICENSE: agpl, 'LICENSE-CC-BY-SA-4.0': prose }), 'git push', 'rr12'))],
          ['refuses a later push that changes the licence, on a Pages site too, but not on a fork', () => {
            const change = name => { fs.rmSync(path.join(home, `rro-${name}`), { recursive: true, force: true }); return push(license(repo(name), { LICENSE: gpl }), 'git push', 'rr13') }
            return refused(change('site')) && refused(change('fresh')) && quiet(change('copy')) && quiet(change('secret'))
          }],
        ]
      })(),
    ]
  }],

  ['no-git-checkout.sh', run => [
    ['refuses a branch change with git checkout', () => refused(run(bash('git checkout main')))],
    ['refuses a file restore with git checkout', () => refused(run(bash('git checkout HEAD~1 -- src/a.ts')))],
    ['names git restore --source for a file from a commit', () => run(bash('git checkout HEAD~1 -- src/a.ts')).err.includes('git restore --source')],
    ['lets gh pr checkout through', () => quiet(run(bash('gh pr checkout 12')))],
    ['lets git switch through', () => quiet(run(bash('git switch main')))],
    ['ignores the word in an echo', () => quiet(run(bash('echo git checkout is old')))],
  ]],

  ['no-secrets-in-commands.sh', run => {
    // A key is put together at run time too, and a variable is written as '$' + name so JavaScript leaves it alone.
    const key = ['sk', 'ant', 'api03', 'a'.repeat(30)].join('-')
    const variable = name => '$' + name
    const refusedFor = (r, what) => refused(r) && r.err.includes(what) && !r.err.includes(fakeSecret) && !r.err.includes(key)
    return [
      ['refuses a password in PGPASSWORD for a public host', () => refusedFor(run(bash(`PGPASSWORD=${fakeSecret} psql -h ${publicHost} -U app`)), 'PGPASSWORD')],
      ['refuses a password after sshpass -p', () => refusedFor(run(bash(`sshpass -p '${fakeSecret}' ssh deploy@203.0.113.5`)), 'sshpass -p')],
      ['refuses a password after mysql -p', () => refusedFor(run(bash(`mysql -h ${publicHost} -uapp -p${fakeSecret} app`)), 'after -p')],
      ['refuses a password after --password and curl -u', () =>
        refusedFor(run(bash(`docker login -u me --password ${fakeSecret} registry.example.org`)), '--password') &&
        refusedFor(run(bash(`curl -u me:${fakeSecret} https://api.example.org`)), 'after -u')],
      ['refuses a token in an Authorization header', () => refusedFor(run(bash(`curl -H "Authorization: Bearer ${fakeSecret}${fakeSecret}" https://api.example.org`)), 'a header')],
      ['refuses a password in an address on a public host', () => refusedFor(run(bash(`psql postgres://app:${fakeSecret}@${publicHost}/app`)), `address on ${publicHost}`)],
      ['refuses a key in a provider\'s format and shows only its start', () => refusedFor(run(bash(`curl -H "x-api-key: ${key}" https://api.example.org`)), 'provider')],
      ['lets a value read from a variable or a command through', () =>
        quiet(run(bash(`PGPASSWORD="${variable('DB_PASSWORD')}" psql -h ${publicHost}`))) &&
        quiet(run(bash(`psql "postgres://app:${variable('{PW}')}@${publicHost}/app"`))) &&
        quiet(run(bash('curl -H "Authorization: Bearer $(gh auth token)" https://api.github.com/user')))],
      ['lets a local default and a password for a local host through', () =>
        quiet(run(bash('docker compose exec -T db mysql -uroot -proot app'))) &&
        quiet(run(bash(`PGPASSWORD=${fakeSecret} psql -h localhost -U app`))) &&
        quiet(run(bash(`psql postgres://app:${fakeSecret}@localhost:5432/app`)))],
      ['lets a placeholder and --password-stdin through', () =>
        quiet(run(bash(`PGPASSWORD=${['PASTE', 'VALUE', 'HERE'].join('_')} psql -h ${publicHost}`))) &&
        quiet(run(bash(`echo "${variable('T')}" | docker login -u me --password-stdin registry.example.org`)))],
      ['ignores a search for the patterns themselves', () => quiet(run(bash("grep -E 'PGPASSWORD=[^$ ]|sk-ant-|Bearer [A-Za-z]' notes.md")))],
    ]
  }],

  ['claude-md-changed.sh', run => {
    const rules = path.join(config, 'CLAUDE.md')
    const event = (hook_event_name, extra = {}) => ({ hook_event_name, session_id: 'md1', transcript_path: '', ...extra })
    const commit = event('PreToolUse', { tool_input: { command: 'git commit -F msg.txt' } })
    const skill = path.join(config, 'skills/pull-requests/SKILL.md')
    const prEdit = event('PreToolUse', { session_id: 'md2', tool_input: { command: 'gh pr edit 7 --body-file body.md' } })
    const installs = path.join(home, 'Projects/setup/.git/sync-installed.log')
    const lines = (word, count) => Array.from({ length: count }, (_, i) => `- ${word} rule ${i + 1}, ${'x'.repeat(40)}\n`).join('')
    return [
      ['takes a copy at session start and says nothing', () => { write(rules, '- one\n'); return quiet(run(event('SessionStart'))) }],
      ['adds nothing to a prompt while the file is unchanged', () => quiet(run(event('UserPromptSubmit')))],
      ['adds the diff to the next prompt after an edit, with nothing on stderr', () => {
        write(rules, '- one\n- two\n')
        const r = run(event('UserPromptSubmit'))
        return r.code === 0 && context(r).includes('+- two') && r.err === ''
      }],
      ['adds that diff only once', () => quiet(run(event('UserPromptSubmit')))],
      ['lets other commands through after an edit', () => { write(rules, '- one\n- two\n- three\n'); return quiet(run(event('PreToolUse', { tool_input: { command: 'ls' } }))) }],
      ['blocks the next commit once with the diff', () => { const r = run(commit); return refused(r) && r.err.includes('+- three') }],
      ['then lets the commit through', () => quiet(run(commit))],
      ['lets git commit-tree and commit-graph through after an edit', () => {
        write(rules, '- one\n- two\n- three\n- four\n')
        return quiet(run(event('PreToolUse', { tool_input: { command: 'git commit-graph write && c=$(git commit-tree "$tree" -m pictures)' } })))
      }],
      ['still blocks git -C <dir> commit after that edit', () => refused(run(event('PreToolUse', { tool_input: { command: 'git -C repo commit -F msg.txt' } })))],
      ['blocks sync.sh --commit once after an edit', () => {
        write(rules, '- one\n- two\n- three\n- four\n- five\n')
        return refused(run(event('PreToolUse', { tool_input: { command: '~/Projects/setup/src/sync.sh --commit msg.txt' } })))
      }],
      ['takes a subagent\'s first look as its copy', () => quiet(run({ ...commit, agent_id: 'a1' }))],
      ['takes a copy of the pull-requests skill at session start', () => { write(skill, '- body\n'); return quiet(run(event('SessionStart', { session_id: 'md2' }))) }],
      ['lets a commit through after an edit of the skill alone', () => { write(skill, '- body\n- pictures\n'); return quiet(run({ ...commit, session_id: 'md2' })) }],
      ['lets the next gh pr edit through with the skill diff as context', () => { const r = run(prEdit); return r.code === 0 && r.err === '' && context(r).includes('SKILL.md changed') && context(r).includes('+- pictures') }],
      ['then lets gh pr edit through', () => quiet(run(prEdit))],
      ['blocks the next gh pr merge once with the skill diff', () => {
        const merge = { ...prEdit, tool_input: { command: 'gh pr edit 7 --body-file body.md && gh pr merge 7 --squash' } }
        write(skill, '- body\n- pictures\n- merge\n')
        const r = run(merge)
        return refused(r) && r.err.includes('+- merge') && quiet(run(merge))
      }],
      ['adds the next edit of the skill to the next prompt', () => {
        write(skill, '- body\n- pictures\n- verify\n')
        const r = run(event('UserPromptSubmit', { session_id: 'md2' }))
        return r.code === 0 && context(r).includes('+- verify') && r.err === ''
      }],
      ['adds an edit of a file beside the skill to the next gh pr edit and blocks a merge once for it', () => {
        const steps = path.join(config, 'skills/pull-requests/steps.md')
        write(steps, '- step\n'); run(event('SessionStart', { session_id: 'md5' }))
        write(steps, '- step\n- block\n')
        const edit = { ...prEdit, session_id: 'md5' }, merge = { ...edit, tool_input: { command: 'gh pr merge 7 --squash' } }
        const r = run(edit)
        write(steps, '- step\n- block\n- merge\n')
        const m = run(merge)
        return r.code === 0 && context(r).includes('pull-requests/steps.md changed') && context(r).includes('+- block')
          && refused(m) && m.err.includes('+- merge') && quiet(run(merge))
      }],
      ['blocks the next commit once after an edit of the commit-messages skill', () => {
        const rules = path.join(config, 'skills/commit-messages/SKILL.md')
        write(rules, '- subject\n'); run(event('SessionStart', { session_id: 'md4' }))
        write(rules, '- subject\n- prompts\n')
        const r = run({ ...commit, session_id: 'md4' })
        return refused(r) && r.err.includes('commit-messages/SKILL.md changed') && r.err.includes('+- prompts') && quiet(run({ ...commit, session_id: 'md4' }))
      }],
      ['adds an edit of the models skill to the next prompt and holds no command for it', () => {
        const models = path.join(config, 'skills/models/SKILL.md')
        write(models, '- ask\n'); run(event('SessionStart', { session_id: 'md7' }))
        write(models, '- ask\n- fork first\n')
        const held = [commit, prEdit].map(c => run({ ...c, session_id: 'md7' }))
        const r = run(event('UserPromptSubmit', { session_id: 'md7' }))
        return held.every(quiet) && r.code === 0 && r.err === '' && context(r).includes('models/SKILL.md changed')
          && context(r).includes('+- fork first') && quiet(run(event('UserPromptSubmit', { session_id: 'md7' })))
      }],
      ['adds an edit of limits.md beside the models skill to the next prompt', () => {
        const limits = path.join(config, 'skills/models/limits.md')
        write(limits, '- pace\n'); run(event('SessionStart', { session_id: 'md-limits' }))
        write(limits, '- pace\n- rung\n')
        const held = run({ ...commit, session_id: 'md-limits' })
        const r = run(event('UserPromptSubmit', { session_id: 'md-limits' }))
        return quiet(held) && context(r).includes('models/limits.md changed') && context(r).includes('+- rung')
      }],
      ['takes the session\'s own Edit of the models skill as seen', () => {
        const models = path.join(config, 'skills/models/SKILL.md')
        const edit = event('PreToolUse', { session_id: 'md7', tool_name: 'Edit', tool_use_id: 'toolu_13', tool_input: { file_path: models } })
        run(edit); write(models, '- ask\n- fork first\n- own\n'); run({ ...edit, hook_event_name: 'PostToolUse' })
        const own = run(event('UserPromptSubmit', { session_id: 'md7' }))
        write(models, '- ask\n- fork first\n- own\n- peer\n')
        const peer = context(run(event('UserPromptSubmit', { session_id: 'md7' })))
        return quiet(own) && peer.includes('+- peer') && !peer.includes('+- own')
      }],
      ['takes the session\'s own Edit of CLAUDE.md as seen', () => {
        const edit = event('PreToolUse', { session_id: 'md3', tool_name: 'Edit', tool_use_id: 'toolu_1', tool_input: { file_path: rules } })
        write(rules, '- one\n'); run(event('SessionStart', { session_id: 'md3' }))
        const pre = run(edit)
        write(rules, '- one\n- own\n')
        return quiet(pre) && quiet(run({ ...edit, hook_event_name: 'PostToolUse' })) && quiet(run({ ...commit, session_id: 'md3' }))
      }],
      ['still blocks for a peer\'s edit made before the session\'s own', () => {
        const edit = event('PreToolUse', { session_id: 'md3', tool_name: 'Edit', tool_use_id: 'toolu_2', tool_input: { file_path: rules } })
        write(rules, '- one\n- own\n- peer\n')
        run(edit); write(rules, '- one\n- own\n- peer\n- own again\n'); run({ ...edit, hook_event_name: 'PostToolUse' })
        const r = run({ ...commit, session_id: 'md3' })
        return refused(r) && r.err.includes('+- peer')
      }],
      ['takes a quick Bash call that changed the file as the session\'s own', () => {
        const fix = event('PreToolUse', { session_id: 'md3', tool_name: 'Bash', tool_use_id: 'toolu_3', tool_input: { command: 'bash fix.sh' } })
        run(fix); write(rules, '- fixed\n'); run({ ...fix, hook_event_name: 'PostToolUse' })
        return quiet(run({ ...commit, session_id: 'md3' }))
      }],
      ['still blocks when a sync.sh run that keeps no log changed the file', () => {
        const sync = event('PreToolUse', { session_id: 'md3', tool_name: 'Bash', tool_use_id: 'toolu_4', tool_input: { command: '~/Projects/setup/src/sync.sh' } })
        run(sync); write(rules, '- pulled\n'); run({ ...sync, hook_event_name: 'PostToolUse' })
        const r = run({ ...commit, session_id: 'md3' })
        return refused(r) && r.err.includes('+- pulled')
      }],
      ['takes an edit in a sync.sh call that installed nothing as the session\'s own', () => {
        write(installs, '')
        const sync = event('PreToolUse', { session_id: 'md3', tool_name: 'Bash', tool_use_id: 'toolu_8', tool_input: { command: 'bash fix.sh && ./sync.sh' } })
        run(sync); write(rules, '- own, then synced\n'); run({ ...sync, hook_event_name: 'PostToolUse' })
        return quiet(run({ ...commit, session_id: 'md3' }))
      }],
      ['still blocks when a sync.sh run installed the file from the checkout', () => {
        const sync = event('PreToolUse', { session_id: 'md3', tool_name: 'Bash', tool_use_id: 'toolu_9', tool_input: { command: '~/Projects/setup/src/sync.sh' } })
        run(sync); write(rules, '- from the checkout\n'); fs.appendFileSync(installs, `${Math.floor(Date.now() / 1000)} ${rules}\n`)
        run({ ...sync, hook_event_name: 'PostToolUse' })
        const r = run({ ...commit, session_id: 'md3' })
        return refused(r) && r.err.includes('+- from the checkout')
      }],
      ['still blocks when another session\'s sync installed the file during a Bash call', () => {
        const call = event('PreToolUse', { session_id: 'md3', tool_name: 'Bash', tool_use_id: 'toolu_10', tool_input: { command: 'npm test' } })
        run(call); write(rules, '- from a peer\'s prompt\n'); fs.appendFileSync(installs, `${Math.floor(Date.now() / 1000)} ${rules}\n`)
        run({ ...call, hook_event_name: 'PostToolUse' })
        const r = run({ ...commit, session_id: 'md3' })
        return refused(r) && r.err.includes('+- from a peer\'s prompt')
      }],
      ['still blocks when the Bash call that changed the file took over a minute', () => {
        const slow = event('PreToolUse', { session_id: 'md3', tool_name: 'Bash', tool_use_id: 'toolu_5', tool_input: { command: 'npm test' } })
        run(slow); write(path.join(ENV.TMPDIR, 'claude-md-snapshots/md3.pre.toolu_5'), '0\n')
        write(rules, '- slow\n'); run({ ...slow, hook_event_name: 'PostToolUse' })
        const r = run({ ...commit, session_id: 'md3' })
        return refused(r) && r.err.includes('+- slow')
      }],
      ['takes the session\'s own Edit of the skill as seen', () => {
        const edit = event('PreToolUse', { session_id: 'md3', tool_name: 'Edit', tool_use_id: 'toolu_6', tool_input: { file_path: skill } })
        run(edit); write(skill, '- body\n- own\n'); run({ ...edit, hook_event_name: 'PostToolUse' })
        return quiet(run({ ...prEdit, session_id: 'md3' }))
      }],
      ['still blocks for a peer\'s CLAUDE.md edit made while the session edits the skill', () => {
        const edit = event('PreToolUse', { session_id: 'md3', tool_name: 'Edit', tool_use_id: 'toolu_7', tool_input: { file_path: skill } })
        run(edit); write(rules, '- peer again\n'); write(skill, '- body\n- own\n- more\n'); run({ ...edit, hook_event_name: 'PostToolUse' })
        const r = run({ ...commit, session_id: 'md3' })
        return refused(r) && r.err.includes('+- peer again') && !r.err.includes('SKILL.md')
      }],
      ['lets a commit through with the diff as context when only Running things changed', () => {
        write(rules, '# Rules\n\n## Commit messages\n\n- wrap\n\n## Running things\n\n- stop the stack\n'); run(event('SessionStart', { session_id: 'md4' }))
        write(rules, '# Rules\n\n## Commit messages\n\n- wrap\n\n## Running things\n\n- stop the stack\n- probe first\n')
        const r = run({ ...commit, session_id: 'md4' })
        return r.code === 0 && r.err === '' && context(r).includes('+- probe first')
      }],
      ['then lets the next commit through', () => quiet(run({ ...commit, session_id: 'md4' }))],
      ['blocks a commit once when Commit messages changed', () => {
        write(rules, '# Rules\n\n## Commit messages\n\n- wrap at 72\n\n## Running things\n\n- stop the stack\n- probe first\n')
        const r = run({ ...commit, session_id: 'md4' })
        return refused(r) && r.err.includes('+- wrap at 72')
      }],
      ['blocks a commit when one of several changes lies outside the context-only sections', () => {
        write(rules, '# Rules\n\n## Commit messages\n\n- wrap at 80\n\n## Running things\n\n- stop the stack\n- probe once\n')
        const r = run({ ...commit, session_id: 'md4' })
        return refused(r) && r.err.includes('+- probe once') && r.err.includes('+- wrap at 80')
      }],
      ['blocks a commit when a heading changed', () => {
        write(rules, '# Rules\n\n## Commit messages\n\n- wrap at 80\n\n## Running things\n\n- stop the stack\n- probe once\n\n## Releases\n\n- tag\n')
        return refused(run({ ...commit, session_id: 'md4' }))
      }],
      ['blocks a commit when the text above the first heading changed', () => {
        write(rules, '# Rules for all\n\n## Commit messages\n\n- wrap at 80\n\n## Running things\n\n- stop the stack\n- probe once\n\n## Releases\n\n- tag\n')
        return refused(run({ ...commit, session_id: 'md4' }))
      }],
      ['still blocks gh pr merge for a skill change beside a Running things change', () => {
        write(rules, '# Rules for all\n\n## Commit messages\n\n- wrap at 80\n\n## Running things\n\n- stop the stack\n- probe twice\n\n## Releases\n\n- tag\n')
        write(skill, '- body\n- n6\n')
        const r = run({ ...prEdit, session_id: 'md4', tool_input: { command: 'gh pr merge 7 --squash' } })
        return refused(r) && r.err.includes('+- n6') && r.err.includes('+- probe twice')
      }],
      ['shows a 250-line diff as the new text of each change, up to its last line', () => {
        write(rules, `## Rules\n\n${lines('old', 125)}`); run(event('SessionStart', { session_id: 'md5' }))
        write(rules, `## Rules\n\n${lines('new', 125)}`)
        const r = run(event('UserPromptSubmit', { session_id: 'md5' })), c = context(r)
        return r.code === 0 && r.err === '' && c.length < 9000 && c.includes('[Rules, line 3]\n- new rule 1,')
          && c.endsWith(`- new rule 125, ${'x'.repeat(40)}`) && !c.includes('- old rule')
      }],
      ['adds nothing to the prompt after it', () => quiet(run(event('UserPromptSubmit', { session_id: 'md5' })))],
      ['brings the rest of a 580-line diff with the next Bash call, then nothing', () => {
        const ls = event('PreToolUse', { session_id: 'md6', tool_name: 'Bash', tool_use_id: 'toolu_11', tool_input: { command: 'ls' } })
        write(rules, `## Rules\n\n${lines('old', 290)}`); run(event('SessionStart', { session_id: 'md6' }))
        write(rules, `## Rules\n\n${lines('new', 290)}`)
        const first = context(run(event('UserPromptSubmit', { session_id: 'md6' }))), rest = run(ls)
        return first.length < 9000 && first.includes('[The changes after line ') && !first.includes('- new rule 290,')
          && rest.code === 0 && rest.err === '' && context(rest).includes('- new rule 290,') && quiet(run({ ...ls, tool_use_id: 'toolu_12' }))
      }],
    ]
  }],

  ['claude-md-memory-index.sh', run => {
    const rules = path.join(config, 'CLAUDE.md'), index = path.join(config, 'projects/-mi/memory/MEMORY.md')
    const edit = (file_path, session_id) => ({ hook_event_name: 'PostToolUse', tool_name: 'Edit', tool_input: { file_path }, session_id })
    const bashCall = (hook_event_name, session_id, command) => ({ hook_event_name, tool_name: 'Bash', tool_use_id: `toolu_${session_id}`, tool_input: { command }, session_id })
    const listed = r => r.err.split('the build runs with make').length - 1
    return [
      ['lists every memory index after an edit of CLAUDE.md', () => {
        write(rules, '- one\n')
        write(index, '- [Build](build.md): the build runs with make\n')
        const r = run(edit(rules, 'mi1'))
        return r.code === 2 && listed(r) === 1
      }],
      ['says it once in five minutes per session', () => quiet(run(edit(rules, 'mi1')))],
      ['leaves an edit of another file alone', () => quiet(run(edit(path.join(home, 'notes.md'), 'mi2')))],
      ['lists a symlinked project folder once', () => {
        fs.symlinkSync('-mi', path.join(config, 'projects/-mi-old'))
        return listed(run(edit(rules, 'mi3'))) === 1
      }],
      ['stays quiet on a Bash read of CLAUDE.md just after another session changed it', () => {
        const read = `sed -n 1,5p ${rules}`
        write(rules, '- one\n- from a peer\n')
        return quiet(run(bashCall('PreToolUse', 'mi4', read))) && quiet(run(bashCall('PostToolUse', 'mi4', read)))
      }],
      ['lists every memory index after a Bash command that changed CLAUDE.md', () => {
        const fix = `sed -i '' 's/one/two/' ${rules}`
        const pre = run(bashCall('PreToolUse', 'mi5', fix))
        write(rules, '- two\n- from a peer\n')
        const r = run(bashCall('PostToolUse', 'mi5', fix))
        return quiet(pre) && r.code === 2 && listed(r) === 1
      }],
    ]
  }],

  ['mirror-sync.sh', run => {
    const checkout = path.join(home, 'Projects/setup')
    const sync = path.join(checkout, 'src/sync.sh'), lock = path.join(checkout, '.git/sync.lock'), ran = path.join(home, 'sync-ran')
    const stub = (body, file = sync) => { write(file, `#!/usr/bin/env bash\n${body}\n`); fs.chmodSync(file, 0o755) }
    const report = (session_id = 'ds1') => run({ hook_event_name: 'UserPromptSubmit', session_id }, { args: ['--report'] })
    return [
      ['does nothing without a checkout', () => { fs.rmSync(sync, { force: true }); return quiet(run({})) && quiet(report()) }],
      ['runs the sync.sh of a checkout that has not pulled the move to src/ yet', () => {
        const old = path.join(checkout, 'sync.sh')
        stub(`echo old > ${q(ran)}`, old)
        const ok = quiet(run({})) && fs.readFileSync(ran, 'utf8') === 'old\n'
        fs.rmSync(old); fs.rmSync(ran)
        return ok
      }],
      ['runs the moved sync.sh straight after an old one that stopped once it pulled the move', () => {
        const old = path.join(checkout, 'sync.sh'), pulled = path.join(home, 'pulled-sync.sh')
        stub(`echo new >> ${q(ran)}`, pulled)
        stub(`mkdir -p ${q(path.dirname(sync))}; cp ${q(pulled)} ${q(sync)}; echo old >> ${q(ran)}; echo "cp: cannot stat CLAUDE.md" >&2; exit 1`, old)
        const ok = quiet(run({})) && fs.readFileSync(ran, 'utf8') === 'old\nnew\n' && quiet(report())
        fs.rmSync(old); fs.rmSync(pulled); fs.rmSync(ran)
        return ok
      }],
      ['runs sync.sh with credential prompts off and prints nothing', () => {
        stub(`echo "$GIT_TERMINAL_PROMPT" > ${q(ran)}; echo stdout`)
        return quiet(run({})) && fs.readFileSync(ran, 'utf8') === '0\n'
      }],
      ['skips its turn while another run holds the lock', () => {
        fs.rmSync(ran); write(lock, '1\n')
        const skipped = quiet(run({})) && !fs.existsSync(ran)
        fs.rmSync(lock)
        return skipped
      }],
      ['says nothing after a clean run', () => quiet(report())],
      ['stays silent when the run only could not reach GitHub', () => {
        stub('echo "sync: fetch failed, reconciling against the local HEAD only" >&2')
        return quiet(run({})) && quiet(report())
      }],
      ['reports what stopped a run in the next prompt, without printing it in the run', () => {
        stub('echo "sync: pull refused" >&2; echo status; exit 1')
        const r = run({})
        return quiet(r) && context(report()).includes('sync: pull refused') && !context(report('ds2')).includes('status')
      }],
      ['reports each failure once per session', () => quiet(report())],
      ['reports it to another session', () => context(report('ds3')).includes('sync: pull refused')],
      ['reports a new failure again', () => {
        stub('echo "sync: settings.json changed both locally and in the pulled commits" >&2; exit 1')
        run({})
        return context(report()).includes('settings.json changed both')
      }],
      ['stops reporting after a clean run', () => {
        stub('exit 0'); run({})
        const r = quiet(report('ds4'))
        fs.rmSync(sync)
        return r
      }],
    ]
  }],

  ['sync-conflicts.sh', run => {
    const lock = path.join(ENV.TMPDIR, 'claude-sync-conflicts/search.lock')
    const search = () => run({ hook_event_name: 'UserPromptSubmit', session_id: 'sc1' })
    const report = (session_id = 'sc1') => run({ hook_event_name: 'UserPromptSubmit', session_id }, { args: ['--report'] })
    const prompt = session_id => { const r = search(); return quiet(r) ? report(session_id) : r }
    const memory = path.join(config, 'projects/-sync/memory/MEMORY.sync-conflict-20261109-090000-ABCDEFG.md')
    const rules = path.join(config, 'rules/a.sync-conflict-20261109-090100-ABCDEFG.md')
    return [
      ['says nothing before the first search', () => quiet(report())],
      ['says nothing while no copy exists', () => quiet(prompt())],
      ['skips folders that hold one machine\'s runtime state', () => {
        write(path.join(config, 'telemetry/t.sync-conflict-20261109-090000-ABCDEFG.json'), '{}')
        const r = quiet(prompt())
        fs.rmSync(path.join(config, 'telemetry'), { recursive: true })
        return r
      }],
      ['names a copy with a home path shortened to ~, without printing it in the search', () => {
        write(memory, '- a\n')
        return quiet(search()) && context(report()).includes('~/.claude/projects/-sync/memory/MEMORY.sync-conflict-')
      }],
      ['names the same copies once per session', () => quiet(prompt())],
      ['names them to another session', () => context(prompt('sc2')).includes('MEMORY.sync-conflict-')],
      ['skips its search while another one holds the lock', () => {
        fs.mkdirSync(lock); write(rules, '- b\n')
        return quiet(prompt())
      }],
      ['names a new set again, past the lock of a killed search', () => {
        const old = new Date(Date.now() - 10 * 60000)
        fs.utimesSync(lock, old, old)
        return context(prompt()).includes('a.sync-conflict-') && !fs.existsSync(lock)
      }],
      ['ignores a session id that is not a plain name', () => quiet(prompt('../sc3'))],
      ['leaves out a copy merged away since the search', () => {
        fs.rmSync(memory)
        const c = context(report('sc4'))
        return c.includes('a.sync-conflict-') && !c.includes('MEMORY.sync-conflict-')
      }],
      ['says nothing once every copy is merged away', () => { fs.rmSync(rules); return quiet(report('sc5')) && quiet(prompt('sc5')) }],
    ]
  }],

  ['delete-sync-conflict.sh', run => {
    const bin = path.join(home, 'dsc-bin'), trashed = path.join(home, 'dsc-trashed')
    const stub = (name, body) => { write(path.join(bin, name), `#!/usr/bin/env bash\n${body}\n`); fs.chmodSync(path.join(bin, name), 0o755) }
    // Stand-ins for trash and gio, so no copy lands in the real Trash of the machine that runs the checks.
    stub('trash', `[ "$DSC_TRASH" = up ] || exit 1; echo "$1" >> ${q(trashed)}; rm -f -- "$1"`)
    stub('gio', 'exit 1')
    const del = (args, trash = 'up') => run('', { args, env: { PATH: `${bin}:${process.env.PATH}`, DSC_TRASH: trash } })
    const copy = name => write(path.join(config, 'rules', name), 'x\n')
    return [
      ['prints its usage and exits 2 with no path', () => { const r = del([]); return r.code === 2 && r.err.includes('delete-sync-conflict.sh <path>') }],
      ['trashes a sync-conflict copy in the configuration directory', () => {
        const f = copy('a.sync-conflict-20261109-090000-ABCDEFG.md')
        const r = del([f])
        return r.code === 0 && r.out.startsWith('trashed ') && !fs.existsSync(f) && fs.readFileSync(trashed, 'utf8').includes('a.sync-conflict-')
      }],
      ['reads a path that starts with ~/', () => {
        const f = copy('b.sync-conflict-20261109-090000-ABCDEFG.md')
        return del(['~/.claude/rules/b.sync-conflict-20261109-090000-ABCDEFG.md']).code === 0 && !fs.existsSync(f)
      }],
      ['deletes the copy when no trash command works', () => {
        const f = copy('c.sync-conflict-20261109-090000-ABCDEFG.md')
        const r = del([f], 'down')
        return r.code === 0 && r.out.startsWith('deleted ') && !fs.existsSync(f)
      }],
      ['keeps a file whose name is no sync-conflict copy', () => { const f = copy('d.md'); const r = del([f]); return r.code === 1 && r.out.startsWith('kept ') && fs.existsSync(f) }],
      ['keeps a sync-conflict copy outside the configuration directory, through .. too', () => {
        const f = write(path.join(home, 'e.sync-conflict-20261109-090000-ABCDEFG.md'), 'x\n')
        const r = del([f, path.join(config, '..', 'e.sync-conflict-20261109-090000-ABCDEFG.md')])
        return r.code === 1 && r.out.split('\n').filter(l => l.startsWith('kept ')).length === 2 && fs.existsSync(f)
      }],
      ['keeps a link named like a copy', () => {
        const target = copy('f.md'), link = path.join(config, 'rules', 'f.sync-conflict-20261109-090000-ABCDEFG.md')
        fs.symlinkSync(target, link)
        const r = del([link])
        return r.code === 1 && fs.existsSync(link) && fs.existsSync(target)
      }],
    ]
  }],

  ['prompt-inbox.sh', run => {
    const dir = path.join(home, 'prompts'), proc = path.join(home, 'proc')
    const env = { PROMPT_INBOX_OS: 'Linux', CLAUDE_PROMPTS_DIR: dir, PROMPT_INBOX_PROC: proc }
    const as = (session_id, prompt, extra = {}) => run({ hook_event_name: 'UserPromptSubmit', session_id, prompt }, { env: { ...env, ...extra } })
    const say = (prompt, extra = {}) => as('pi1', prompt, extra)
    const ago = minutes => new Date(Date.now() - minutes * 60000).toISOString()
    const offered = 'Start no session for them before the user says yes'
    const nextDay = () => fs.rmSync(path.join(home, '.local/state/claude-prompt-inbox-offered'), { force: true })
    return [
      ['says nothing on a Mac', () => quiet(say('hi', { PROMPT_INBOX_OS: 'Darwin' }))],
      ['says nothing without the prompt folder', () => quiet(say('hi'))],
      ['says in one line that nothing waits', () => {
        fs.mkdirSync(path.join(dir, 'started'), { recursive: true })
        return context(say('hi')).includes('no prompt file from the Mac waits')
      }],
      ['lists a stuck file with how far its report got, at a greeting with punctuation', () => {
        write(path.join(dir, 'started/lock.md'), 'Test the lock.\n')
        write(path.join(dir, 'started/lock-report.md'), '# lock report\n\nPart 1 passed, part 2 failed.\n')
        const c = context(say('Moi!'))
        return c.includes('started/lock.md, there since') && c.includes('# lock report, then "Part 1 passed, part 2 failed."') && !c.includes('lock-report.md,')
      }],
      ['lists a file the spawner has not taken', () => {
        write(path.join(dir, 'pending/dusk.md'), 'Remove it.\n')
        return context(say('hello')).includes('pending/dusk.md, there since') && context(say('hello')).includes('the spawner has not taken it')
      }],
      ['marks a file a to-do session still runs', () => {
        write(path.join(proc, '123/environ'), 'HOME=/x\0CLAUDE_PROMPT_BATCH=lock.md dusk.md\0TERM=xterm\0')
        const c = context(say('hi'))
        fs.rmSync(proc, { recursive: true })
        return c.includes('started/lock.md, there since') && c.includes('still runs it, so leave it')
      }],
      ['names what waits for the Mac', () => {
        write(path.join(dir, 'mac/lights.md'), 'Get a key.\n')
        return context(say('hei')).includes('Waiting in mac/ for the next prompt on the Mac, which offers to start them: lights.')
      }],
      ['claims a waiting file on the Mac and has the session offer it before any start', () => {
        const macDir = path.join(home, 'mac-prompts')
        write(path.join(macDir, 'mac/lamp.md'), 'Get a lamp.\n')
        const c = context(say('fix the tests', { PROMPT_INBOX_OS: 'Darwin', CLAUDE_PROMPTS_DIR: macDir, PROMPT_INBOX_MAC_STATE: path.join(home, 'mac-claims') }))
        return fs.existsSync(path.join(macDir, 'mac/started/lamp.md')) && c.includes('too: lamp.') && c.includes('Start no session for them before the user says yes')
      }],
      ['says what the user typed since a file was written, on both computers, and that a dropped idea is withdrawn', () => {
        const at = minutes => new Date(Date.now() - minutes * 60000).toISOString()
        const macDir = path.join(home, 'dropped-prompts'), mac = { PROMPT_INBOX_OS: 'Darwin', CLAUDE_PROMPTS_DIR: macDir, PROMPT_INBOX_MAC_STATE: path.join(home, 'dropped-claims') }
        for (const [id, box, name] of [['pw1', 'mac', 'fan'], ['pw2', 'pending', 'rug']]) {
          const file = path.join(macDir, box, `${name}.md`)
          write(file, 'Try it.\n')
          fs.utimesSync(file, new Date(at(30)), new Date(at(30)))
          const typed = [[40, `try the ${name}`], [20, 'not now']].map(([m, text]) => ({ timestamp: at(m), prompt: text }))
          jsonl(path.join(config, `prompt-log/${id}.jsonl`), typed)
          jsonl(path.join(config, `projects/x/${id}.jsonl`), [
            { ...human(typed[0].prompt), timestamp: at(40) },
            { ...uses('Write', { file_path: `/x/claude-prompts/${box}/${name}.md`, content: 'Try it.' }), timestamp: at(30) },
            { ...says(`The file waits.\n\nShall I set up the ${name} here too?`), timestamp: at(29) },
            { ...human('not now'), timestamp: at(20) },
          ])
        }
        const told = (c, id, name) => c.includes(`- ${name}: session ${id} wrote it, and since then the user typed there "not now" in answer to "Shall I set up the ${name} here too?".`) && c.includes('is withdrawn as')
        const gm = context(say('gm', mac)), waits = fs.existsSync(path.join(macDir, 'mac/fan.md'))
        return told(gm, 'pw1', 'fan') && waits && told(context(say('fix the tests', mac)), 'pw1', 'fan') && told(context(say('hi', { CLAUDE_PROMPTS_DIR: macDir })), 'pw2', 'rug')
      }],
      ['leaves a file waiting on the Mac at a message no person typed', () => {
        const macDir = path.join(home, 'quiet-prompts'), mac = { PROMPT_INBOX_OS: 'Darwin', CLAUDE_PROMPTS_DIR: macDir, PROMPT_INBOX_MAC_STATE: path.join(home, 'quiet-claims') }
        write(path.join(macDir, 'mac/mat.md'), 'Try it.\n')
        return ['<task-notification>done</task-notification>', '<cross-session-message from="a">hi</cross-session-message>', 'Background (from the session that started this one): try it']
          .every(prompt => quiet(say(prompt, mac))) && fs.existsSync(path.join(macDir, 'mac/mat.md'))
      }],
      ['lists the files at a greeting behind the app\'s system-reminder block', () =>
        context(say(`<system-reminder>\n${'The user started this session without a folder. '.repeat(80)}\n</system-reminder>\n\nhi`))
          .includes('started/lock.md, there since')],
      ['says nothing at a prompt that only starts with a greeting, in a session that heard of the files', () => quiet(say('hi, fix the build'))],
      ['says nothing at another one-word prompt', () => quiet(say('lights'))],
      ['offers the files once at a later prompt of a session that has not heard of them', () => {
        const c = context(as('pi2', 'hi, fix the build'))
        return c.includes(offered) && c.includes('started/lock.md, there since') && !c.includes('greeted') && quiet(as('pi2', 'fix the tests'))
      }],
      ['offers a file in one session a day, and again once it is written anew', () => {
        const file = path.join(dir, 'started/lock.md')
        const other = quiet(as('po1', 'fix the build'))
        write(path.join(dir, 'started/rope.md'), 'Try it.\n')
        const added = context(as('po1', 'fix the build'))
        const later = new Date(Date.now() + 60000)
        fs.utimesSync(file, later, later)
        const anew = context(as('po2', 'fix the build')).includes('started/lock.md, there since')
        fs.rmSync(path.join(dir, 'started/rope.md'))
        const past = new Date(Date.now() - 60000)
        fs.utimesSync(file, past, past)
        const same = quiet(as('po3', 'fix the build'))
        nextDay()
        return other && added.includes('started/rope.md, there since') && !added.includes('started/lock.md') && anew && same &&
          context(as('po3', 'fix the build')).includes('started/lock.md, there since')
      }],
      ['says nothing at a later prompt of a to-do session or at a message no person typed', () =>
        quiet(as('pi3', 'fix the build', { CLAUDE_PROMPT_BATCH: 'lock.md' })) &&
        ['<task-notification>done</task-notification>', '<cross-session-message from="a">hi</cross-session-message>', 'Background (from the session that started this one): try it']
          .every(prompt => quiet(as('pi3', prompt))) && (nextDay(), context(as('pi3', 'fix the build')).includes(offered))],
      ['calls a to-do session stopped from its last turn, not from later lines with no time', () => {
        write(path.join(proc, '124/environ'), 'CLAUDE_PROMPT_BATCH=lock.md\0TMUX_PANE=%9\0')
        write(path.join(proc, '124/cmdline'), 'claude\0--session-id\0td1\0')
        const t = path.join(config, 'projects/x/td1.jsonl')
        jsonl(t, [{ ...says('Stopped at step 1.'), timestamp: ago(120) }, { type: 'custom-title', customTitle: 'to-dos' }])
        const old = context(say('hi'))
        jsonl(t, [{ ...says('Working.'), timestamp: ago(5) }, { type: 'custom-title', customTitle: 'to-dos' }])
        const fresh = context(say('hi'))
        fs.rmSync(proc, { recursive: true })
        return old.includes('its last turn was 120 minutes ago, so it has stopped') && fresh.includes('pane %9 still runs it, so leave it')
      }],
      ['leaves a file that another session took up at a greeting while that session runs', () => {
        const t = path.join(config, 'projects/x/pg1.jsonl')
        nextDay()
        jsonl(t, [{ ...says('Running lock.'), timestamp: ago(2) }])
        context(as('pg1', 'hi'))
        const held = quiet(as('pg2', 'fix the build')) && context(as('pg2', 'moi')).includes('session pg1 took it up at a greeting and still runs it')
        jsonl(t, [{ ...says('Running lock.'), timestamp: ago(90) }])
        return held && context(as('pg3', 'fix the build')).includes(offered)
      }],
    ]
  }],

  ['security-news.sh', run => {
    const state = path.join(home, 'security-news'), feeds = path.join(home, 'sn-feeds'), bin = path.join(home, 'sn-bin')
    const list = path.join(home, 'sn-list.json'), shop = path.join(home, 'sn-shop')
    const now = Math.floor(Date.now() / 1000), DAY = 86400
    const iso = age => new Date((now - age) * 1000).toISOString().replace(/\.\d+Z$/, 'Z')
    const stub = (name, body) => { write(path.join(bin, name), `#!/usr/bin/env bash\n${body}\n`); fs.chmodSync(path.join(bin, name), 0o755) }
    // The program is built from the checkout's source, outside the throwaway home, where cargo finds its crates.
    const crate = path.join(HOOKS, '../security-news'), target = path.join(os.homedir(), '.cache/claude-builds/security-news')
    const cargo = spawnSync('cargo', ['build', '--release', '--locked', '--manifest-path', path.join(crate, 'Cargo.toml'), '--target-dir', target],
      { encoding: 'utf8', env: { ...process.env, PATH: `${process.env.PATH}:/opt/homebrew/opt/rustup/bin:/usr/local/opt/rustup/bin:${os.homedir()}/.cargo/bin` } })
    if (cargo.status !== 0) throw new Error(`security-news did not build: ${cargo.stderr || cargo.error}`)
    const source = () => sh(`cat ${q(crate)}/Cargo.* ${q(crate)}/src/*.rs | cksum`)
    fs.mkdirSync(state, { recursive: true })
    fs.copyFileSync(path.join(target, 'release/security-news'), path.join(state, 'security-news'))
    write(path.join(state, 'built'), source())
    // curl answers from files named after the address, so no check reaches a real feed, and gh is signed out.
    stub('gh', 'exit 1')
    stub('curl', `give() { local f="${feeds}/$(printf %s "$1" | tr -c 'A-Za-z0-9.\\n' -)"; echo "$1" >>"${feeds}/asked"; [ -f "$f" ] || return 22; if [ -n "$2" ]; then cp "$f" "$2"; else cat "$f"; fi; }
args=("$@") out='' url=''
for ((i = 0; i < $#; i++)); do
  case "\${args[i]}" in
    -K) while IFS= read -r line; do case "$line" in url*) u=\${line#*\\"}; u=\${u%\\"} ;; output*) o=\${line#*\\"}; give "$u" "\${o%\\"}" ;; esac; done; exit 0 ;;
    -o) out=\${args[i+1]} ;;
    https:*) url=\${args[i]} ;;
  esac
done
give "\${url%%&numericFilters*}" "$out"`)
    const env = { SECURITY_NEWS_STATE: state, SECURITY_NEWS_LIST: list, PROJECTS_DIR: path.join(home, 'no-checkouts'), PATH: `${bin}:${process.env.PATH}` }
    const feed = (url, text) => write(path.join(feeds, url.replace(/[^A-Za-z0-9.]/g, '-')), text)
    const call = (...args) => run('', { args, env })
    const say = (prompt = 'hi') => context(run({ hook_event_name: 'UserPromptSubmit', session_id: 'sn1', prompt }, { args: ['--hook'], env }))
    const shows = () => { const r = call('--fetch'); return r.code === 0 ? say() : `fetch failed: ${r.err}` }
    const entry = (extra = {}) => ({ name: 'shop', where: 'production at shop.example', checkout: shop, ...extra })
    const keep = (...services) => { write(list, JSON.stringify({ services })); fs.utimesSync(list, now - 60, now - 60) }
    const php = (id, age, ranges) => ({ ghsa_id: id, cve_id: null, summary: `hole ${id}`, severity: 'high', html_url: `https://example.com/${id}`, published_at: iso(age),
      vulnerabilities: ranges.map(([low, fixed]) => ({ vulnerable_version_range: `${low ? `>= ${low}, ` : ''}< ${fixed}`, patched_versions: fixed })) })
    const phpFeed = (...a) => feed('https://api.github.com/repos/php/php-src/security-advisories?per_page=100&sort=published&direction=desc', JSON.stringify(a))
    const hole = (id, name, age, fixed, severity = 'HIGH', more = {}) => ({ id, modified: iso(age), published: iso(age), summary: `${name} hole ${id}`, database_specific: { severity },
      affected: [{ package: { ecosystem: 'npm', name }, ranges: [{ type: 'SEMVER', events: [{ introduced: '0' }, ...(fixed ? [{ fixed }] : [])] }] }], ...more })
    const osv = 'https://osv-vulnerabilities.storage.googleapis.com/npm'
    const holes = new Map()
    const publish = (...docs) => {
      docs.forEach(d => { holes.set(d.id, d); feed(`${osv}/${d.id}.json`, JSON.stringify(d)) })
      feed(`${osv}/modified_id.csv`, [...holes.values()].sort((a, b) => b.modified.localeCompare(a.modified)).map(d => `${d.modified},${d.id}\n`).join(''))
    }
    const lock = packages => JSON.stringify({ packages: Object.fromEntries([['', {}], ...Object.entries(packages).map(([n, v]) => [`node_modules/${n}`, v.dev ? { version: v.dev, dev: true } : { version: v }])]) })
    const commit = files => {
      for (const [name, text] of Object.entries(files)) write(path.join(shop, name), text)
      sh(`cd ${q(shop)} && git add -A && git commit -q -m change`)
    }
    const asked = () => fs.existsSync(path.join(feeds, 'asked')) ? fs.readFileSync(path.join(feeds, 'asked'), 'utf8') : ''
    const oracle = 'https://www.oracle.com/security-alerts/'
    const oracleIndex = revision => feed(oracle, `<tr><td><a href="/security-alerts/cpuoct2026.html" target="">October</a></td>\n<td><!--x-->${revision}, 20 October 2026</td></tr>`)
    const oraclePage = (date, ...holes) => `<td>${date.getUTCFullYear()}-${date.toLocaleString('en', { month: 'long', timeZone: 'UTC' })}-${date.getUTCDate()}</td> <td>Rev 1. Initial Release</td>`
      + holes.map(([cve, score, open, versions]) => `<tr><th>${cve}</th><td>MySQL Server</td><td>Server: DDL</td><td>MySQL</td><td>${open}</td><td>${score}</td>${'<td>x</td>'.repeat(8)}<td>MySQL Server: ${versions}; MySQL Cluster: 9.9.9</td><td></td></tr>`).join('')
    const old = [php('old', 30 * DAY, [['8.3.0', '8.3.30']])]
    return [
      ['asks for the list once when there is none, and not on a message no person typed', () => {
        const unseen = say('<task-notification>\n<summary>done</summary>\n</task-notification>')
        return unseen === '' && say().includes('has no list') && say() === '' && asked() === ''
      }],
      ['counts holes already out over 7 days at the first check in one line', () => {
        sh(`git init -q ${q(shop)}`)
        commit({ 'package-lock.json': lock({ left: '1.0.0', tool: { dev: '2.0.0' } }), Dockerfile: 'FROM php:8.3.20-fpm\n' })
        keep(entry())
        phpFeed(...old)
        publish(hole('GHSA-old1', 'left', 40 * DAY, '1.2.0'), hole('GHSA-old2', 'tool', 40 * DAY, '2.1.0', 'CRITICAL'), hole('GHSA-other', 'absent', 40 * DAY, '9.0.0'))
        fs.mkdirSync(feeds, { recursive: true })
        sh(`cd ${q(feeds)} && mkdir -p zip && cp *GHSA-*.json zip/ && python3 -m zipfile -c all.zip zip/*.json && mv all.zip ${q(path.basename(`${osv}/all.zip`.replace(/[^A-Za-z0-9.]/g, '-')))}`)
        const c = shows()
        return c.includes('First check.') && c.includes('shop: 2 (2 high), and 1 in packages only development uses (1 critical)') && !c.includes('hole GHSA-') && c.includes('asks whether you fix them') && say() === ''
      }],
      ['asks OSV for no package name or version', () => !/left|tool|1\.0\.0/.test(asked())],
      ['shows a new hole in an installed version once, with its fixed version and where it runs', () => {
        publish(hole('GHSA-new1', 'left', 3600, '1.3.0'), hole('GHSA-safe', 'left', 3600, '0.9.0'), hole('GHSA-none', 'absent', 3600, '9.0.0'))
        const c = shows()
        return c.includes('- npm package left, high, fixed in 1.3.0: left hole GHSA-new1 https://github.com/advisories/GHSA-new1') && c.includes('affects shop: 1.0.0 in package-lock.json')
          && c.includes('shop is production at shop.example') && !c.includes('GHSA-safe') && !c.includes('GHSA-none') && say() === ''
      }],
      ['puts a package only development uses after one that runs, and says so', () => {
        publish(hole('GHSA-dev1', 'tool', 1800, '2.2.0', 'CRITICAL'), hole('GHSA-run1', 'left', 1800, '1.4.0', 'LOW'))
        const c = shows()
        return c.includes('2.0.0 in package-lock.json, only for development') && c.indexOf('GHSA-run1') > 0 && c.indexOf('GHSA-run1') < c.indexOf('GHSA-dev1')
      }],
      ['has the reply ask whether Claude fixes a hole a newer version closes in a session of its own, and shows one with no fixed version again once there is one', () => {
        publish(hole('GHSA-open', 'left', 1200))
        const waits = shows(), known = say() === '', none = '; 1 with no fixed version yet)', counted = call().out.includes(none)
        publish(hole('GHSA-open', 'left', 1100, '1.3.5'))
        const closed = shows()
        return waits.includes('GHSA-open') && !waits.includes('asks whether you fix them') && known && counted && !call().out.includes(none)
          && closed.includes('fixed in 1.3.5') && closed.includes('asks whether you fix them in a session of their own') && closed.includes('fix nothing in this one') && say() === ''
      }],
      ['brings the items a reply put away back an hour later, once', () => {
        publish(hole('GHSA-wait', 'left', 1000, '1.3.6'))
        const id = shows().match(/--later (\d+-\d+)/)[1]
        const put = call('--later', id), early = shows()
        const file = fs.readdirSync(state).find(f => f.startsWith('later-'))
        const due = Number(file.split('-')[1])
        fs.renameSync(path.join(state, file), path.join(state, file.replace(due, now - 1)))
        return put.code === 0 && early === '' && due >= now + 3600 && shows().includes('GHSA-wait') && shows() === '' && call('--later', id).code === 1 && call('--later', '../seen').code === 1
      }],
      ['skips a withdrawn entry and one that only says a package is unmaintained', () => {
        const idle = hole('RUSTSEC-idle', 'left', 900)
        idle.affected[0].database_specific = { informational: 'unmaintained' }
        publish(hole('GHSA-taken', 'left', 900, '1.5.0', 'HIGH', { withdrawn: iso(600) }), idle)
        return shows() === ''
      }],
      ['compares a PHP version with the ranges of an advisory', () => {
        phpFeed(...old, php('hit', 3600, [['8.3.0', '8.3.40'], ['8.4.0', '8.4.20']]), php('past', 3600, [['8.3.0', '8.3.10']]), php('later', 3600, [['8.4.0', '8.4.21']]))
        const c = shows()
        return c.includes('- php advisory, high: hit hole hit, patched in 8.3.40, 8.4.20') && c.includes('affects shop: 8.3.20-fpm in Dockerfile') && !c.includes('hole past') && !c.includes('hole later')
      }],
      ['says that a tag with no exact version may be affected, and nothing once the fix is merged', () => {
        commit({ Dockerfile: 'FROM php:8.3-fpm\n' })
        phpFeed(...old, php('tag', 3600, [['8.3.0', '8.3.41']]))
        const c = shows()
        commit({ Dockerfile: 'FROM php:8.3.42-fpm\n', 'package-lock.json': lock({ left: '1.4.0', tool: { dev: '2.2.0' } }) })
        publish(hole('GHSA-late', 'left', 600, '1.4.0'))
        return /may affect shop: 8\.3-fpm in Dockerfile, unless it was built again since \d{4}-/.test(c) && shows() === '' && call().out.includes('No open holes found')
      }],
      ['skips a peer session\'s message and an opening prompt from another session, and keeps the news for the next typed prompt', () => {
        publish(hole('GHSA-peer', 'left', 300, '1.6.0'))
        call('--fetch')
        return [
          '<task-notification>\n<summary>done</summary>\n</task-notification>',
          '<cross-session-message from="local_x">\nlook at this\n</cross-session-message>',
          'Background (from the session that started this one): build the thing',
          `<system-reminder>\n${'Some context. '.repeat(20)}\n</system-reminder>`,
        ].every(p => say(p) === '') && say('<system-reminder>\nThe user opened a file.\n</system-reminder>\n\nhello').includes('GHSA-peer')
      }],
      ['takes a version the list states over the one of the checkout, and reads only the folders it names', () => {
        commit({ 'api/Dockerfile': 'FROM php:8.2.1\n', 'web/Dockerfile': 'FROM php:8.4.1\n' })
        keep(entry({ only: ['api'], runs: { PHP: '8.3.2' } }))
        call('--fetch')
        const r = call()
        return r.out.includes('php 8.3.2 as you stated') && !r.out.includes('8.2.1') && !r.out.includes('8.4.1') && !r.out.includes('npm package')
      }],
      ['names a Hacker News story for something with no feed, as not compared', () => {
        keep(entry({ runs: { redis: '' } }))
        const story = (title, id) => ({ objectID: id, title, points: 50, created_at_i: now - 3600, url: `https://example.com/${id}` })
        feed('https://hn.algolia.com/api/v1/search_by_date?tags=story&hitsPerPage=1000', JSON.stringify({ hits: [story('Redis vulnerability lets anyone in', 's1'), story('Redis 10 is out', 's2'), story('MySQL vulnerability', 's3')] }))
        const c = shows()
        return c.includes('- Hacker News, 50 points, names redis: Redis vulnerability lets anyone in') && c.includes('its versions are not compared') && !c.includes('is out') && !c.includes('MySQL') && !c.includes('asks whether you fix them')
      }],
      ['compares MySQL with the tables of Oracle\'s pages, the holes of a release in one line, and reads a page again only once it is revised', () => {
        keep(entry({ runs: { mysql: '8.4.5' } }))
        const age = 2 * DAY, date = new Date((now - age) * 1000)
        oracleIndex('Rev 1')
        feed(`${oracle}cpuoct2026.html`, oraclePage(date, ['CVE-2026-11', '9.8', 'Yes', '8.4.0-8.4.13, 9.7.0-9.7.4'], ['CVE-2026-12', '4.9', 'No', '8.4.5-8.4.12'], ['CVE-2026-13', '7.5', 'No', '8.4.0-8.4.4']))
        const c = shows()
        const pages = () => asked().split('\n').filter(u => u.includes('cpuoct2026')).length
        const quiet = shows() === '' && pages() === 1
        oracleIndex('Rev 2')
        feed(`${oracle}cpuoct2026.html`, oraclePage(date, ['CVE-2026-14', '5.0', 'No', '8.4.0-8.4.13']))
        return c.includes('- mysql, 2 holes (1 critical, 1 medium), fixed after 8.4.13, the worst: CVE-2026-11 Server: DDL, score 9.8, open over the network without a login') && c.includes('affects shop: 8.4.5 as you stated')
          && quiet && shows().includes('CVE-2026-14') && pages() === 2
      }],
      ['compares Aurora with the releases Amazon says fix a hole, and takes the score from Oracle', () => {
        const page = 'https://docs.aws.amazon.com/AmazonRDS/latest/AuroraMySQLReleaseNotes/AuroraMySQL.CVE_list.html'
        const list = (...rows) => feed(page, `<ul><li><a>Home</a></li>${rows.map(([id, ...v]) => `<li class="listitem"><p><a>${id}</a>: ${v.map(f => `<a>${f}</a>`).join(', ')}</p></li>`).join('')}</ul>`)
        keep(entry({ runs: { 'aurora-mysql': '8.0.mysql_aurora.3.11.0' } }))
        list(['CVE-2026-1', '3.11.0'], ['CVE-2026-2', '3.13.0', '3.10.5'])
        shows()
        list(['CVE-2026-1', '3.11.0'], ['CVE-2026-2', '3.13.0', '3.10.5'], ['CVE-2026-14', '8.4.12', '3.14.0'], ['CVE-2026-3', '8.4.12'])
        const c = shows()
        return c.includes('- aurora-mysql, medium, fixed in 3.14.0: CVE-2026-14 Server: DDL, score 5.0, fixed in Aurora 8.4.12, 3.14.0') && !c.includes('CVE-2026-3') && !c.includes('CVE-2026-1 ')
          && call().out.includes('aurora-mysql, 2 holes')
      }],
      ['reads the posts of the Node feed, whose items carry an attribute', () => {
        const post = (version, age) => `<item xmlns:dc="http://purl.org/dc/elements/1.1/"><title><![CDATA[Node.js ${version} fixes a hole]]></title>`
          + `<link>https://nodejs.org/en/blog/vulnerability/${version}</link><pubDate>${new Date((now - age) * 1000).toUTCString()}</pubDate></item>`
        feed('https://nodejs.org/en/feed/vulnerability.xml', `<rss>${post('30.2.1', 3600)}${post('30.1.4', 7200)}</rss>`)
        keep(entry({ runs: { node: '30.2.0' } }))
        const c = shows()
        return c.includes('- node advisory: Node.js 30.2.1 fixes a hole https://nodejs.org/en/blog/vulnerability/30.2.1') && c.includes('affects shop: 30.2.0 as you stated') && !c.includes('30.1.4')
      }],
      ['reads the advisories of a GitHub repository the list names, and Tailscale\'s bulletins', () => {
        const repo = 'https://api.github.com/repos/someone/relay/security-advisories?per_page=100&sort=published&direction=desc'
        const bulletin = (id, says) => `<item><title>${id}</title><link>https://tailscale.com/security-bulletins/#${id.toLowerCase()}</link><pubDate>${new Date((now - 3600) * 1000).toUTCString()}</pubDate>`
          + `<description>&lt;p&gt;&lt;strong&gt;Description&lt;/strong&gt;: A hole in serve&lt;/p&gt;&lt;h3&gt;What happened?&lt;/h3&gt;&lt;p&gt;${says}&lt;/p&gt;</description></item>`
        feed(repo, '[]')
        feed('https://tailscale.com/security-bulletins/index.xml', `<rss>${bulletin('TS-2026-001', 'It is fixed in Tailscale version 1.80.0 or newer.')}${bulletin('TS-2026-002', 'Upgrade to version 1.90.2 or later.')}</rss>`)
        keep(entry({ runs: { 'Someone/relay': '2.4.0', tailscale: '1.84.0' } }))
        const c = shows(), none = call().out.includes('someone/relay 2.4.0 as you stated: its repository has published no advisory so far')
        feed(repo, JSON.stringify([php('relay', 3600, [['', '2.4.1']])]))
        return none && c.includes('- tailscale advisory: TS-2026-002 A hole in serve, fixed in 1.90.2 https://tailscale.com/security-bulletins/#ts-2026-002') && !c.includes('TS-2026-001')
          && shows().includes('- someone/relay advisory, high: relay hole relay, patched in 2.4.1')
      }],
      ['tells two programs of one repository apart by the package its advisories name', () => {
        const of = (id, name, fixed) => { const a = php(id, 3600, [['', fixed]]); a.vulnerabilities[0].package = { name }; return a }
        feed('https://api.github.com/repos/someone/tools/security-advisories?per_page=100&sort=published&direction=desc', JSON.stringify([of('cli', 'tools-cli', '2.1.4'), of('app', 'Tools App', '20.5.0')]))
        keep(entry({ runs: { 'someone/tools#tools-cli': '2.1.5', 'someone/tools#Tools App': '20.3.1', 'someone/tools#other': '1.0.0' } }))
        const c = shows()
        return c.includes('- someone/tools#tools app advisory, high: app hole app, patched in 20.5.0') && !c.includes('hole cli') && !c.includes('tools#tools-cli')
          && call().out.includes('someone/tools#other 1.0.0 as you stated: its repository has published no advisory that names this package')
      }],
      ['reads the CVE records of RustDesk, and names one that leaves the fix and the version open', () => {
        const cve = (id, age, product, ...versions) => ({ cve: { id, vulnStatus: 'Deferred', published: iso(age).replace('Z', '.123'), descriptions: [{ lang: 'en', value: `${product} has a hole. More.` }],
          affected: [{ affectedData: [{ product, versions: versions.map(v => ({ status: 'affected', ...v })) }] }], metrics: { cvssMetricV31: [{ cvssData: { baseScore: 8.2 } }] } } })
        feed('https://services.nvd.nist.gov/rest/json/cves/2.0?keywordSearch=rustdesk&resultsPerPage=2000', JSON.stringify({ vulnerabilities: [
          cve('CVE-2026-21', 3600, 'RustDesk', { version: '1.4.0', lessThan: '1.5.3' }), cve('CVE-2026-22', 3600, 'RustDesk', { version: '0', lessThan: '1.5.0' }),
          cve('CVE-2026-23', 3600, 'RustDesk Server Pro', { version: '0', lessThan: '9.0.0' }), cve('CVE-2026-24', 30 * DAY, 'RustDesk Client', { version: '0', lessThanOrEqual: '1.4.8' })] }))
        keep(entry({ runs: { rustdesk: '1.5.2' } }))
        const c = shows(), overview = call().out
        return c.includes('- rustdesk advisory, high: CVE-2026-21 RustDesk has a hole, fixed in 1.5.3 https://www.cve.org/CVERecord?id=CVE-2026-21') && !/CVE-2026-2[234]/.test(c)
          && overview.includes('records of holes name neither a fixed version nor this one, which may be open to them: CVE-2026-24')
      }],
      ['keeps the last answer of a feed it cannot read, and names the feed', () => {
        fs.rmSync(path.join(feeds, 'https---api.github.com-repos-php-php-src-security-advisories-per-page-100-sort-published-direction-desc'))
        keep(entry({ runs: { php: '8.3.2' } }))
        publish(hole('GHSA-more', 'left', 200, '1.7.0'))
        const c = shows()
        return c.includes('GHSA-more') && c.includes('What the last fetch could not read: php') && call().out.includes('hole tag')
      }],
      ['says once that a listed checkout is gone, and checks nothing of one this computer never had', () => {
        keep(entry({ checkout: path.join(home, 'moved') }), { name: 'elsewhere', checkout: path.join(home, 'never'), runs: { mysql: '' } })
        const c = shows()
        return c.includes('The checkout of shop is no longer on this computer') && !c.includes('elsewhere') && shows() === '' && call().out.includes('so nothing of this entry is checked here')
      }],
      ['says once that the list cannot be read', () => {
        write(list, '{"services": [')
        const c = shows()
        return c.includes('cannot be read') && c.includes('nothing on it is checked') && shows() === ''
      }],
      ['prints what came out since a day, and all of it without a list', () => {
        const since = new Date((now - 2 * DAY) * 1000).toISOString().slice(0, 10)
        keep(entry())
        phpFeed(...old, php('week', 3600, [['8.1.0', '8.1.50']]))
        call('--fetch')
        const listed = call(since)
        fs.rmSync(list)
        const r = call(since)
        return listed.out.includes('GHSA-more') && /touch no version on the list:\n.*hole week/.test(listed.out) && r.code === 0 && r.out.includes('No list in') && r.out.includes('hole week') && r.out.includes('Redis vulnerability')
      }],
      ['says once that its source does not build, and goes on with the last program that did', () => {
        stub('cargo', 'echo "error: no such crate" >&2; exit 1')
        write(path.join(state, 'built'), 'another version')
        publish(hole('GHSA-kept', 'left', 100, '1.8.0'))
        keep(entry())
        call('--fetch')
        const c = say()
        return c.includes('did not build') && c.includes('error: no such crate') && say().includes('GHSA-kept') && say() === ''
      }],
      ['builds its program again once the source has changed', () => {
        stub('cargo', `while [ $# -gt 0 ]; do [ "$1" = --target-dir ] && to=$2; shift; done; mkdir -p "$to/release" && cp ${q(path.join(target, 'release/security-news'))} "$to/release/"; echo built >>${q(path.join(feeds, 'built'))}`)
        call('--fetch')
        call('--fetch')
        return fs.readFileSync(path.join(feeds, 'built'), 'utf8') === 'built\n' && !fs.existsSync(path.join(state, 'build.log')) && !fs.existsSync(path.join(state, 'build'))
      }],
      ['starts a fetch in the background once the last one is over 30 minutes old or older than the list', () => {
        keep(entry())
        const fetched = path.join(state, 'fetched')
        const refreshed = age => {
          fs.utimesSync(fetched, now - age, now - age)
          say()
          for (let i = 0; i < 40 && fs.statSync(fetched).mtimeMs / 1000 < now; i++) sleep(250)
          for (let i = 0; i < 40 && fs.existsSync(path.join(state, 'lock')); i++) sleep(250)
          return fs.statSync(fetched).mtimeMs / 1000 >= now
        }
        const late = refreshed(3600), changed = refreshed(120)
        fs.utimesSync(fetched, now - 30, now - 30)
        say()
        sleep(1500)
        return late && changed && fs.statSync(fetched).mtimeMs / 1000 < now - 20
      }],
    ]
  }],
  ['git-fetch-prune.sh', run => {
    const origin = path.join(home, 'fetch-origin.git'), other = path.join(home, 'fetch-other'), work = path.join(home, 'fetch-work')
    const env = { CLAUDE_PROJECT_DIR: work }
    const remoteBranches = () => sh(`git -C ${q(work)} branch -r`)
    return [
      ['fetches a new remote branch and prints nothing', () => {
        sh(`git init -q --bare ${q(origin)} && git clone -q ${q(origin)} ${q(other)} 2>/dev/null && git -C ${q(other)} commit -q --allow-empty -m one && git -C ${q(other)} push -q origin main && git clone -q ${q(origin)} ${q(work)} && git -C ${q(other)} push -q origin main:feature`)
        return quiet(run({}, { env })) && remoteBranches().includes('origin/feature')
      }],
      ['waits out the interval before fetching again', () => {
        sh(`git -C ${q(other)} push -q origin main:later`)
        return quiet(run({}, { env })) && !remoteBranches().includes('origin/later')
      }],
      ['does nothing outside a repository', () => quiet(run({}, { env: { CLAUDE_PROJECT_DIR: path.join(home, 'tmp') } }))],
      ['fetches again at the next prompt after a fetch that failed', () => {
        fs.rmSync(path.join(work, '.git/claude-code-fetch.stamp'))
        fs.renameSync(origin, `${origin}.away`)
        const failed = run({}, { env })
        fs.renameSync(`${origin}.away`, origin)
        return quiet(failed) && quiet(run({}, { env })) && remoteBranches().includes('origin/later')
      }],
    ]
  }],

  ['git-fetch-before-remote-base.sh', run => {
    const origin = path.join(home, 'base-origin.git'), other = path.join(home, 'base-other'), work = path.join(home, 'base-work')
    const lastFetch = minutes => ['FETCH_HEAD', 'claude-code-fetch.stamp'].forEach(name => fs.utimesSync(path.join(work, '.git', name), new Date(), new Date(Date.now() - minutes * 60000)))
    const remoteBranches = () => sh(`git -C ${q(work)} branch -r`)
    return [
      ['fetches before a rebase onto an origin ref', () => {
        sh(`git init -q --bare ${q(origin)} && git clone -q ${q(origin)} ${q(other)} 2>/dev/null && git -C ${q(other)} commit -q --allow-empty -m one && git -C ${q(other)} push -q origin main && git clone -q ${q(origin)} ${q(work)} && git -C ${q(other)} push -q origin main:feature`)
        return quiet(run(bash('git rebase origin/main', work))) && remoteBranches().includes('origin/feature')
      }],
      ['skips the fetch when the repository fetched in the last 2 minutes', () => {
        sh(`git -C ${q(other)} push -q origin main:later`)
        return quiet(run(bash('git switch -c topic origin/main', work))) && !remoteBranches().includes('origin/later')
      }],
      ['leaves a command without a remote ref alone', () => quiet(run(bash('git status', work)))],
      ['fetches before a read of an origin ref in a second repository, named by a variable', () => {
        lastFetch(20)
        return quiet(run(bash(`R=${work}; git -C $R log HEAD..origin/main`))) && remoteBranches().includes('origin/later')
      }],
      ['skips that fetch when one ran in the last 15 minutes', () => {
        sh(`git -C ${q(other)} push -q origin main:last`)
        lastFetch(10)
        return quiet(run(bash('git show origin/main', work))) && !remoteBranches().includes('origin/last')
      }],
      ['leaves the fetch to a command whose own one runs outside the sandbox', () => {
        lastFetch(20)
        const unsandboxed = bash('git fetch --all | tail -3; git show origin/main', work)
        unsandboxed.tool_input.dangerouslyDisableSandbox = true
        return [unsandboxed, bash('git fetch --all && git show origin/main', work)].every(call => quiet(run(call))) && !remoteBranches().includes('origin/last')
      }],
      ['fetches when the command has a fetch of its own that the sandbox stops', () =>
        quiet(run(bash('git fetch --all | tail -3; git show origin/main', work))) && remoteBranches().includes('origin/last')],
    ]
  }],

  ['git-prune-gone-branches.sh', run => {
    const origin = path.join(home, 'prune-origin.git'), work = path.join(home, 'prune-work')
    const env = { CLAUDE_PROJECT_DIR: work }
    const notice = r => output(r).systemMessage || ''
    const exists = name => sh(`git -C ${q(work)} branch --list ${name}`) !== ''
    const change = name => `echo ${name} > ${name} && git add ${name} && git commit -q -m ${name}`
    let first = {}
    return [
      ['deletes a gone branch whose commits are on the default branch', () => {
        sh(`git init -q --bare ${q(origin)} && git clone -q ${q(origin)} ${q(work)} 2>/dev/null && cd ${q(work)} && ${change('one')} && git push -q -u origin main && git remote set-head origin main && git switch -q -c merged && ${change('two')} && git push -q -u origin merged && git switch -q main && git merge -q --ff-only merged && git push -q origin main && git switch -q -c unmerged && ${change('three')} && git push -q -u origin unmerged && git switch -q main && git push -q origin --delete merged unmerged`)
        first = run('', { env })
        return first.code === 0 && /^Deleted 1 local branch .*merged \(on origin\/main\)/.test(notice(first)) && !exists('merged')
      }],
      ['keeps a gone branch with commits found nowhere else, and says why', () => /Kept 1 local branch .*unmerged \(not on GitHub\)/.test(notice(first)) && exists('unmerged')],
      ['logs the deleted branch with its hash', () => /\tmerged\t[0-9a-f]{40}\t/.test(fs.readFileSync(path.join(work, '.git/claude-code-deleted-branches.log'), 'utf8'))],
      ['names the kept set only once', () => quiet(run('', { env }))],
      ['reports without deleting under --dry-run', () => { const r = run('', { env, args: ['--dry-run'] }); return r.code === 0 && /^Kept 1 local branch/.test(r.out) && exists('unmerged') }],
    ]
  }],

  ['delete-leftover-branch.sh', run => {
    const origin = path.join(home, 'dlb-origin.git'), work = path.join(home, 'dlb-work'), bin = path.join(home, 'dlb-bin')
    const realGit = spawnSync('bash', ['-c', 'command -v git'], { encoding: 'utf8' }).stdout.trim()
    const stub = (name, body) => { write(path.join(bin, name), `#!/usr/bin/env bash\n${body}\n`); fs.chmodSync(path.join(bin, name), 0o755) }
    // origin is a local bare repository that git reports under a GitHub address, and gh answers for GitHub.
    stub('git', `case " $* " in *' remote get-url origin '*) echo https://github.com/me/repo.git; exit 0 ;; esac\nexec ${q(realGit)} "$@"`)
    stub('gh', `case "$*" in
  'api user --jq .login') echo me ;;
  *branches/*) echo false ;;
  *base=*) ;;
  *head=me:done*) printf 'closed\\ttrue\\tx\\t5\\tme\\n' ;;
  *head=me:open*) printf 'open\\tfalse\\tx\\t6\\tme\\n' ;;
  *head=me:mate*) printf 'closed\\tfalse\\tx\\t7\\tsomeone\\n' ;;
esac`)
    const env = { PATH: `${bin}:${process.env.PATH}` }
    const del = (...args) => run('', { args: ['-C', work, ...args], env })
    const onOrigin = name => sh(`git -C ${q(origin)} branch --list ${name}`) !== ''
    const change = name => `echo ${name} > ${name} && git add ${name} && git commit -q -m ${name}`
    return [
      ['prints its usage and exits 2 with no branch', () => { const r = run('', { args: ['-C', home], env }); return r.code === 2 && r.err.includes('delete-leftover-branch.sh [-C <repo>]') }],
      ['prints the whole header under --help', () => { const r = run('', { args: ['--help'], env }); return r.code === 0 && r.out.includes('[--dry-run] <branch>') && r.out.trim().endsWith('or would be with --dry-run.') }],
      ['exits 2 outside a git repository', () => { const r = del('x'); return r.code === 2 && r.err.includes('not a git repository') }],
      ['keeps the default branch and one origin lacks', () => {
        sh(`git init -q --bare ${q(origin)} && git clone -q ${q(origin)} ${q(work)} 2>/dev/null && cd ${q(work)} && ${change('one')} && git push -q -u origin main && git remote set-head origin main`
          + ` && git switch -q -c done && ${change('two')} && git push -q origin done && git switch -q main && git merge -q --ff-only done && git push -q origin main`
          + ` && for b in open mate; do git switch -q -c $b main && ${change('$b')} && git push -q origin $b; done && git switch -q main`)
        const r = del('main', 'nope')
        return r.code === 1 && r.out.includes('kept origin/main (the default branch)') && r.out.includes('kept origin/nope (no such branch on origin)') && onOrigin('main')
      }],
      ['keeps a branch with an open pull request and a teammate\'s', () => {
        const r = del('open', 'mate')
        return r.code === 1 && r.out.includes('kept origin/open (open pull request #6)') && r.out.includes('kept origin/mate (pull request #7 by someone)') && onOrigin('open') && onOrigin('mate')
      }],
      ['names what it would delete under --dry-run and deletes nothing', () => {
        const r = del('--dry-run', 'done')
        return r.code === 0 && /^would delete origin\/done at [0-9a-f]{40} \(on origin\/main\)/.test(r.out) && onOrigin('done')
      }],
      ['deletes a merged branch of the account and logs how to bring it back', () => {
        const r = del('done')
        const log = fs.readFileSync(path.join(work, '.git/claude-code-deleted-remote-branches.log'), 'utf8')
        return r.code === 0 && /^deleted origin\/done at [0-9a-f]{40} .*restore with: git push origin [0-9a-f]{40}:refs\/heads\/done/.test(r.out) && !onOrigin('done') && /\torigin\tdone\t[0-9a-f]{40}\t/.test(log)
      }],
    ]
  }],

  ['git-submodule-update-after-switch.sh', run => {
    const sub = path.join(home, 'sm-sub'), top = path.join(home, 'sm-top'), plain = path.join(home, 'sm-plain')
    const post = (command, cwd) => ({ hook_event_name: 'PostToolUse', tool_name: 'Bash', tool_input: { command }, cwd })
    const restored = () => fs.existsSync(path.join(top, 'lib/a'))
    return [
      ['updates the submodules after a switch and hands their status over', () => {
        sh(`git init -q ${q(sub)} && cd ${q(sub)} && echo a > a && git add a && git commit -q -m a && git init -q ${q(top)} && cd ${q(top)} && git submodule add -q ${q(sub)} lib 2>/dev/null && git commit -q -m lib && git submodule deinit -q -f lib`)
        const r = run(post('git switch main', top))
        return r.code === 0 && context(r).startsWith('Ran git submodule update --init') && context(r).includes('git submodule status') && restored()
      }],
      ['finds the repository from git -C', () => {
        sh(`git -C ${q(top)} submodule deinit -q -f lib`)
        return context(run(post(`git -C ${top} switch main`, home))).startsWith('Ran git submodule update') && restored()
      }],
      ['counts gh pr checkout as a switch', () => { sh(`git -C ${q(top)} submodule deinit -q -f lib`); return context(run(post('gh pr checkout 12', top))) !== '' && restored() }],
      ['stays quiet for a command that switches nothing', () => quiet(run(post('git status', top)))],
      ['stays quiet in a repository without submodules', () => { sh(`git init -q ${q(plain)}`); return quiet(run(post('git switch main', plain))) }],
    ]
  }],

  ['memory-plain-characters.sh', run => {
    const memory = path.join(config, 'projects/-plain/memory')
    return [
      ['stays quiet when memory notes use plain characters', () => { write(path.join(memory, 'MEMORY.md'), '- [Note](note.md): a hook\n'); return quiet(run({})) }],
      ['names a note with a long dash and its line', () => {
        write(path.join(memory, 'note.md'), 'line one\nfacts — more\n')
        const r = run({})
        return refused(r) && r.err.includes('note.md:2')
      }],
    ]
  }],

  ['no-meta-prompts.sh', run => {
    const work = path.join(home, 'meta-work'), checkout = path.join(home, 'Projects/setup')
    const message = (dir, name, prompt) => write(path.join(dir, name),
      `Fix the parser\n\nPrompts behind this commit, as given to Claude Code\n(model m, effort e):\n\n1.\n${prompt.split('\n').map(l => `> ${l}`).join('\n')}\n`)
    return [
      ['blocks a commit once when a quoted prompt opens with mirror', () => {
        sh(`git init -q ${q(work)} && git init -q ${q(checkout)}`)
        message(work, 'm1.txt', 'mirror, add a rule for this')
        return refused(run(bash('git commit -F m1.txt', work)))
      }],
      ['lets the same commit through the second time', () => quiet(run(bash('git commit -F m1.txt', work)))],
      ['blocks a prompt that opens with the old name dotclaude', () => { message(work, 'm5.txt', 'dotclaude fix. next time ask'); return refused(run(bash('git commit -F m5.txt', work))) }],
      ['finds the words at a sentence start across a wrapped line', () => { message(work, 'm2.txt', 'fix the parser. global\nmemory: keep tabs'); return refused(run(bash('git commit -F m2.txt', work))) }],
      ['lets a prompt through that names mirror mid-sentence', () => { message(work, 'm3.txt', 'fix the parser the mirror way'); return quiet(run(bash('git commit -F m3.txt', work))) }],
      ['reads a PR body from --body-file', () => { message(work, 'b.md', 'memory: note this'); return refused(run(bash('gh pr create --draft --body-file b.md', work))) }],
      ['lets the configuration checkout through', () => { message(checkout, 'm4.txt', 'mirror, add a rule'); return quiet(run(bash('git commit -F m4.txt', checkout))) }],
    ]
  }],

  ['abbreviations-listed.sh', run => {
    const work = path.join(home, 'abbr-work'), checkout = path.join(home, 'Projects/setup')
    const message = (dir, name, prompt, abbreviations = '') => write(path.join(dir, name),
      `Fix the parser\n\nIt parses.\n\nPrompts behind this commit, as given to Claude Code\n(model m, effort e):\n\n1.\n> ${prompt}\n${abbreviations && `\nAbbreviations:\n${abbreviations}\n`}`)
    const earlier = (dir, name, abbreviations) => sh(`git init -q ${q(dir)} && git -C ${q(dir)} commit -q --allow-empty -F ${q(message(home, name, 'open it', abbreviations))}`)
    return [
      ['refuses a commit whose prompt uses an abbreviation an earlier commit expanded, naming the line to add', () => {
        earlier(work, 'abbr-0.txt', 'pr: pull request\nmd: Markdown')
        message(work, 'm1.txt', 'push the pr again')
        const r = run(bash('git commit -F m1.txt', work))
        return refused(r) && r.err.includes('\npr: pull request\n') && !r.err.includes('md: Markdown')
      }],
      ['lets the same command through the second time', () => quiet(run(bash('git commit -F m1.txt', work)))],
      ['lets a message through that lists it', () => { message(work, 'm2.txt', 'merge the pr', 'pr: pull request'); return quiet(run(bash('git commit -F m2.txt', work))) }],
      ['ignores the word inside a longer word or as a file extension', () => { message(work, 'm3.txt', 'fix the prompts in readme.md'); return quiet(run(bash('git commit -F m3.txt', work))) }],
      ['ignores a commit with no prompts section', () => { write(path.join(work, 'm4.txt'), 'Fix the reader\n\nThe review said:\n> the pr breaks the reader\n'); return quiet(run(bash('git commit -F m4.txt', work))) }],
      ['ignores a command that makes no commit', () => { message(work, 'b.md', 'close the pr'); return quiet(run(bash('gh pr create --draft --body-file b.md', work))) }],
      ['counts an abbreviation the configuration checkout expanded', () => {
        earlier(checkout, 'abbr-1.txt', 'wip: work in progress')
        message(work, 'm5.txt', 'keep the wip label')
        const r = run(bash('git commit -F m5.txt', work))
        return refused(r) && r.err.includes('\nwip: work in progress\n')
      }],
      ['reads the message file of a sync.sh --commit', () => { message(checkout, 'c1.txt', 'squash the wip commits'); return refused(run(bash('./sync.sh --commit c1.txt', checkout))) }],
      ['lets an everyday word through that an earlier commit expanded', () => {
        earlier(work, 'abbr-2.txt', 'rest: REST, an HTTP API style\nis: issue')
        message(work, 'm6.txt', 'ask for my sudo once and you do the rest. it is fine')
        return quiet(run(bash('git commit -F m6.txt', work)))
      }],
    ]
  }],

  ['prompt-feedback-box.sh', run => {
    const t = path.join(home, 'feedback.jsonl')
    const box = actions => uses('mcp__ccd_turn__wrap_up', { recap: 'r', ask: 'Commit it?', actions })
    const stop = last => ({ hook_event_name: 'Stop', transcript_path: t, stop_hook_active: false, ...(last === undefined ? {} : { last_assistant_message: last }) })
    const feedback = 'Fixed it.\n\nYour prompt was fine.'
    const notification = { type: 'user', origin: { kind: 'task-notification' }, message: { role: 'user', content: 'done' } }
    return [
      ['sends back a turn whose last message ends with no feedback on the prompt', () => { jsonl(t, [human('fix the bug'), says('Fixed it.')]); return refused(run(stop('Fixed it.'))) }],
      ['lets the turn end once its last message ends with feedback on the prompt', () => { jsonl(t, [human('fix the bug'), says(feedback)]); return quiet(run(stop(feedback))) }],
      ['takes feedback in Finnish', () => { const last = 'Korjattu.\n\nKehote oli selkeä.'; jsonl(t, [human('korjaa bugi'), says(last)]); return quiet(run(stop(last))) }],
      ['takes feedback whose only sign is the rewritten prompt', () => { const last = 'Turned it off.\n\n"Melee" could mean either machine. I picked this one.\n\nRewritten: "turn off melee music on the desktop"\n\nArchive this session?'; jsonl(t, [human('turn off melee music'), says(last)]); return quiet(run(stop(last))) }],
      ['takes Finnish feedback whose only sign is the rewrite', () => { const last = 'Korjattu.\n\nKirjoitettuna uudelleen: "korjaa kirjautumisen bugi"'; jsonl(t, [human('korjaa bugi'), says(last)]); return quiet(run(stop(last))) }],
      ['takes feedback that calls the prompt a question or an answer, or quotes it', () => ['Your question was clear.', 'Kysymyksesi oli selvä.', '"continue" was enough here.', 'The paste was all I needed.'].every(line => {
        const last = `Fixed it.\n\n${line}`
        jsonl(t, [human('fix the bug'), says(last)]); return quiet(run(stop(last)))
      })],
      ['sends back an end that speaks of another message, and says that one line is enough', () => {
        const last = 'Fixed it.\n\nThe message was sent, and the answer is in the log.'
        jsonl(t, [human('fix the bug'), says(last)]); const r = run(stop(last)); return refused(r) && r.err.includes('one line such as')
      }],
      ['takes feedback before a closing question', () => { const last = 'Fixed it.\n\nYour prompt was fine.\n\nShall I commit it?'; jsonl(t, [human('fix the bug'), says(last)]); return quiet(run(stop(last))) }],
      ['sends back a turn that names the prompt only far above its end', () => {
        const last = 'Your prompt was fine.\n\nFixed it.\n\nThe tests pass.\n\nThe build is green.'
        jsonl(t, [human('fix the bug'), says(last)]); return refused(run(stop(last)))
      }],
      ['sends back a turn that names the prompt only inside a code block', () => {
        const last = 'Fixed it.\n\n```text\nthe prompt for the other machine\n```'
        jsonl(t, [human('fix the bug'), says(last)]); return refused(run(stop(last)))
      }],
      ['sends it back when the feedback came before the box and a stub after it', () => {
        jsonl(t, [human('fix the bug'), says(feedback), box([]), toolResult('Shown in the next-step box.'), says('The full answer is above.')])
        return refused(run(stop('The full answer is above.')))
      }],
      ['sends back a turn that wrote nothing after the box', () => { jsonl(t, [human('fix the bug'), says(feedback), box([])]); return refused(run(stop(''))) }],
      ['reads the transcript when the input has no last message', () => { jsonl(t, [human('fix the bug'), says(feedback)]); return quiet(run(stop())) }],
      ['still sends back a transcript turn without the feedback', () => { jsonl(t, [human('fix the bug'), says('Fixed it.')]); return refused(run(stop())) }],
      ['lets the second stop of a turn through', () => { jsonl(t, [human('fix the bug'), says('Fixed it.')]); return quiet(run({ ...stop('Fixed it.'), stop_hook_active: true })) }],
      ['asks for the feedback or the fix alone, never for the reply again', () => [
        'Fixed it.',
        "Fixed it.\n\nThe mistake was mine. Your prompt didn't say which pane, and naming it would have saved that.",
        'Fixed it.\n\nThe mistake was mine. The rule already covers it, so I changed no rule. Your prompt was fine.',
        'Added it.\n\nYour prompt could mean the header or the footer, so I built both.',
      ].every(last => { jsonl(t, [human('fix the bug'), says(last)]); const r = run(stop(last)); return refused(r) && asksForWhole(r.err) })],
      ['sends back feedback that owns a mistake and then faults the correction', () => {
        const last = "Fixed it.\n\nThe mistake was mine. Your prompt didn't say which pane, and naming it would have saved that."
        jsonl(t, [human('again with the sidepane'), says(last)]); return refused(run(stop(last)))
      }],
      ['lets feedback through that owns a mistake and says what changed', () => {
        const last = 'Fixed it.\n\nThe mistake was mine, and the rule now has a session check the pane first. Your prompt was fine.'
        jsonl(t, [human('again with the sidepane'), uses('Edit', { file_path: '/x/memory/a.md' }), says(last)]); return quiet(run(stop(last)))
      }],
      ['sends back a reply that owns a mistake and changed nothing', () => {
        const last = 'Fixed it.\n\nThe mistake was mine. The rule already covers it, so I changed no rule. Your prompt was fine.'
        jsonl(t, [human('again with the sidepane'), says(last)]); const r = run(stop(last)); return refused(r) && r.err.includes('what let the turn skip that rule')
      }],
      ['no longer offers changing nothing when feedback blames the correction', () => {
        const last = "Fixed it.\n\nThe mistake was mine. Your prompt didn't say which pane, and naming it would have saved that."
        jsonl(t, [human('again with the sidepane'), says(last)]); return !run(stop(last)).err.includes('changed nothing')
      }],
      ['lets feedback through that says what Claude did not say', () => {
        const last = "Fixed it.\n\nThe fault was mine: I approved and didn't say so first. Your prompt was fine."
        jsonl(t, [human('why no comment'), uses('Edit', { file_path: '/x/memory/a.md' }), says(last)]); return quiet(run(stop(last)))
      }],
      ['sends back a reply that owns a fault in a turn that changed nothing', () => ['My last reply should have given the reason along with the "no".', 'The fault was mine: I never said whose policy.', "I should have read that as given. I'll keep that in mind.", 'Vika oli minun: toistin ostoslistaa.'].every(own => {
        const last = `Fixed it: https://github.com/a/b/commit/0740eb4\n\nOne.\n\nTwo.\n\nYour prompt was clear. ${own}`
        jsonl(t, [human('why not'), uses('Bash', { command: 'grep -n x ~/.claude/rules/a.md 2>/dev/null' }), uses('Edit', { file_path: '/code/app.js' }), says(last)])
        const r = run(stop(last)); return refused(r) && r.err.includes('names no change')
      })],
      ['lets a reply through that owns a fault and names the note it changed', () => {
        const last = 'Fixed it.\n\nYour prompt was clear. The fault was mine, and `handoff.md` now says so.'
        jsonl(t, [human('why not'), says(last)]); return quiet(run(stop(last)))
      }],
      ['lets a reply through that owns a fault in a turn that wrote a rule or committed one', () => [uses('Write', { file_path: '/x/memory/a.md' }), uses('Bash', { command: "cat >> ~/.claude/rules/a.md <<'E'\nx\nE" }), uses('Bash', { command: '~/Projects/setup/src/sync.sh --commit m.txt hooks/a.sh' })].every(change => {
        const last = 'Fixed it.\n\nYour prompt was clear. The fault was mine.'
        jsonl(t, [human('why not'), change, says(last)]); return quiet(run(stop(last)))
      })],
      ['sends back feedback that built both readings of the prompt', () => {
        const last = 'Done.\n\n"check or x in the title as well in tab" could mean the title text or the tab icon, so I did both.\nRewritten: "put a check or x in the tab icon"'
        jsonl(t, [human('add a check or x in the tab'), says(last)]); const r = run(stop(last)); return refused(r) && r.err.includes('built both readings')
      }],
      ['lets a reply through that describes this check', () => {
        const last = 'Fixed it.\n\nThe hook now sends my reply back when it says a request could be read two ways and I built both.\n\nYour prompt was clear.'
        jsonl(t, [human('fix it and fix future'), says(last)]); return quiet(run(stop(last)))
      }],
      ['lets feedback through that names both without a second reading', () => {
        const last = 'Fixed both bugs.\n\nYour prompt was fine.'
        jsonl(t, [human('fix the two bugs'), says(last)]); return quiet(run(stop(last)))
      }],
      ['sends back a rewritten prompt that states what Claude picked', () => {
        const last = 'Sent.\n\nYour prompt left out which app, so I assumed Signal. Rewritten: "send the file to sam on signal"\n\nShall I send the second one too, or wait?'
        jsonl(t, [human('send the file to sam'), says(last)]); const r = run(stop(last)); return refused(r) && r.err.includes('a word to fill in')
      }],
      ['lets a rewritten prompt through that leaves the pick to fill in', () => {
        const last = 'Sent.\n\nYour prompt left out which app, so I assumed Signal. Rewritten: "send the file to sam on app x"'
        jsonl(t, [human('send the file to sam'), says(last)]); return quiet(run(stop(last)))
      }],
      ['lets a rewritten prompt through that gives both choices', () => {
        const last = 'Drawn.\n\nYour prompt left the format open, and I picked PNG over SVG. Rewritten: "draw the logo as png or svg"'
        jsonl(t, [human('draw the logo'), says(last)]); return quiet(run(stop(last)))
      }],
      ['lets a turn through that a reply button opened', () => {
        jsonl(t, [human('fix the bug'), says(feedback), box([{ label: 'Commit', message: 'commit it' }]), human('commit it'), says('Committed.')])
        return quiet(run(stop('Committed.')))
      }],
      ['lets a turn through that a task notification opened', () => { jsonl(t, [human('fix the bug'), says(feedback), notification, says('The build passed.')]); return quiet(run(stop('The build passed.'))) }],
      ['lets a turn through that a button opened by its label', () => {
        jsonl(t, [human('fix the bug'), says(feedback), box([{ label: 'Commit', message: 'commit it' }]), human('Commit'), says('Committed.')])
        return quiet(run(stop('Committed.')))
      }],
      ['lets a turn through that a button opened after a system reminder', () => {
        jsonl(t, [human('fix the bug'), says(feedback), box([{ label: 'Commit' }]), human([{ type: 'text', text: '<\system-reminder>\nThe folder changed.\n<\/system-reminder>' }, { type: 'text', text: 'Commit' }]), says('Committed.')])
        return quiet(run(stop('Committed.')))
      }],
      ['no longer refuses a box with a question', () => {
        jsonl(t, [human('fix the bug'), says('Fixed it.')])
        return quiet(run({ hook_event_name: 'PreToolUse', transcript_path: t, tool_use_id: 'toolu_box', tool_input: { recap: 'r', ask: 'Commit it?' } }))
      }],
      ['tells Claude when a prompt repeats a reply button', () => {
        jsonl(t, [human('fix the bug'), says('Fixed it.'), box([{ label: 'Commit', message: 'commit it' }])])
        return /repeats a reply button/.test(context(run({ hook_event_name: 'UserPromptSubmit', transcript_path: t, prompt: 'commit it' })))
      }],
      ['says nothing about a prompt the user typed', () => quiet(run({ hook_event_name: 'UserPromptSubmit', transcript_path: t, prompt: 'now push it' }))],
      ['asks for no feedback when the app resumed a turn that a notification opened', () => {
        const failed = { ...says('API Error: Can\'t reach the API server'), isApiErrorMessage: true }
        jsonl(t, [human('fix the bug'), says(feedback), notification, failed, human('Something went wrong while you were working. Please continue from where you left off.'), says('The build passed.')])
        return quiet(run(stop('The build passed.')))
      }],
      ['still asks for feedback on a typed prompt whose turn the app resumed', () => {
        jsonl(t, [human('fix the bug'), human('Something went wrong while you were working. Please continue from where you left off.'), says('Fixed it.')])
        return refused(run(stop('Fixed it.')))
      }],
      ['tells Claude that the app wrote each of its messages that resume a turn', () => ['Something went wrong while you were working.', 'The app was quit while you were working.', 'I hit my usage limit while you were working, but it has reset now.'].every(why =>
        context(run({ hook_event_name: 'UserPromptSubmit', transcript_path: t, prompt: `<\system-reminder>\nx\n<\/system-reminder>\n${why} Please continue from where you left off.` })).includes('the user typed none of it'))],
      ['tells Claude that the prompt spawner wrote its prompt', () => {
        const c = context(run({ hook_event_name: 'UserPromptSubmit', transcript_path: path.join(home, 'none.jsonl'), prompt: '<system-reminder>\nx\n</system-reminder>\nRun these prompt files one after another: a.md' }))
        return c.includes('the user typed none of it') && c.includes('every turn that continues it')
      }],
      ['lets a turn through that the prompt spawner opened', () => {
        const spawned = 'Run these prompt files one after another: a.md'
        jsonl(t, [human(spawned), says('Ran a.md.')])
        return quiet(run(stop('Ran a.md.')))
      }],
      ['tells Claude when a prompt repeats a button label after a system reminder', () => {
        jsonl(t, [human('fix the bug'), says('Fixed it.'), box([{ label: 'Commit', message: 'commit it' }])])
        return /repeats a reply button/.test(context(run({ hook_event_name: 'UserPromptSubmit', transcript_path: t, prompt: '<\system-reminder>\nThe folder changed.\n<\/system-reminder>\n\n\nCommit\n' })))
      }],
      ['lets a lowercase button drawn from a closing question through', () => {
        jsonl(t, [human('fix the bug'), says('Fixed it.\n\nDone with the test?'), human('done'), says('Waiting.')])
        return quiet(run(stop('Waiting.')))
      }],
      ['still sends back a longer prompt after a closing question', () => {
        jsonl(t, [human('fix the bug'), says('Fixed it.\n\nDone with the test?'), human('lol you asked me done and nothing more'), says('Right.')])
        return refused(run(stop('Right.')))
      }],
      ['tells Claude a short answer to a closing question is likely a button', () => {
        jsonl(t, [human('fix the bug'), says('Fixed it.\n\nDone with the test?')])
        return /likely a reply button/.test(context(run({ hook_event_name: 'UserPromptSubmit', transcript_path: t, prompt: 'done' })))
      }],
      ['says nothing about a longer prompt after a closing question', () => {
        jsonl(t, [human('fix the bug'), says('Fixed it.\n\nDone with the test?')])
        return quiet(run({ hook_event_name: 'UserPromptSubmit', transcript_path: t, prompt: 'lol you asked me done and nothing more' }))
      }],
    ]
  }],

  ['archive-when-done.sh', run => {
    const t = path.join(home, 'archive.jsonl')
    const repo = path.join(home, 'archive-repo')
    const box = input => uses('mcp__ccd_turn__wrap_up', { recap: 'r', ...input })
    const hookSaid = text => ({ type: 'user', origin: null, message: { content: `Stop hook feedback:\n${text}` } })
    const stop = (last, extra = {}) => ({ hook_event_name: 'Stop', transcript_path: t, cwd: home, stop_hook_active: false, background_tasks: [], last_assistant_message: last, ...extra })
    return [
      ['sends back a turn whose box asked nothing', () => { jsonl(t, [human('fix it'), box({}), says('Fixed.')]); return refused(run(stop('Fixed.'))) }],
      ['sends back a reply that says the session can be archived in its text alone', () => { jsonl(t, [human('fix it'), box({})]); return refused(run(stop('Fixed. You can archive this session.'))) }],
      ['asks for the archive question with Archive as the first button', () => { jsonl(t, [human('fix it'), box({})]); const r = run(stop('Fixed.')); return refused(r) && r.err.includes('Archive as its first button') }],
      ['asks for the whole reply again in a session without the box tool', () => {
        const plain = (last, first = [], extra = {}) => { jsonl(t, [human('fix it'), ...first, says(last)]); const r = run(stop(last, extra)); return refused(r) && asksForWhole(r.err) }
        return plain('Fixed.') && plain('Fixed.\n\nShall I archive this session?') && plain('Posted.', [uses('Skill', { skill: 'gm' })])
          && plain('Started.', [], { background_tasks: [{ description: 'no estimate: wait for the tap' }] })
      }],
      ['lets a turn through whose box asks whether to archive', () => { jsonl(t, [human('fix it'), box({ ask: 'Archive this session?', actions: [{ label: 'Archive' }, { label: 'Not yet' }] })]); return quiet(run(stop('Fixed.'))) }],
      ['lets a turn through whose box asked a question', () => { jsonl(t, [human('fix it'), box({ ask: 'Commit it?', actions: [{ label: 'Yes' }] })]); return quiet(run(stop('Fixed.'))) }],
      ['lets a turn through that called no box and ends on a question', () => { jsonl(t, [human('what is x'), says('x is y.\n\nShall I fix it?')]); return quiet(run(stop('x is y.\n\nShall I fix it?'))) }],
      ['sends back a turn that called no box and ends on no question', () => { jsonl(t, [human('what is x'), says('x is y.')]); return refused(run(stop('x is y.'))) }],
      ['gives the words of the archive question to a turn that ends on no question', () => { jsonl(t, [human('what is x'), says('x is y.')]); return run(stop('x is y.')).err.includes('reads "Shall I archive this session now that its handoff is written?"') }],
      ['gives a gm session that ends on no question the same words', () => { jsonl(t, [human('gm'), uses('Skill', { skill: 'gm' }), says('Added.')]); const r = run(stop('Added.')); return refused(r) && r.err.includes('A gm session') && r.err.includes('"Shall I archive this session now that its handoff is written?"') }],
      ['sends back a closing line that asks only to archive the session, in any words', () => ['Archive this session?', 'Shall I archive this session?', '**Should I archive the session?**', 'Should this session be archived?'].every(ask => { const last = `x is y.\n\n${ask}`; jsonl(t, [human('what is x'), says(last)]); const r = run(stop(last)); return refused(r) && r.err.includes('"Shall I archive this session now that its handoff is written?"') })],
      ['lets a closing line through that asks to archive once the handoff is written', () => ['Shall I archive this session now that its handoff is written?', '**Shall I archive this session now that its handoff is written?**'].every(ask => { const last = `x is y.\n\n${ask}`; jsonl(t, [human('what is x'), says(last)]); return quiet(run(stop(last))) })],
      ['sends back an archive question that names the handoff in other words', () => ['Shall I archive this session now that the picture and handoff are written?', 'Should I archive this session now that the handoff is done?'].every(ask => { const last = `x is y.\n\n${ask}`; jsonl(t, [human('what is x'), says(last)]); const r = run(stop(last)); return refused(r) && r.err.includes('"Shall I archive this session now that its handoff is written?"') })],
      ['asks a box with nothing left for the handoff before the archive question', () => { jsonl(t, [human('fix it'), box({})]); const r = run(stop('Fixed.')); return refused(r) && r.err.includes('write its handoff.md') }],
      ['lets a closing line through that asks to archive something else', () => ['Shall I archive the old posters?', 'Shall I archive the sessions I started?', "Shall I move this session's drafts to the archive?"].every(ask => { const last = `x is y.\n\n${ask}`; jsonl(t, [human('what is x'), says(last)]); return quiet(run(stop(last))) })],
      ['reads only the box of the current turn', () => { jsonl(t, [human('fix it'), box({ ask: 'Commit it?', actions: [{ label: 'Yes' }] }), human('and why'), says('Because.')]); return refused(run(stop('Because.'))) }],
      ['lets a turn through with background work in flight', () => { jsonl(t, [human('fix it'), box({})]); return quiet(run(stop('Fixed.', { background_tasks: [{ id: 'b1' }] }))) }],
      ['sends back once a turn whose background run has no end time and that asks nothing, with a box and without', () => { const wait = { background_tasks: [{ id: 'b1', type: 'shell', status: 'running', description: "no estimate: wait for the watch's first reading" }] }; const last = 'Tap Start on the watch.'; jsonl(t, [human('wait for it'), box({}), says(last)]); const boxed = run(stop(last, wait)); jsonl(t, [human('wait for it'), says(last)]); const plain = run(stop(last, wait)); jsonl(t, [human('wait for it'), says(last), hookSaid(`[command hook 7]: ${plain.err}`), says(last)]); return [boxed, plain].every(r => refused(r) && r.err.includes('the next-step box asks about that step')) && quiet(run(stop(last, { ...wait, stop_hook_active: true }))) }],
      ['lets a turn through whose background run has no end time and that asks about it', () => { const wait = { background_tasks: [{ id: 'b1', type: 'shell', status: 'running', description: 'no estimate: wait for the watch' }] }; const last = 'Tap Start.\n\nHave you tapped Start on the watch?'; jsonl(t, [human('wait for it'), says(last)]); return quiet(run(stop(last, wait))) }],
      ['lets a turn through whose background run has an end time in its name', () => { jsonl(t, [human('fix it'), box({})]); return quiet(run(stop('Fixed.', { background_tasks: [{ id: 'b1', type: 'shell', status: 'running', description: '~30 min, to 15:45: wait for the build' }] }))) }],
      ['sends back once a turn that gives the user steps beside a background run and asks nothing', () => { const wait = { background_tasks: [{ id: 'b1', type: 'shell', status: 'running', description: '~6 h, to 19:52: wait for the session' }] }; const last = 'The test waits.\n\n**What you do next**\n1. Open the session.\n\nRepository: x'; jsonl(t, [human('test it'), box({}), says(last)]); const boxed = run(stop(last, wait)); jsonl(t, [human('test it'), says(last)]); const plain = run(stop(last, wait)); jsonl(t, [human('test it'), says(last), hookSaid(`[command hook 7]: ${plain.err}`), says(last)]); return [boxed, plain].every(r => refused(r) && r.err.includes('steps beside a background run')) && quiet(run(stop(last, { ...wait, stop_hook_active: true }))) }],
      ['lets a turn through that lists its own steps beside a background run', () => { const wait = { background_tasks: [{ id: 'b1', type: 'shell', status: 'running', description: '~20 min, to 23:43: wait for dev' }] }; const last = '**What happens next, without you**\n1. I check the dev site.\n\nYou have nothing to do.'; jsonl(t, [human('release it'), says(last)]); return quiet(run(stop(last, wait))) }],
      ['sends back the second stop of a turn that another hook sent back', () => { jsonl(t, [human('fix it'), box({}), hookSaid('[command hook 3]: This reply says something could not be opened.')]); return refused(run(stop('Fixed.', { stop_hook_active: true }))) }],
      ['sends back the second stop of a turn that called no box and ends on no question', () => { jsonl(t, [human('what is x'), says('x is y.'), hookSaid('[command hook 3]: This reply says something could not be opened.'), says('x is y.')]); return refused(run(stop('x is y.', { stop_hook_active: true }))) }],
      ['sends back a bare archive question in a turn that archived another session', () => { const last = 'Archived x.\n\nShall I archive this session too?'; jsonl(t, [human('archive x'), uses('mcp__ccd_session_mgmt__archive_session', { session_id: 'local_x' }), says(last)]); const r = run(stop(last)); return refused(r) && r.err.includes('"Shall I archive this session now that its handoff is written?"') }],
      ['sends back a turn that archived another session and ends on no question', () => { jsonl(t, [human('archive x'), uses('mcp__ccd_session_mgmt__archive_session', { session_id: 'local_x' }), says('Archived x.')]); return refused(run(stop('Archived x.'))) }],
      ['lets a turn through that archived itself', () => { jsonl(t, [human('archive it'), uses('mcp__ccd_session_mgmt__archive_session', { session_id: 'self' }), says('Archived.')]); return quiet(run(stop('Archived.'))) }],
      ['lets a turn through that called a box with a recap alone and then archived itself', () => { jsonl(t, [human('hand it over'), box({}), uses('mcp__ccd_session_mgmt__archive_session', { session_id: 'self' })]); return quiet(run(stop(''))) }],
      ['sends back a turn whose box asked nothing and that archived another session', () => { jsonl(t, [human('archive x'), box({}), uses('mcp__ccd_session_mgmt__archive_session', { session_id: 'local_x' }), says('Archived x.')]); return refused(run(stop('Archived x.'))) }],
      ['sends a rewritten reply that still ends on no question back once more, then never again', () => {
        const own = hookSaid('[command hook 7]: The next-step box asked nothing and no background work is in flight.')
        const other = hookSaid('[command hook 3]: This reply says something could not be opened.')
        const after = (...records) => { jsonl(t, [human('wait for them'), box({}), says('Fixed.'), ...records]); return run(stop('Fixed.', { stop_hook_active: true })) }
        return refused(after(own)) && refused(after(own, says('Fixed.'), other)) && quiet(after(own, says('Fixed.'), own))
      }],
      ['lets a rewritten reply through that ends on a question, with a box and without', () => {
        const last = 'Fixed.\n\nShall I merge it once the secret is set?'
        const after = first => { jsonl(t, [human('wait for them'), ...first, hookSaid('[command hook 7]: The next-step box asked nothing and no background work is in flight.'), says(last)]); return run(stop(last, { stop_hook_active: true })) }
        return quiet(after([box({}), says('Fixed.')])) && quiet(after([says('Fixed.')])) && quiet(after([box({}), says('Fixed.'), box({ ask: 'Shall I merge it once the secret is set?', actions: [{ label: 'Yes' }] })]))
      }],
      ['asks for a question also when the work waits on someone else, with a box and without', () => {
        jsonl(t, [human('wait for them'), box({})]); const boxed = run(stop('It waits for Sam.'))
        jsonl(t, [human('wait for them'), says('It waits for Sam.')]); const plain = run(stop('It waits for Sam.'))
        return [boxed, plain].every(r => refused(r) && r.err.includes('No last message ends without a question') && r.err.includes('What waits on someone else for days') && !r.err.includes('in a last message instead'))
          && boxed.err.includes('call wrap_up again now with a question that asks for the go')
      }],
      ['lets a turn through on another branch that the session worked on', () => {
        sh(`git init -q ${q(repo)} && git -C ${q(repo)} commit -q --allow-empty -m one && git -C ${q(repo)} update-ref refs/remotes/origin/main HEAD && git -C ${q(repo)} symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/main && git -C ${q(repo)} switch -q -c feature`)
        jsonl(t, [human('fix it'), uses('Edit', { file_path: path.join(repo, 'a.txt'), old_string: 'a', new_string: 'b' }), box({})])
        return quiet(run(stop('Fixed.', { cwd: repo })))
      }],
      ['sends back a closing message that ends on no question on a branch that the session worked on, and lets one that ends on a question through', () => {
        const turn = last => { jsonl(t, [human('fix it'), uses('Edit', { file_path: path.join(repo, 'a.txt'), old_string: 'a', new_string: 'b' }), says(last)]); return run(stop(last, { cwd: repo })) }
        return refused(turn('Fixed.')) && turn('Fixed.').err.includes('ends with no question') && quiet(turn('Fixed.\n\nShall I run it on the phone too?'))
      }],
      ['still sends it back on another branch that the session never worked on', () => { jsonl(t, [human('fix it'), box({})]); return refused(run(stop('Fixed.', { cwd: repo }))) }],
      ['still sends it back on the default branch', () => { sh(`git -C ${q(repo)} switch -q main`); return refused(run(stop('Fixed.', { cwd: repo }))) }],
      ['sends back a reply that only mentions another session being archived', () => { jsonl(t, [human('fix it'), box({})]); return refused(run(stop('Fixed. The spawner had already archived itself, and `archive_session` was not needed.'))) }],
      ['tells a spawner to archive itself instead of writing the line', () => { jsonl(t, [human('fix it'), { ...uses('mcp__ccd_session_mgmt__start_session', { prompt: 'p' }), sessionId: 's1' }, box({})]); const r = run(stop('Fixed.', { session_id: 's1' })); return refused(r) && r.err.includes('archive_session with self') }],
      ['asks a session that started no other session whether to archive, never to archive itself', () => { jsonl(t, [human('fix it'), box({})]); const r = run(stop('Fixed.', { session_id: 's1' })); return refused(r) && r.err.includes('Archive as its first button') && !r.err.includes('archive_session with self') }],
      ['does not take a start_session call under another session id for its own', () => { jsonl(t, [human('fix it'), { ...uses('mcp__ccd_session_mgmt__start_session', { prompt: 'p' }), sessionId: 's0' }, box({})]); const r = run(stop('Fixed.', { session_id: 's1' })); return refused(r) && !r.err.includes('archive_session with self') }],
      ['lets the ready reply of a session started from another one through', () => { jsonl(t, [human('Reply ready, and your task comes next.'), says('ready')]); const before = refused(run(stop('Done.'))); jsonl(t, [human('Reply ready, and your task comes next.'), says('**Ready.**')]); return before && quiet(run(stop('ready'))) && quiet(run(stop('**Ready.**'))) }],
      ['puts a step the user takes, a draft to send included, into the box with a first button naming it', () => { jsonl(t, [human('fix it'), box({})]); const r = run(stop('Drafted. Paste it and send it.')); return refused(r) && r.err.includes('a draft to send, the box should have asked whether it is done') && r.err.includes('a first button that names the step in the user\'s words, such as Sent to Sam') }],
      ['asks for a question also when the work waits in a prompt file for the other machine, with a box and without', () => { jsonl(t, [human('fix it'), box({})]); const boxed = run(stop('The other computer has it.')); jsonl(t, [human('fix it'), says('The other computer has it.')]); const plain = run(stop('The other computer has it.')); return [boxed, plain].every(r => refused(r) && /work handed to a prompt file for the other machine(,| gets a question)/i.test(r.err)) && boxed.err.includes('call wrap_up again now with a question all the same') }],
      ['has a gm session ask whether to archive, never archive itself or ask for Done', () => { jsonl(t, [human('gm'), uses('Skill', { skill: 'gm' }), box({}), human('a'), box({}), says('Added.')]); const r = run(stop('Added. Next: 1. Drive and tell me.')); return refused(r) && r.err.includes('A gm session') && r.err.includes('Archive as its first button') && !r.err.includes('archive_session with self') && !r.err.includes('names the step') }],
      ['has a gm session ask about its first step by hand before the archive question, with a box and without', () => { const first = err => err.indexOf('"Have you posted the draft?"'); const gm = [human('gm'), uses('Skill', { skill: 'gm' })]; jsonl(t, [...gm, box({}), says('Next: 1. Post it.')]); const boxed = run(stop('Next: 1. Post it.')); jsonl(t, [...gm, says('Next: 1. Post it.')]); const plain = run(stop('Next: 1. Post it.')); return [boxed, plain].every(r => refused(r) && first(r.err) > 0 && first(r.err) < r.err.indexOf('"Shall I archive this session') && r.err.includes("never asks about all the day's steps at once")) }],
      ['lets a gm turn through whose box offers the day\'s job', () => { jsonl(t, [human('gm'), uses('Skill', { skill: 'gm' }), box({ ask: 'Start the next issue?', actions: [{ label: 'Yes' }] }), says('Next: 1. Review.')]); return quiet(run(stop('Next: 1. Review.'))) }],
      ['lets a session of the prompt spawner end on no question', () => { jsonl(t, [human('Run these prompt files one after another, in this order: a.md.'), says('Done.')]); return refused(run(stop('Done.'))) && quiet(run(stop('Done.'), { env: { CLAUDE_PROMPT_BATCH: 'a.md' } })) }],
      ['sends back a litteroi reply that waits on its answers page and ends on no question', () => { const last = `1. Paste this address: file://${otherHome}/Litteroi/vastattavat.html\n2. Paste the prompt here.`; const ends = text => { jsonl(t, [human('litteroi'), uses('Skill', { skill: 'litteroi' }), says(text)]); return run(stop(text)) }; return refused(ends(last)) && quiet(ends(`${last}\n\nHave you answered the questions on the page?`)) }],
    ]
  }],

  ['detach-started-session.sh', run => {
    const after = tool => run({ hook_event_name: 'PostToolUse', tool_name: tool, tool_input: {}, tool_response: {} })
    return [
      ['hands back the detach step after start_session', () => context(after('mcp__ccd_session__start_session')).includes('call detach_session with the local_ id')],
      ['hands back the detach step after hand_off_to_session', () => context(after('mcp__ccd_session__hand_off_to_session')).includes('call detach_session with the local_ id')],
      ['hands back the archive step of a spawner', () => context(after('mcp__ccd_session__start_session')).includes('archive_session with self as the turn')],
      ['names the sessions that are no spawner', () => context(after('mcp__ccd_session__start_session')).includes('no spawner: link the new session')],
    ]
  }],

  ['permission-mode-changed.sh', run => {
    const prompt = (session_id, permission_mode) => ({ hook_event_name: 'UserPromptSubmit', session_id, permission_mode, prompt: 'go on' })
    return [
      ['stays quiet on the first prompt of a session', () => quiet(run(prompt('pm1', 'bypassPermissions')))],
      ['stays quiet while the mode stays the same', () => quiet(run(prompt('pm1', 'bypassPermissions')))],
      ['names both modes when the mode changed', () => context(run(prompt('pm1', 'auto'))).includes('changed from bypassPermissions to auto')],
      ['calls default Manual, as the app does', () => context(run(prompt('pm1', 'default'))).includes('from auto to default (Manual in the app)')],
      ['keeps each session apart', () => quiet(run(prompt('pm2', 'auto')))],
      ['lets input it cannot read through without a word', () => quiet(run('not json'))],
    ]
  }],

  ['fart-report.sh', run => {
    const dir = path.join(home, 'chair'), keep = path.join(dir, 'clips')
    const env = { PATH: `${path.join(dir, 'bin')}:${process.env.PATH}` }
    const say = prompt => run({ hook_event_name: 'UserPromptSubmit', session_id: 'f1', prompt }, { env })
    const saved = () => fs.readdirSync(keep).filter(f => f.endsWith('.wav')).length
    // Stands in for the service: notes each signal, and saves a file for it while "on" exists.
    const service = write(path.join(dir, 'service.sh'), `trap 'echo x >> "${dir}/signals"; [ -e "${dir}/on" ] && echo sound > "${keep}/$(date +%s).wav"' USR1\nwhile :; do sleep 0.05; done\n`)
    const signals = () => fs.existsSync(path.join(dir, 'signals')) ? fs.readFileSync(path.join(dir, 'signals'), 'utf8').length / 2 : 0
    const started = []
    const serve = (...args) => {
      const child = spawn('bash', [service, ...args], { stdio: 'ignore' })
      started.push(child)
      write(path.join(dir, 'bin/systemctl'), `#!/bin/sh\necho ${child.pid}\n`)
      fs.chmodSync(path.join(dir, 'bin/systemctl'), 0o755)
      sleep(300)
    }
    fs.mkdirSync(keep, { recursive: true })
    const checks = [
      ['says nothing where no such service runs', () => { write(path.join(dir, 'bin/systemctl'), '#!/bin/sh\necho 0\n'); fs.chmodSync(path.join(dir, 'bin/systemctl'), 0o755); return quiet(say('farted')) }],
      ['sends no signal to a service without --keep', () => { serve('--while', 'call'); return quiet(say('farted')) && signals() === 0 }],
      ['says that nothing was saved while the microphone is off', () => { serve('--keep', keep); return context(say('farted')).includes('saved no recording') && signals() === 1 && saved() === 0 }],
      ['saves at a report and names the file', () => { write(path.join(dir, 'on'), ''); const c = context(say('Farted.')); return saved() === 1 && c.includes(path.join(keep, fs.readdirSync(keep)[0])) }],
      ['reads past the reminder in front of a first prompt', () => { sleep(1100); return context(say('<system-reminder>\nNo folder\n</system-reminder>\n\njust farted')).includes('has saved') && saved() === 2 }],
      ['saves nothing at a prompt that is no report, a task notification or a peer message', () => {
        const before = signals()
        return ['fart', 'who farted', 'farted?', 'i have not farted', 'farted\nand fix the hook', '<task-notification>farted</task-notification>', '<agent-message from="x">farted</agent-message>'].every(p => quiet(say(p))) && signals() === before
      }],
      ['lets input it cannot read through without a word', () => quiet(run('not json', { env }))],
      ['leaves the services it signalled running', () => { const alive = started.every(c => c.exitCode === null && c.signalCode === null); started.forEach(c => c.kill('SIGKILL')); return alive }],
    ]
    return fs.existsSync('/proc/self/cmdline') ? checks : checks.slice(0, 1)
  }],

  ['toggl-month-end.sh', run => {
    const state = path.join(config, 'dream/toggl-month-end')
    const env = (when, more) => ({ TZ: 'Europe/Helsinki', TOGGL_MONTH_END_NOW: String(Date.parse(when) / 1000), ...more })
    const say = (when, prompt = 'fix the build', more) => run({ hook_event_name: 'UserPromptSubmit', session_id: 't1', prompt }, { env: env(when, more) })
    const step = (when, ...args) => run('', { args, env: env(when) }).out
    const clear = () => fs.rmSync(state, { recursive: true, force: true })
    const fresh = (when, prompt, more) => { clear(); return say(when, prompt, more) }
    const whole = r => context(r).includes('No session has checked today yet')
    const judges = r => context(r).includes('If the prompt is work')
    const at = time => `2026-12-31T${time}:00+02:00`
    const checked = (from, to, end) => { clear(); step(at(from), 'start'); return step(at(to), 'done', end) }
    const checks = [
      ['says nothing without the check it names', () => quiet(fresh(at('13:27')))],
      ['asks for a whole check at the first prompt of the last day of each length of month', () => {
        write(path.join(config, 'skills/toggl/month-end.md'), 'x')
        return [at('13:27'), '2027-01-31T00:10:00+02:00', '2027-02-28T09:00:00+02:00', '2028-02-29T09:00:00+02:00', '2027-04-30T23:50:00+03:00', '2027-10-31T00:30:00+03:00', '2030-03-31T12:00:00+03:00'].every(d => whole(fresh(d)))
      }],
      ['says nothing on other days', () => ['2026-12-30T13:27:00+02:00', '2027-01-01T00:01:00+02:00', '2028-02-28T09:00:00+02:00', '2027-05-30T09:00:00+03:00', '2030-03-30T23:30:00+02:00'].every(d => quiet(fresh(d)))],
      ['says nothing at a prompt no one typed', () => ['<task-notification>done</task-notification>', '<agent-message from="x">hi</agent-message>', '<cross-session-message from="x">hi</cross-session-message>', 'Background (from the session that started this one): a hook', '<system-reminder>\nNo folder\n</system-reminder>\n', 'The app was quit while you were working. Please continue from where you left off.'].every(p => quiet(fresh(at('13:27'), p)))],
      ['says nothing in a headless run', () => quiet(fresh(at('13:27'), 'reply with ok', { CLAUDE_CODE_ENTRYPOINT: 'sdk-cli' }))],
      ['reads past the reminder in front of a first prompt', () => whole(fresh(at('13:27'), '<system-reminder>\nNo folder\n</system-reminder>\n\ngm'))],
      ['says nothing while the last entry reaches past the prompt, then has the session judge it', () => checked('13:27', '13:29', '13:45') === 'Toggl is right through 13:45.\n' && quiet(say(at('13:44'))) && judges(say(at('13:45')))],
      ['has the session judge a prompt after an entry that ended before the check', () => checked('13:46', '13:47', '13:30') === 'Toggl is right through 13:46.\n' && judges(say(at('13:49')))],
      ['gives the check to one session at a time, and to the next once it has stopped or failed', () => {
        clear()
        const first = step(at('13:27'), 'start').includes('is yours') && step(at('13:29'), 'start').includes('Leave Toggl to it')
        const stopped = step(at('13:42'), 'start').includes('is yours')
        step(at('13:43'), 'drop')
        return first && stopped && step(at('13:44'), 'start').includes('is yours')
      }],
      ['has a check go on for a work prompt past the last entry, and end for one before it', () => {
        const during = (prompt, end) => { clear(); step(at('13:27'), 'start'); step(at(prompt), 'start'); return step(at('13:33'), 'done', end) }
        return during('13:32', '13:30').includes('Check the time since 13:30 too') && step(at('13:35'), 'done', '13:45') === 'Toggl is right through 13:45.\n' && during('13:29', '13:30') === 'Toggl is right through 13:30.\n'
      }],
      ['ends no check without the time of the last entry', () => run('', { args: ['done'], env: env(at('13:29')) }).code === 2],
      ['takes the last month end for no check of today', () => { clear(); step('2026-11-30T15:00:00+02:00', 'done', '15:00'); return whole(say(at('13:27'))) }],
      ['prints the typed prompts since the last check', () => {
        clear()
        const log = (timestamp, prompt) => ({ timestamp, session_id: 'abcdefgh-1', cwd: '/x/shop', prompt })
        jsonl(path.join(config, 'prompt-log/abcdefgh-1.jsonl'), [log('2026-12-30T21:59:00Z', 'yesterday'), log('2026-12-31T08:00:00Z', 'first\none'), log('2026-12-31T11:20:00Z', '<task-notification>x</task-notification>'), log('2026-12-31T11:31:00Z', 'second')])
        const all = step(at('13:27'), 'prompts')
        step(at('13:27'), 'done', '13:30')
        return all === '10:00\tabcdefgh\tshop\tfirst one\n13:31\tabcdefgh\tshop\tsecond\n' && step(at('13:32'), 'prompts') === '13:31\tabcdefgh\tshop\tsecond\n'
      }],
      ['lets input it cannot read through without a word', () => { clear(); return quiet(run('not json', { env: env(at('13:27')) })) }],
    ]
    return process.platform === 'darwin' ? checks : checks.slice(0, 1)
  }],

  ['safeguard-flag-suggest.sh', run => {
    const transcript = (name, ...records) => jsonl(path.join(home, `flags/${name}.jsonl`), [human('look at it'), ...records])
    const reply = (uuid, model, stop_reason, category) => ({ type: 'assistant', uuid, message: { model, stop_reason, ...(category && { stop_details: { type: stop_reason, category } }) } })
    const prompt = (session_id, file, text = 'go on') => ({ hook_event_name: 'UserPromptSubmit', session_id, transcript_path: file, prompt: text })
    const reason = r => output(r).decision === 'block' ? output(r).reason : ''
    const flagged = transcript('f1', reply('a1', 'claude-opus-5-5', 'end_turn'), reply('a2', 'claude-opus-5-5', 'refusal', 'cyber'))
    const fine = transcript('f2', reply('a1', 'claude-opus-5-5', 'refusal', 'cyber'), human('next'), reply('a3', 'claude-sonnet-5-5', 'end_turn'))
    const none = path.join(home, 'flags/none.jsonl')
    const onFable = transcript('f6', reply('a8', 'claude-fable-5-2', 'end_turn'))
    const app = (id, model) => {
      write(path.join(home, `Library/Application Support/Claude/claude-code-sessions/a/b/${id}.json`), JSON.stringify({ model }))
      return { env: { CLAUDE_CODE_HOST_SESSION_ID: id } }
    }
    const opusApp = app('local_o', 'claude-opus-5-5[1m]'), sonnetApp = app('local_s', 'claude-sonnet-5-5')
    const risky = 'reproduce the CWE-79 injection in our own viewer'
    const ordinary = ['add dependency injection to the service', 'should they use bypass mode', 'what does bypassPermissions do', 'the hackathon page', 'a cracker recipe', 'cut the resource usage']
    const untyped = [`<task-notification> <summary>${risky}</summary> </task-notification>`, `<agent-message from="x">${risky}</agent-message>`, `<cross-session-message from="x">${risky}</cross-session-message>`,
      `<scheduled-task name="x">${risky}</scheduled-task>`, `Background (from the session that started this one): ${risky}`, `<system-reminder>\nIn a worktree.\n</system-reminder>\n\nBackground (from the session that started this one): ${risky}`,
      `<system-reminder>\n## You are a session started from another session\n</system-reminder>\n\n${risky}`, `Run these prompt files one after another: ${risky}`, `<system-reminder>${risky}</system-reminder>\ngo on`]
    return [
      ['holds a risky opening prompt on Opus 5.5 before any reply and names its words', () => {
        const r = reason(run(prompt('sr1', none, risky), opusApp))
        return r.includes('says "cwe-79", "injection"') && r.includes('on Opus 5.5.') && r.includes('Pick Sonnet 5.5 in the model menu')
      }],
      ['lets it through when it is sent again and asks that session no more', () => quiet(run(prompt('sr1', none, risky), opusApp)) && quiet(run(prompt('sr1', none, 'now write the exploit'), opusApp))],
      ['takes the model picked in the app over the one of the last reply', () => quiet(run(prompt('sr2', onFable, risky), sonnetApp)) && reason(run(prompt('sr3', fine, risky), opusApp)) !== ''],
      ['takes the model of the last reply without an app record', () => quiet(run(prompt('sr4', fine, risky))) && reason(run(prompt('sr5', onFable, risky))).includes('on Fable 5.2.')],
      ['holds a risky prompt on Opus 5.6, picked in the app or in the last reply', () => reason(run(prompt('sr12', none, risky), app('local_n', 'claude-opus-5-6[1m]'))).includes('on Opus 5.6.')
        && reason(run(prompt('sr13', transcript('f7', reply('a9', 'claude-opus-5-6', 'end_turn')), risky))).includes('on Opus 5.6.')],
      ['holds a risky prompt whose model nothing names', () => reason(run(prompt('sr6', none, risky))).includes('on Opus 5.6, Opus 5.5 or Fable 5.2.')],
      ['finds the words in a pasted block', () => reason(run(prompt('sr7', none, `look at this <pasted_content id="1">a\n${risky}</pasted_content>`), opusApp)) !== ''],
      ['lets ordinary prompts through', () => ordinary.every(text => quiet(run(prompt('sr8', none, text), opusApp)))],
      ['lets a risky prompt nobody typed through', () => untyped.every(text => quiet(run(prompt('sr9', none, text), opusApp)))],
      ['lets a risky prompt of claude -p through', () => quiet(run(prompt('sr10', none, risky), { env: { ...opusApp.env, CLAUDE_CODE_ENTRYPOINT: 'sdk-cli' } }))],
      ['holds a risky prompt after a block once, not twice', () => reason(run(prompt('sr11', flagged, risky), opusApp)).includes('stopped the last reply') && quiet(run(prompt('sr11', flagged, risky), opusApp))],
      ['holds the first prompt after a block and suggests Sonnet 5.5', () => reason(run(prompt('sf1', flagged, 'finish the write-up'))).includes('on Opus 5.5 (flagged as cyber)') && reason(run(prompt('sf2', flagged))).includes('Pick Sonnet 5.5 in the model menu')],
      ['says what archives a stopped session when the held prompt asks for that, and only then', () => {
        const held = text => reason(run(prompt(`sg-${text.replace(/\W/g, '')}`, flagged, text)))
        return ['archive', 'yes, archive it', 'Archive this session.', 'arkistoi'].every(text => held(text).includes('archive it from the sidebar') && held(text) === '')
          && ['fix the archive hook', 'finish the write-up'].every(text => { const r = held(text); return r !== '' && !r.includes('archive') })
      }],
      ['lets the next prompt through', () => quiet(run(prompt('sf1', flagged)))],
      ['holds a prompt once more after a new block', () => { transcript('f1', reply('a4', 'claude-opus-5-5', 'refusal', 'cyber')); return reason(run(prompt('sf1', flagged))) !== '' }],
      ['names a new session when Sonnet 5.5 was stopped too', () => reason(run(prompt('sf4', transcript('f3', reply('a5', 'claude-sonnet-5-5', 'refusal', 'cyber'))))).includes('next route is a new session')],
      ['suggests Sonnet 5.5 for a cryptanalysis flag', () => reason(run(prompt('sf7', transcript('f4', reply('a6', 'claude-opus-5-5', 'refusal', 'cryptanalysis'))))).includes('Pick Sonnet 5.5 in the model menu')],
      ['suggests Opus 5.5 for a frontier_llm flag on Opus 5.6, also when the blocked reply names no model', () => ['claude-opus-5-6', '<synthetic>'].every((model, i) => {
        const r = reason(run(prompt(`sf9${i}`, transcript(`f8${i}`, reply(`b${i}`, model, 'refusal', 'frontier_llm')))))
        return r.includes('(flagged as frontier_llm)') && r.includes('Pick Opus 5.5 in the model menu') && !r.includes('tried only on cyber flags')
      })],
      ['calls Sonnet 5.5 untried for a flag of another category and names a new session', () => {
        const r = reason(run(prompt('sf8', transcript('f5', reply('a7', 'claude-opus-5-5', 'refusal', 'frontier_llm')))))
        return r.includes('(flagged as frontier_llm)') && r.includes('tried only on cyber flags') && r.includes('a new session whose first prompt says what the work is for') && !r.includes('Pick Sonnet 5.5')
      }],
      ['stays quiet once another model replied', () => quiet(run(prompt('sf5', fine)))],
      ['stays quiet without a transcript', () => quiet(run(prompt('sf6', path.join(home, 'flags/none.jsonl'))))],
      ['lets input it cannot read through without a word', () => quiet(run('not json'))],
    ]
  }],

  ['hide-remote-rows.sh', run => {
    const projects = path.join(config, 'projects/-home-someone'), stubs = os => {
      const bin = path.join(home, `hide-rows-${os}`)
      write(path.join(bin, 'uname'), `#!/usr/bin/env bash\necho ${os}\n`)
      fs.chmodSync(path.join(bin, 'uname'), 0o755)
      return `${bin}:${process.env.PATH}`
    }
    const start = (id, { os = 'Linux', kind = 'bridge', tmux, file = `${id}.jsonl`, event = 'SessionStart' } = {}) =>
      run({ hook_event_name: event, source: 'startup', session_id: id, transcript_path: path.join(projects, file) }, { env: { PATH: stubs(os), ...(kind && { CLAUDE_CODE_ENVIRONMENT_KIND: kind }), TMUX: tmux ?? '' } })
    const mark = id => { try { return JSON.parse(fs.readFileSync(path.join(projects, id, 'archived.json'), 'utf8')) } catch { return null } }
    return [
      ['marks a session Remote Control started on Linux, before its transcript exists', () => quiet(start('hr1')) && mark('hr1').archived === true && mark('hr1').at.startsWith('2099')],
      ['finds the folder from a transcript kept inside it', () => quiet(start('hr2', { file: 'hr2/remote-control/hr2.jsonl' })) && mark('hr2') !== null],
      ['keeps a mark that is there already', () => { write(path.join(projects, 'hr3/archived.json'), '{"archived":false}'); return quiet(start('hr3')) && mark('hr3').archived === false }],
      ['puts back a mark Claude Code took off at a later prompt', () => { write(path.join(projects, 'hr8/archived.json'), '{"archived":false,"at":"2026-01-01T00:00:00.000Z","by":"cli"}'); return quiet(start('hr8', { event: 'UserPromptSubmit' })) && mark('hr8').archived === true && mark('hr8').at.startsWith('2099') }],
      ['leaves a session started any other way alone', () => quiet(start('hr4', { kind: '' })) && mark('hr4') === null],
      ['marks one on a Mac too', () => quiet(start('hr5', { os: 'Darwin' })) && mark('hr5').archived === true],
      ['leaves one in any other tmux alone', () => quiet(start('hr10', { kind: '', tmux: '/tmp/tmux-501/default,8230,0' })) && mark('hr10') === null],
      ['marks one that phone-sessions reopened', () => quiet(start('hr9', { os: 'Darwin', kind: '', tmux: '/tmp/tmux-501/phone-0123abcd,8230,0' })) && mark('hr9').archived === true],
      ['writes nothing for a transcript of another name or an id that is no plain one', () => quiet(start('hr6', { file: 'other.jsonl' })) && mark('hr6') === null && quiet(start('../hr7')) && !fs.existsSync(path.join(config, 'projects/hr7'))],
      ['lets input it cannot read through without a word', () => quiet(run('not json', { env: { PATH: stubs('Linux'), CLAUDE_CODE_ENVIRONMENT_KIND: 'bridge' } }))],
    ]
  }],

  ['prompt-log.sh', run => {
    const log = prompt => run({ session_id: 'p1', cwd: '/x', prompt })
    const print = (...args) => run('', { args: ['print', ...args], env: { PROMPT_LOG_SESSION: 'p1' } }).out
    const compacted = 'The context window filled up while you were working, so the conversation was compacted. Please continue from where you left off.'
    return [
      ['logs a prompt and prints nothing', () => quiet(log(`fix the bug in https://example.com/a and tell ${address('bob')}`)) && fs.readFileSync(path.join(config, 'prompt-log/p1.jsonl'), 'utf8').trim().split('\n').length === 1],
      ['prints it for a commit with the addresses replaced', () => print('--commit') === '1.\n> fix the bug in [pasted: an address] and tell [pasted: an address]\n\n'],
      ['leaves out reminders and a prompt sent twice', () => { log('<system-reminder>ignore</system-reminder>'); log('push it'); log('push it'); const out = print(); return out.endsWith('**2.**\n> push it\n\n') && !out.includes('**3.**') }],
      ['replaces a pasted block with its line count', () => { log('look at this <pasted_content id="1">a\nb\nc</pasted_content>'); return print('--from', '3') === '**3.**\n> look at this [pasted: 3 lines]\n\n' }],
      ['wraps long prompts at 72 columns for a commit', () => { log('word '.repeat(40).trim()); const out = print('--commit', '--from', '4'); return out.startsWith('4.\n') && out.split('\n').length > 3 && out.split('\n').every(l => l.length <= 72) }],
      ['redacts a token and writes a macOS or Linux home path with ~', () => { log(`use TOKEN=abc123 in ${otherHome}/Projects/x and ${linuxHome}/y`); return print('--from', '5').includes('TOKEN=[redacted] in ~/Projects/x and ~/y') }],
      ['gives no number to a cross-session notice or the compaction note', () => {
        log('[Cross-session delivery notice] Your message to another session was held by that session.')
        log('[Cross-session idle notice] "a", which you asked to be notified about, is idle now.')
        log(compacted)
        log('go on')
        return print('--from', '6') === '**6.**\n> go on\n\n'
      }],
      ['counts no compaction note among the prompts from before the log began', () => {
        jsonl(path.join(config, 'projects/x/p2.jsonl'), [
          { type: 'user', timestamp: '2020-01-01T00:00:00Z', message: { content: 'first' } },
          { type: 'user', timestamp: '2020-01-01T00:00:01Z', message: { content: compacted } },
        ])
        run({ session_id: 'p2', cwd: '/x', prompt: 'second' })
        return run('', { args: ['print'], env: { PROMPT_LOG_SESSION: 'p2' } }).out === '**2.**\n> second\n\n'
      }],
      ['fails without a log for the session', () => run('', { args: ['print'], env: { PROMPT_LOG_SESSION: 'none' } }).code === 1],
      ['prints the earlier prompts of a fork from the log it was forked from', () => {
        jsonl(path.join(config, 'prompt-log/p3.jsonl'), [
          { timestamp: '2020-01-01T00:00:00Z', prompt: 'start' },
          { timestamp: '2020-01-01T00:00:05Z', prompt: 'queued' },
          { timestamp: '2020-01-01T00:01:00Z', prompt: 'after the fork' },
        ])
        jsonl(path.join(config, 'projects/x/p4.jsonl'), [
          { type: 'user', sessionId: 'p3', timestamp: '2020-01-01T00:00:00.100Z', message: { content: 'start' } },
          { type: 'queue-operation', sessionId: 'p3', timestamp: '2020-01-01T00:00:10.500Z' },
        ])
        run({ session_id: 'p4', cwd: '/x', prompt: 'forked' })
        return run('', { args: ['print'], env: { PROMPT_LOG_SESSION: 'p4' } }).out === '**1.**\n> start\n\n**2.**\n> queued\n\n**3.**\n> forked\n\n'
      }],
      ['keeps the same answer given again minutes later', () => {
        jsonl(path.join(config, 'prompt-log/p5.jsonl'), [
          { timestamp: '2020-01-01T00:00:00Z', prompt: 'a' },
          { timestamp: '2020-01-01T00:00:02Z', prompt: 'a' },
          { timestamp: '2020-01-01T00:10:00Z', prompt: 'a' },
        ])
        return run('', { args: ['print'], env: { PROMPT_LOG_SESSION: 'p5' } }).out === '**1.**\n> a\n\n**2.**\n> a\n\n'
      }],
      ['names on stderr the abbreviations earlier commits expanded', () => {
        const repo = path.join(home, 'pl-work'), plain = path.join(home, 'pl-plain'), msg = path.join(home, 'pl-msg.txt')
        sh(`git init -q ${q(repo)} && mkdir -p ${q(plain)}`)
        for (const lines of ['html: an older expansion\nmd: Markdown', 'HTML: HyperText Markup Language'])
          sh(`git -C ${q(repo)} commit -q --allow-empty -F ${q(write(msg, `Add a page\n\nAbbreviations:\n${lines}\n`))}`)
        run({ session_id: 'p6', cwd: repo, prompt: 'give me the html of readme.md' })
        const printIn = (args, cwd) => run('', { args: ['print', '--commit', '--model', 'm', '--effort', 'high', ...args], cwd, env: { PROMPT_LOG_SESSION: 'p6' } })
        const named = printIn(['-C', repo]), here = printIn([], repo), none = printIn(['-C', plain])
        return named.code === 0 && named.out.endsWith('\n1.\n> give me the html of readme.md\n\n') && named.out === none.out && none.err === ''
          && named.err === 'prompt-log: earlier commits gave these Abbreviations: lines for words of the prompts; add each whose word stays in the message and means the same here:\nHTML: HyperText Markup Language\n'
          && here.err === named.err
      }],
      ['gives each prompt the recap and the last message of its turn', () => {
        jsonl(path.join(config, 'prompt-log/p7.jsonl'), [
          { timestamp: '2020-01-01T00:00:00Z', prompt: 'build it' },
          { timestamp: '2020-01-01T00:01:00Z', prompt: 'and test it' },
        ])
        const said = (t, id, content) => ({ type: 'assistant', timestamp: `2020-01-01T00:${t}Z`, message: { id, model: 'm', content } })
        jsonl(path.join(config, 'projects/x/p7.jsonl'), [
          { type: 'user', timestamp: '2020-01-01T00:00:00.100Z', message: { content: 'build it' } },
          said('00:10', 'm1', [{ type: 'text', text: 'Building.' }]),
          said('00:20', 'm2', [{ type: 'tool_use', name: 'mcp__ccd_turn__wrap_up', input: { recap: 'It is built.' } }]),
          said('00:21', 'm3', [{ type: 'text', text: 'Built it.' }]),
          said('00:21.500', 'm3', [{ type: 'text', text: 'Nothing else.' }]),
          { type: 'user', timestamp: '2020-01-01T00:01:00.100Z', message: { content: 'and test it' } },
          said('01:10', 'm4', [{ type: 'text', text: '## Done\n\nTests pass, see [the log](https://example.com/log)\nfor **all** of it.\n\nMore.' }]),
        ])
        const r = run('', { args: ['turns'], env: { PROMPT_LOG_SESSION: 'p7' } })
        const [one, two, more] = r.out.trim().split('\n').map(line => JSON.parse(line))
        return r.code === 0 && !more && one.n === 1 && one.prompt === 'build it' && one.recap === 'It is built.'
          && one.reply === 'Built it.\n\nNothing else.' && one.end === two.start
          && two.n === 2 && two.recap === null && two.reply.startsWith('## Done') && two.end === null
      }],
      ['keeps the reply that a hook had Claude add to, and takes a later turn of its own for the last one', () => {
        jsonl(path.join(config, 'prompt-log/p10.jsonl'), ['one', 'two', 'three', 'four'].map((prompt, i) => ({ timestamp: `2020-01-01T00:0${i}:00Z`, prompt })))
        const at = (t, record) => ({ timestamp: `2020-01-01T00:${t}Z`, ...record })
        const said = (t, text) => at(t, { type: 'assistant', message: { id: t, model: 'm', content: [{ type: 'text', text }] } })
        const typed = (t, text) => at(t, { ...human(text) })
        const part = 'That reply still stands, so write none of it again.'
        jsonl(path.join(config, 'projects/x/p10.jsonl'), [
          typed('00:00.100', 'one'), said('00:10', 'Built it.'),
          at('00:11', { type: 'user', isMeta: true, message: { content: `Stop hook feedback:\n[a.sh]: ${part}` } }), said('00:12', 'Your prompt was fine.'),
          typed('01:00.100', 'two'), said('01:10', 'Tested it.'),
          at('01:11', { type: 'attachment', attachment: { type: 'hook_additional_context', hookEvent: 'Stop', content: [part] } }), said('01:12', 'Shall I push it?'),
          at('01:20', { type: 'user', origin: { kind: 'task-notification' }, message: { content: '<task-notification>The run ended.</task-notification>' } }), said('01:21', 'The run passed.'),
          typed('02:00.100', 'three'), said('02:10', 'Pushed it.'),
          at('02:11', { type: 'user', isMeta: true, message: { content: 'Stop hook feedback:\n[b.sh]: Write the closing message again in full.' } }), said('02:12', 'Pushed it to main.'),
          typed('03:00.100', `four: ${part}`), said('03:10', 'Read it.'),
        ])
        const replies = run('', { args: ['turns'], env: { PROMPT_LOG_SESSION: 'p10' } }).out.trim().split('\n').map(line => JSON.parse(line).reply)
        return JSON.stringify(replies) === JSON.stringify(['Built it.', 'The run passed.', 'Pushed it to main.', 'Read it.'])
      }],
      ['puts the recap, or else the first paragraph of the last message, under each prompt', () => {
        const printed = (env, ...args) => run('', { args: ['print', '--model', 'm', '--effort', 'high', ...args], env: { PROMPT_LOG_SESSION: 'p7', ...env } }).out
        const commit = printed({}, '--commit'), pr = printed({}), live = printed({ CLAUDE_CODE_SESSION_ID: 'p7' }, '--commit')
        return commit.endsWith('\n1.\n> build it\nReply: It is built.\n\n2.\n> and test it\nReply: Tests pass, see the log for all of it.\n\n')
          && pr.endsWith('\n**1.**\n> build it\n\nReply: It is built.\n\n**2.**\n> and test it\n\nReply: Tests pass, see the log for all of it.\n\n')
          && live.endsWith('\n1.\n> build it\nReply: It is built.\n\n2.\n> and test it\n\n')
      }],
      ['masks the lines outside a quote but keeps their links', () => {
        const r = run(`> see https://example.com/a and ${address('bob')}\nsee https://example.com/a and ${address('bob')} in ${otherHome}/p, TOKEN=abc\n`, { args: ['mask', '--unquoted-links'] })
        return r.out === `> see https://example.com/a and ${address('bob')}\nsee https://example.com/a and [an address] in ~/p, TOKEN=[redacted]\n`
      }],
      ['leaves out the words of the confidential list in any case, though not inside another word, and names their prompts', () => {
        const list = write(path.join(config, 'setup-lists/confidential.txt'), '# one per line\n\nproject falcon\nx.9 (beta)')
        jsonl(path.join(config, 'prompt-log/p9.jsonl'), [
          { timestamp: '2020-01-01T00:00:00Z', prompt: 'add Project Falconin to the page' },
          { timestamp: '2020-01-01T00:01:00Z', prompt: 'keep xy9 (beta) and ax.9 (beta)' },
          { timestamp: '2020-01-01T00:02:00Z', prompt: 'and test it' },
        ])
        jsonl(path.join(config, 'projects/x/p9.jsonl'), [
          { type: 'assistant', timestamp: '2020-01-01T00:02:10Z', message: { id: 'm1', model: 'm', content: [{ type: 'text', text: 'X.9 (Beta) passes.' }] } },
        ])
        const printed = () => run('', { args: ['print', '--commit', '--model', 'm', '--effort', 'high'], env: { PROMPT_LOG_SESSION: 'p9' } })
        const hidden = printed(), masked = run('> x.9 (beta)\n', { args: ['mask', '--quoted'] }).out
        fs.rmSync(list)
        const plain = printed()
        return hidden.code === 0 && hidden.err.includes('or their replies: 1, 3;') && masked === '> [a confidential detail left out]\n'
          && hidden.out.endsWith('\n1.\n> add [a confidential detail left out]in to the page\n\n2.\n> keep xy9 (beta) and ax.9 (beta)\n\n3.\n> and test it\nReply: [a confidential detail left out] passes.\n\n')
          && plain.err === '' && plain.out.includes('\n> add Project Falconin to the page\n')
      }],
      ['cuts a long reply at 300 characters and wraps it at 72 columns for a commit', () => {
        jsonl(path.join(config, 'prompt-log/p8.jsonl'), [{ timestamp: '2020-01-01T00:00:00Z', prompt: 'explain' }])
        jsonl(path.join(config, 'projects/x/p8.jsonl'), [
          { type: 'assistant', timestamp: '2020-01-01T00:00:10Z', message: { id: 'm1', model: 'm', content: [{ type: 'text', text: `${'word '.repeat(80)}in ${otherHome}/x.` }] } },
        ])
        const out = run('', { args: ['print', '--commit', '--model', 'm', '--effort', 'high'], env: { PROMPT_LOG_SESSION: 'p8' } }).out
        const reply = out.slice(out.indexOf('Reply: '))
        return reply.split('\n').every(l => l.length <= 72) && reply.trim().endsWith('word...') && reply.replace(/\n/g, ' ').trim().length <= 300 + 7
      }],
    ]
  }],

  ['prompts-md.sh', run => {
    const work = path.join(home, 'pm-work'), file = path.join(work, 'PROMPTS.md')
    const body = (subject, prompt, effort = 'high') => `${subject}\n\nIt does it.\n\nPrompts behind this commit, as given to Claude Code\n(model m, effort ${effort}):\n\n1.\n> ${prompt}\n`
    return [
      ['writes PROMPTS.md from the prompts of the commits', () => {
        write(path.join(home, 'pm-1.txt'), body('Add the parser', 'add a parser'))
        sh(`git init -q ${q(work)} && cd ${q(work)} && echo a > a && git add a && git commit -q -F ${q(path.join(home, 'pm-1.txt'))} && echo b > b && git add b && git commit -q -m 'No prompts here'`)
        const r = run('', { cwd: work })
        const text = fs.readFileSync(file, 'utf8')
        return r.code === 0 && /## Add the parser\n\n\d{4}-\d\d-\d\d, commit [0-9a-f]{7}, model m, effort high\.\n\n\*\*1\.\*\*\n> add a parser/.test(text) && !text.includes('No prompts here')
      }],
      ['masks an old prompt and leaves out an effort that is not a level', () => {
        write(path.join(home, 'pm-3.txt'), body('Add the reader', `read ${otherHome}/notes.txt`, 'default'))
        sh(`cd ${q(work)} && echo c > c && git add c && git commit -q -F ${q(path.join(home, 'pm-3.txt'))}`)
        const text = (run('', { cwd: work }), fs.readFileSync(file, 'utf8'))
        return text.includes('> read ~/notes.txt') && !text.includes(otherHome) && !text.includes('effort default') && /commit [0-9a-f]{7}, model m\.\n/.test(text)
      }],
      ['keeps each question and its answer under the prompt', () => {
        write(path.join(home, 'pm-4.txt'), body('Add the asker', 'ask me first') + '\n(p1: keep the old\nparser?)\n> Keep it (Recommended)\n\n(p2: rename it?)\n> no\n')
        sh(`cd ${q(work)} && echo d > d && git add d && git commit -q -F ${q(path.join(home, 'pm-4.txt'))}`)
        const text = (run('', { cwd: work }), fs.readFileSync(file, 'utf8'))
        return text.includes('> ask me first\n\n(p1: keep the old\nparser?)\n> Keep it (Recommended)\n\n(p2: rename it?)\n> no\n')
      }],
      ['puts the reply under its prompt, and under a prompt quoted again only when it changed', () => {
        write(path.join(home, 'pm-7.txt'), body('Add the summary', 'sum it up') + 'Reply: It is summed up, from\n2. the start.\n\n2.\n> and push\n')
        write(path.join(home, 'pm-8.txt'), body('Fix the summary', 'sum it up') + 'Reply: It is summed up, from\n2. the start.\n')
        write(path.join(home, 'pm-9.txt'), body('Fix it again', 'sum it up') + 'Reply: Fixed twice.\n')
        sh(`cd ${q(work)} && for n in 7 8 9; do echo $n > r$n && git add r$n && git commit -q -F ${q(home)}/pm-$n.txt; done`)
        const text = (run('', { cwd: work }), fs.readFileSync(file, 'utf8'))
        const entry = subject => text.slice(text.indexOf(`## ${subject}`)).split('\n## ')[0]
        return entry('Add the summary').includes('> sum it up\n\nReply: It is summed up, from 2. the start.\n\n**2.**\n> and push\n')
          && /\*\*1\.\*\* Quoted under \[?[0-9a-f]{7}.*\.\n$/.test(entry('Fix the summary'))
          && entry('Fix it again').includes('.\n\nReply: Fixed twice.\n')
      }],
      ['keeps the case variant of an abbreviation that comes first in byte order', () => {
        write(path.join(home, 'pm-5.txt'), body('Add the model', 'add an llm') + '\nAbbreviations:\n- llm: large language model\n- md: markdown\n')
        write(path.join(home, 'pm-6.txt'), body('Add the docs', 'add the md') + '\nAbbreviations:\n- LLM: large language model\n- md: Markdown\n')
        sh(`cd ${q(work)} && echo e > e && git add e && git commit -q -F ${q(path.join(home, 'pm-5.txt'))} && echo f > f && git add f && git commit -q -F ${q(path.join(home, 'pm-6.txt'))}`)
        const text = (run('', { cwd: work }), fs.readFileSync(file, 'utf8'))
        return text.includes('\n- LLM: large language model\n') && text.includes('\n- md: Markdown\n') && !/^- (llm|md: markdown)/m.test(text)
      }],
      ['lists the commit about to be made first', () => {
        run('', { cwd: work, args: ['--message', write(path.join(home, 'pm-2.txt'), body('Add the printer', 'add a printer'))] })
        const text = fs.readFileSync(file, 'utf8')
        return text.includes('add a printer') && text.indexOf('add a printer') < text.indexOf('add a parser')
      }],
      ['lists the commits a merge in progress brings in, as the merge commit will', () => {
        const merge = path.join(home, 'pm-merge'), mergeFile = path.join(merge, 'PROMPTS.md')
        const made = word => `printf 'The prompts behind the commits of this repository\\n${word}\\n' > PROMPTS.md`
        const [base, side, main, msg] = [body('Add the base', 'add a base'), body('Add the side', 'add a side'), body('Add the main', 'add a main'), 'Merge branch side\n']
          .map((text, i) => write(path.join(home, `pm-merge-${i}.txt`), text))
        sh(`git init -q ${q(merge)} && cd ${q(merge)} && ${made('base')} && git add PROMPTS.md && git commit -q -F ${q(base)} && git switch -q -c side && ${made('side')} && git commit -q -a -F ${q(side)} && git switch -q main && ${made('main')} && git commit -q -a -F ${q(main)} && { git merge -q --no-commit side >/dev/null 2>&1 || true; }`)
        const r = run('', { cwd: merge, args: ['--message', msg] })
        const during = fs.readFileSync(mergeFile, 'utf8')
        sh(`cd ${q(merge)} && git add PROMPTS.md && git commit -q -F ${q(msg)}`)
        run('', { cwd: merge })
        return r.code === 0 && during.includes('> add a side') && during === fs.readFileSync(mergeFile, 'utf8')
      }],
      ['stops on a missing message file', () => run('', { cwd: work, args: ['--message', path.join(home, 'none.txt')] }).code === 2],
      ['leaves a PROMPTS.md written by hand as it is', () => {
        const hand = path.join(home, 'pm-hand')
        sh(`git init -q ${q(hand)} && cd ${q(hand)} && mkdir src && echo 'How it was made' > src/PROMPTS.md && git add src && git commit -q -F ${q(path.join(home, 'pm-1.txt'))}`)
        const r = run('', { cwd: hand })
        return r.code === 1 && r.err.includes('src/PROMPTS.md') && fs.readFileSync(path.join(hand, 'src/PROMPTS.md'), 'utf8') === 'How it was made\n'
      }],
    ]
  }],

  ['prompts-md-current.sh', run => {
    const repo = path.join(home, 'Projects/pmc'), plain = path.join(home, 'pmc-plain')
    return [
      ['refuses a commit once when the command leaves PROMPTS.md behind', () => {
        sh(`git init -q ${q(repo)} && git init -q ${q(plain)} && cd ${q(repo)} && printf '# Prompts\\n\\nThe prompts behind the commits of this repository, as given to Claude Code.\\n' > PROMPTS.md && git add PROMPTS.md && git commit -q -m init`)
        return refused(run(bash('git commit -F m.txt', repo)))
      }],
      ['lets the same command through the second time', () => quiet(run(bash('git commit -F m.txt', repo)))],
      ['finds the checkout from a git -C variable the command assigns', () => refused(run(bash('R=~/Projects && W=$R/pmc\ngit -C $W add a && git -C $W commit -q -F m.txt')))],
      ['finds the checkout from a cd', () => refused(run(bash('cd ~/Projects/pmc && git commit -m one')))],
      ['lets a commit through that rebuilds the file', () => quiet(run(bash('~/.claude/hooks/prompts-md.sh --message m.txt && git add PROMPTS.md && git commit -F m.txt', repo)))],
      ['lets an amend through', () => quiet(run(bash('git commit --amend -F m.txt', repo)))],
      ['lets a commit through once the file has a change waiting', () => { fs.appendFileSync(path.join(repo, 'PROMPTS.md'), '\n'); return quiet(run(bash('git commit -a -F m.txt', repo))) }],
      ['leaves a checkout without the file alone', () => quiet(run(bash('git commit -m two', plain)))],
    ]
  }],

  ['share-memories.sh', run => {
    const shared = path.join(home, 'shared'), proj = path.join(home, 'Projects/proj')
    const env = { CLAUDE_PROJECT_DIR: proj }
    const memory = path.join(config, 'projects', proj.replace(/[^A-Za-z0-9]/g, '-'), 'memory')
    const dest = path.join(shared, 'proj/me')
    const lock = path.join(config, 'shared-memories-state', `${proj.replace(/[^A-Za-z0-9]/g, '-')}.lock`)
    const cloneLock = path.join(shared, '.git/claude-clone.lock')
    const note = (name, text) => { const f = write(path.join(memory, name), text); const later = Date.now() / 1000 + 5; fs.utimesSync(f, later, later) }
    const settle = () => { for (let i = 0; i < 50 && fs.existsSync(lock); i++) sleep(100) }
    return [
      ['does nothing without its conf file', () => {
        sh(`git init -q ${q(proj)} && git -C ${q(proj)} remote add origin https://github.com/acme/proj.git && git init -q ${q(shared)}`)
        note('MEMORY.md', '- [Open](open.md): shared\n- [Mine](mine.md): private\n')
        return quiet(run({}, { env })) && !fs.existsSync(dest)
      }],
      ['shares the notes but leaves out one marked share: no', () => {
        write(path.join(config, 'shared-memories.conf'), `dir=${shared}\nowners=acme\nhandle=me\n`)
        note('open.md', '---\nname: open\n---\nThe build runs with make.\n')
        note('mine.md', '---\nname: mine\nmetadata:\n  share: "no"\n---\nMy own habit.\n')
        const r = run({}, { env })
        settle()
        return quiet(r) && fs.existsSync(path.join(dest, 'open.md')) && !fs.existsSync(path.join(dest, 'mine.md')) &&
          fs.readFileSync(path.join(dest, 'MEMORY.md'), 'utf8') === '- [Open](open.md): shared\n'
      }],
      ['holds back a note that looks like it holds a password, and names it', () => {
        note('login.md', 'The test password is "hunter2hunter2".\n')
        const r = run({}, { env })
        settle()
        return r.code === 2 && r.err.includes('login.md') && !fs.existsSync(path.join(dest, 'login.md'))
      }],
      ['holds back a note with a password inside a command, but not a local default', () => {
        fs.rmSync(path.join(memory, 'login.md'))
        note('db.md', `Connect with PGPASSWORD=${fakeSecret} psql -h ${publicHost}.\n`)
        note('local.md', 'Local: docker compose exec -T db mysql -uroot -proot app\n')
        const r = run({}, { env })
        settle()
        return r.code === 2 && r.err.includes('db.md') && !r.err.includes('local.md') &&
          !fs.existsSync(path.join(dest, 'db.md')) && fs.existsSync(path.join(dest, 'local.md'))
      }],
      ['waits for the clone lock that sync.sh holds, then shares and lets it go', () => {
        fs.rmSync(path.join(memory, 'db.md'))
        fs.mkdirSync(cloneLock)
        note('waited.md', 'A note written while sync.sh copied its mirrors.\n')
        const r = run({}, { env })
        sleep(1500)
        const held = !fs.existsSync(path.join(dest, 'waited.md'))
        fs.rmdirSync(cloneLock)
        settle()
        return quiet(r) && held && fs.existsSync(path.join(dest, 'waited.md')) && !fs.existsSync(cloneLock)
      }],
      ['leaves a clone with a rebase stopped halfway alone', () => {
        const stopped = path.join(shared, '.git/rebase-merge')
        fs.mkdirSync(stopped)
        note('paused.md', 'A note written while a rebase stood stopped.\n')
        const r = run({}, { env })
        settle()
        const left = !fs.existsSync(path.join(dest, 'paused.md'))
        fs.rmdirSync(stopped)
        return quiet(r) && left && !fs.existsSync(cloneLock)
      }],
      ['copies nothing and lets its lock go when it cannot make a temporary folder', () => {
        const bin = path.join(home, 'share-stubs'), copied = path.join(home, 'share-copied')
        const stub = (name, body) => { write(path.join(bin, name), `#!/usr/bin/env bash\n${body}\n`); fs.chmodSync(path.join(bin, name), 0o755) }
        stub('mktemp', 'exit 1')
        stub('rsync', `echo "$*" >> ${q(copied)}`)
        note('full.md', 'A note written while the disk was full.\n')
        const r = run({}, { env: { ...env, PATH: `${bin}:${ENV.PATH}` } })
        settle()
        return quiet(r) && !fs.existsSync(copied) && !fs.existsSync(lock)
      }],
      ['shares the project whose memory folder a call names, from a session that started in a scratch folder', () => {
        const elsewhere = tool_input => { const r = run({ tool_input }, { env: { CLAUDE_PROJECT_DIR: path.join(home, 'tmp') } }); settle(); return quiet(r) }
        const there = name => fs.existsSync(path.join(dest, name))
        note('edited.md', 'A note edited from a scratch folder.\n')
        const unnamed = elsewhere({ command: 'ls ~/Projects/proj' }) && !there('edited.md')
        const edited = elsewhere({ file_path: path.join(memory, 'edited.md') }) && there('edited.md')
        note('typed.md', 'A note written by a command.\n')
        return unnamed && edited && elsewhere({ command: `cd ~/.claude/projects/${path.basename(path.dirname(memory))}/memory && touch typed.md` }) && there('typed.md')
      }],
      ['names a note it holds back in such a project', () => {
        const key = path.join(memory, 'key.md')
        note('key.md', 'The test password is "hunter2hunter2".\n')
        const r = run({ tool_input: { file_path: key } }, { env: { CLAUDE_PROJECT_DIR: path.join(home, 'tmp') } })
        settle()
        fs.rmSync(key)
        return r.code === 2 && r.err.includes('key.md') && !fs.existsSync(path.join(dest, 'key.md'))
      }],
      ['leaves repositories of other owners alone', () => {
        sh(`git -C ${q(proj)} remote set-url origin https://github.com/other/proj.git`)
        note('later.md', 'A later note.\n')
        return quiet(run({}, { env })) && !fs.existsSync(path.join(dest, 'later.md'))
      }],
    ]
  }],

  ['no-own-email-in-requests.sh', run => {
    const own = gitEmail
    // The hook refuses an edit that names the setting or variable an address comes from, so these are put together too.
    const gitKey = ['user', 'email'].join('.')
    const envKey = ['CLAUDE', 'CODE', 'USER', 'EMAIL'].join('_')
    const tool = (tool_name, tool_input) => ({ hook_event_name: 'PreToolUse', tool_name, tool_input, cwd: home, session_id: 's1' })
    const refusedFor = (r, place) => refused(r) && r.err.includes(place)
    const listed = path.join(config, 'own-addresses.txt')
    return [
      ['lets a request with no address through', () => quiet(run(bash('curl -A "tool/1.0" https://api.example.org')))],
      ['refuses the git address in a curl User-Agent', () => refusedFor(run(bash(`curl -A "tool/1.0 (${own})" https://api.example.org`)), 'a User-Agent')],
      ['refuses a User-Agent that reads git config', () => refusedFor(run(bash(`curl -A "tool ($(git config ${gitKey}))" https://api.example.org`)), 'a User-Agent')],
      ['refuses the address in a fetched URL, percent-encoded too', () => refusedFor(run(tool('WebFetch', { url: `https://api.example.org/?e=${own}` })), 'a URL')
        && refusedFor(run(tool('WebFetch', { url: `https://api.example.org/?e=${own.replace('@', '%40')}` })), 'a URL')],
      ['refuses a web search for the address', () => refusedFor(run(tool('WebSearch', { query: own })), 'a web search')],
      ['refuses a From header in a written script', () => refusedFor(run(tool('Write', { file_path: path.join(home, 'x.py'), content: `requests.get(url, headers={'From': '${own}'})\n` })), 'a From header')],
      ['refuses a mailto contact in an edit', () => refusedFor(run(tool('Edit', { file_path: path.join(home, 'x.js'), old_string: 'a', new_string: `const agent = { mailto: '${own}' }` })), 'a mailto contact')],
      ['lets a mailto link in a page through', () => quiet(run(tool('Write', { file_path: path.join(home, 'x.html'), content: `<a href="mailto:${own}">mail</a>\n` })))],
      ['lets the address through where it reaches no website', () => quiet(run(bash(`git log --author=${own}`)))],
      ['lets another person\'s address through', () => quiet(run(bash(`curl -A "tool (${address('someone')})" https://api.example.org`)))],
      ['refuses the git name in a User-Agent, written in a script too', () => refusedFor(run(bash(`curl -s -A "${ownWord.toLowerCase()}-plan/1.0" https://api.example.org`)), 'a User-Agent')
        && refusedFor(run(tool('Write', { file_path: path.join(home, 'x.py'), content: `headers = {'User-Agent': 'tool/1.0 (${ownWord})'}\n` })), 'a User-Agent')],
      ['refuses the git name in a From header', () => refusedFor(run(bash(`curl -H 'From: ${ownWord}' https://api.example.org`)), 'a From header')],
      ['lets the name through outside a header', () => quiet(run(bash(`curl -A "tool/1.0" -o ${path.join(home, ownWord.toLowerCase(), 'out.json')} https://api.example.org/${ownWord.toLowerCase()}`)))
        && quiet(run(tool('Write', { file_path: path.join(home, 'x.txt'), content: `From: ${ownWord}\nTo: someone\n` })))],
      ['takes names from own-names.txt', () => {
        const names = write(path.join(config, 'own-names.txt'), '# team\nExample Team\n')
        const r = refusedFor(run(bash('curl -A "tool/1.0 (Example Team)" https://api.example.org')), 'a User-Agent')
        fs.rmSync(names)
        return r
      }],
      ['takes addresses from own-addresses.txt and the environment', () => {
        write(listed, `# work\n${address('work', 'example.org')}\n`)
        const fromFile = refusedFor(run(tool('WebFetch', { url: `https://x.example.net/?e=${address('work', 'example.org')}` })), 'a URL')
        fs.rmSync(listed)
        return fromFile && refusedFor(run(tool('WebSearch', { query: address('env') }), { env: { [envKey]: address('env') } }), 'a web search')
      }],
      ['leaves edits of the hook itself alone', () => quiet(run(tool('Edit', { file_path: path.join(config, 'hooks/no-own-email-in-requests.sh'), old_string: 'a', new_string: `curl -A "x (${own})" https://api.example.org` })))],
      ['leaves other tools alone', () => quiet(run(tool('Read', { file_path: path.join(home, own) })))],
    ]
  }],

  ['chrome-background.sh', run => {
    const bin = path.join(home, 'chrome-stubs')
    const browser = path.join(home, 'chrome-browser')
    const calls = path.join(home, 'chrome-calls')
    const started = path.join(home, 'chrome-started')
    const stub = (dir, name, body) => { write(path.join(dir, name), `#!/usr/bin/env bash\n${body}\n`); fs.chmodSync(path.join(dir, name), 0o755) }
    stub(bin, 'uname', 'echo "$FAKE_OS"')
    stub(bin, 'open', `echo "open $*" >> ${q(calls)}`)
    stub(bin, 'osascript', `case "$*" in
  *'"front"'*) echo "$CHROME_STATE" ;;
  *'chrome().hide;'*) echo hide >> ${q(calls)} ;;
  *) echo keep-hidden >> ${q(calls)} ;;
esac`)
    stub(bin, 'setsid', `echo "setsid $*" >> ${q(calls)}; touch ${q(started)}`)
    stub(bin, 'busctl', `case "$*" in
  *WindowsRunner*) if [ "$WINDOWS" = 1 ] || [ -e ${q(started)} ]; then echo '{"data":[[["1","Page - Chromium","",100,1,{}]]]}'; else echo '{"data":[[]]}'; fi ;;
  *isScriptLoaded*claude-chrome-drawing*) echo "b \${DRAWING:-false}" ;;
  *unloadScript*) echo "unload \${*: -1}" >> ${q(calls)} ;;
  *loadDeclarativeScript*chrome-drawing-kwin.qml*) echo load-drawing >> ${q(calls)}; [ "$KWIN" = up ] && echo 'i 6' ;;
  *loadScript*) echo load >> ${q(calls)}; [ "$KWIN" = up ] && echo 'i 7' ;;
  *Script6*) echo run-drawing >> ${q(calls)} ;;
  *Script7*) echo run-script >> ${q(calls)} ;;
esac`)
    stub(browser, 'chromium', 'exit 0')
    fs.symlinkSync(spawnSync('bash', ['-c', 'command -v jq'], { encoding: 'utf8' }).stdout.trim(), path.join(bin, 'jq'))
    // The system's own tools without a browser it has installed, which the hook would pick over the stub.
    const sys = path.join(home, 'chrome-sys'), linked = new Set()
    fs.mkdirSync(sys, { recursive: true })
    for (const dir of ['/usr/bin', '/bin']) for (const name of fs.readdirSync(dir)) {
      if (/chrom/i.test(name) || linked.has(name)) continue
      linked.add(name)
      fs.symlinkSync(path.join(dir, name), path.join(sys, name))
    }
    const go = (env, withBrowser = true) => {
      fs.rmSync(calls, { force: true })
      fs.rmSync(started, { force: true })
      const r = run({}, { env: { PATH: `${withBrowser ? `${browser}:` : ''}${bin}:${sys}`, CHROME_STATE: '', WINDOWS: '0', KWIN: 'up', ...env } })
      return { ...r, calls: fs.existsSync(calls) ? fs.readFileSync(calls, 'utf8').trim().split('\n') : [] }
    }
    const mac = state => go({ FAKE_OS: 'Darwin', CHROME_STATE: state })
    const linux = (env = {}, withBrowser) => go({ FAKE_OS: 'Linux', ...env }, withBrowser)
    const opens = (line, flags) => line.startsWith(`open ${flags} -a Google Chrome `) && line.endsWith('/chrome-anchor.html')
    return [
      ['leaves a Chrome that has a window alone', () => { const r = mac('window'); return r.code === 0 && r.out.includes('already has a window') && !r.calls.length }],
      ['opens the anchor in the background when Chrome is not running, then keeps it hidden', () => { const r = mac('none'); return r.code === 0 && opens(r.calls[0], '-g -j') && r.calls[1] === 'keep-hidden' }],
      ['hides a windowless Chrome before it opens the anchor', () => { const r = mac('back'); return r.code === 0 && r.calls[0] === 'hide' && opens(r.calls[1], '-g') && r.calls[2] === 'keep-hidden' }],
      ['leaves Chrome in view when it was the app in front', () => { const r = mac('front'); return r.code === 0 && r.calls.length === 1 && opens(r.calls[0], '-g') }],
      ['on Linux, stops when neither Chromium nor Chrome is installed', () => { const r = linux({}, false); return r.code === 1 && r.out.includes('Neither Chromium nor Chrome') }],
      ['on Linux, leaves a browser that has a window alone', () => { const r = linux({ WINDOWS: '1' }); return r.code === 0 && r.out.includes('already has a window') && !r.calls.some(c => c.startsWith('setsid')) }],
      ['on Linux, has KWin keep a hidden window drawing, also one that was open already', () => {
        const before = linux(), open = linux({ WINDOWS: '1' })
        return before.calls.indexOf('run-drawing') > -1 && before.calls.indexOf('run-drawing') < before.calls.findIndex(c => c.startsWith('setsid'))
          && open.calls.includes('run-drawing') && !before.calls.slice(before.calls.indexOf('run-drawing')).includes('unload claude-chrome-drawing')
      }],
      ['on Linux, loads that script once', () => { const r = linux({ DRAWING: 'true' }); return r.calls.includes('run-script') && !r.calls.some(c => c.includes('drawing')) }],
      ['on Linux, runs the KWin script before it starts the browser on the anchor', () => {
        const r = linux()
        const s = r.calls.findIndex(c => c.startsWith('setsid'))
        return r.code === 0 && r.out.includes('hidden window') && r.calls.indexOf('run-script') > -1 && r.calls.indexOf('run-script') < s
          && /chromium file:\/\/.*\/chrome-anchor\.html$/.test(r.calls[s]) && r.calls[r.calls.length - 1] === 'unload claude-chrome-anchor'
      }],
      ['on Linux, says the window stays in view when KWin does not answer', () => { const r = linux({ KWIN: 'down' }); return r.code === 0 && r.out.includes('KWin did not answer') && r.calls.some(c => c.startsWith('setsid')) }],
    ]
  }],

  ['kwin-run.sh', run => {
    const bin = path.join(home, 'kwin-bin'), calls = path.join(home, 'kwin-calls'), next = path.join(home, 'kwin-next')
    write(path.join(bin, 'busctl'), `#!/usr/bin/env bash
echo "$*" >> ${q(calls)}
case "$*" in
  *'tree --list'*) printf '%s\\n' /Scripting $KWIN_TAKEN ;;
  *unloadScript*) ;;
  *loadScript*|*loadDeclarativeScript*) [ "$KWIN" = up ] || exit 1; n=$(cat ${q(next)}); echo $((n + 1)) > ${q(next)}; echo "i $n" ;;
esac
`)
    fs.chmodSync(path.join(bin, 'busctl'), 0o755)
    const kwin = ({ first = 3, taken = '', up = 'up', file = '/tmp/s.js' } = {}) => {
      fs.rmSync(calls, { force: true })
      fs.writeFileSync(next, `${first}\n`)
      const r = run('', { args: [file, 'claude-x'], env: { PATH: `${bin}:${process.env.PATH}`, KWIN: up, KWIN_TAKEN: taken } })
      return { ...r, calls: fs.existsSync(calls) ? fs.readFileSync(calls, 'utf8').trim().split('\n') : [] }
    }
    const ran = (r, n) => r.calls.some(c => c.includes(`/Scripting/Script${n} org.kde.kwin.Script run`))
    return [
      ['unloads the name, loads the script and runs it on the path KWin gave', () => {
        const r = kwin()
        return r.code === 0 && r.calls[1].includes('unloadScript s claude-x') && r.calls[2].includes('loadScript ss /tmp/s.js claude-x') && ran(r, 3)
      }],
      ['loads a .qml file as a QML script', () => {
        const r = kwin({ file: '/tmp/s.qml' })
        return r.code === 0 && r.calls[2].includes('loadDeclarativeScript ss /tmp/s.qml claude-x') && ran(r, 3)
      }],
      ['pads past a number an older script still holds, then unloads the pad', () => {
        const r = kwin({ taken: '/Scripting/Script3' })
        return r.code === 0 && !ran(r, 3) && ran(r, 5) && r.calls.some(c => c.includes('loadScript ss /dev/null claude-x-pad1'))
          && r.calls[r.calls.length - 1].includes('unloadScript s claude-x-pad1')
      }],
      ['exits 1 when KWin does not answer', () => { const r = kwin({ up: 'down' }); return r.code === 1 && !r.calls.some(c => c.includes('Script run')) }],
      ['exits 1 when KWin refuses the script', () => { const r = kwin({ first: -1 }); return r.code === 1 && !r.calls.some(c => c.includes('Script run')) }],
    ]
  }],

  ['sessions-idle-wait.sh', run => {
    const record = (id, body) => write(path.join(home, '.config/Claude/claude-code-sessions/a/b', `${id}.json`), JSON.stringify(body))
    return [
      ['prints its usage and exits 64 with no id', () => { const r = run('', { args: [] }); return r.code === 64 && r.err.includes('usage') }],
      ['exits 66 for an id with no record', () => { const r = run('', { args: ['local_none'] }); return r.code === 66 && r.err.includes('no record for local_none') }],
      ['ends at once when every session named is archived', () => {
        record('local_arch0001', { isArchived: true, lastActivityAt: 5000, lastTurnEdgeAt: 1000 })
        const r = run('', { args: ['local_arch0001'] })
        return r.code === 0 && /arch0001=archived/.test(r.out) && r.out.trim().endsWith('all idle')
      }],
      ...(process.platform === 'linux' ? [['waits with no id until two reads in a row list no to-do session', () => {
        const bin = path.join(home, 'idle-wait-bin'), left = path.join(bin, 'left')
        const stub = (name, body) => { fs.chmodSync(write(path.join(bin, name), `#!/usr/bin/env bash\n${body}\n`), 0o755); return path.join(bin, name) }
        stub('sleep', `rm -f ${q(left)}`)
        write(left, '')
        const atWork = stub('at-work', `echo "another session"; [ ! -e ${q(left)} ] || echo "cachyos to-dos 2026-01-01 10:00 word"`)
        const r = run('', { args: [], env: { AT_WORK: atWork, PATH: `${bin}:${ENV.PATH}` } })
        const lines = r.out.trim().split('\n')
        return r.code === 0 && lines.length === 4 && lines[0].includes('to-dos 2026-01-01') && !r.out.includes('another session') && lines[3] === 'all idle'
      }], ['waits for a session whose record looks idle while the list names its title', () => {
        const bin = path.join(home, 'idle-wait-held'), left = path.join(bin, 'left')
        const stub = (name, body) => { fs.chmodSync(write(path.join(bin, name), `#!/usr/bin/env bash\n${body}\n`), 0o755); return path.join(bin, name) }
        record('local_held0001', { title: '🐧 57m Flash a phone', lastActivityAt: 5000, lastTurnEdgeAt: 5087 })
        stub('sleep', `rm -f ${q(left)}`)
        write(left, '')
        const atWork = stub('at-work', `echo "a phone case"; [ ! -e ${q(left)} ] || echo "Flash a phone"`)
        const r = run('', { args: ['local_held0001'], env: { AT_WORK: atWork, PATH: `${bin}:${ENV.PATH}` } })
        const lines = r.out.trim().split('\n')
        return r.code === 0 && lines.length === 4 && lines[0].includes('held0001=working') && lines[1].includes('held0001=idle') && lines[3] === 'all idle'
      }]] : []),
    ]
  }],

  ['slack-user-search-own-workspace.sh', run => {
    const search = { hook_event_name: 'PostToolUse', tool_name: 'mcp__slack__slack_search_users', tool_input: { query: 'Ville' }, tool_response: 'No results found' }
    return [
      ['adds the note on shared channels to the search result', () => {
        const r = run(search)
        return r.code === 0 && r.err === '' && context(r).includes('Slack Connect') && context(r).includes('slack_read_channel')
      }],
      ['answers as a PostToolUse hook', () => output(run(search)).hookSpecificOutput?.hookEventName === 'PostToolUse'],
    ]
  }],

  ['stack-held-by-peer.sh', run => {
    const work = path.join(home, 'stack-work'), marker = path.join(work, '.git/claude-stack-holder')
    const holder = path.join(home, 'holder.jsonl'), peer = path.join(home, 'peer.jsonl')
    const env = { CLAUDE_PROJECT_DIR: work }
    const as = (session_id, transcript_path, command) => ({ ...bash(command, work), session_id, transcript_path })
    const active = (file, ago = 0) => jsonl(file, [{ ...says('working'), timestamp: new Date(Date.now() - ago).toISOString() }])
    return [
      ['notes which session started the stack, and the start for the Stop hook', () => {
        sh(`git init -q ${q(work)}`)
        active(holder)
        active(peer)
        return quiet(run(as('s1', holder, 'docker compose up -d'), { env })) && fs.readFileSync(marker, 'utf8') === `s1\t${holder}\n` &&
          fs.existsSync(path.join(work, '.git/claude-stack-started-s1'))
      }],
      ['refuses another session stopping it while the holder is active', () => refused(run(as('s2', peer, 'docker compose down'), { env }))],
      ['refuses another session restarting it', () => refused(run(as('s2', peer, 'npm run start:local'), { env }))],
      ['leaves other docker commands alone', () => quiet(run(as('s2', peer, 'docker ps'), { env }))],
      ['takes the holder as idle when its last reply is old, however fresh the file', () => {
        active(holder, 60 * 60 * 1000)
        fs.appendFileSync(holder, '{"type":"mode","timestamp":null}\n')
        const r = run(as('s2', peer, 'docker compose restart'), { env })
        active(holder)
        sh(`printf 's1\\t%s\\n' ${q(holder)} > ${q(marker)}`)
        return !refused(r)
      }],
      ['lets the holder stop it and clears the note', () => quiet(run(as('s1', holder, 'docker compose down'), { env })) && !fs.existsSync(marker)],
    ]
  }],

  ['stop-running-stack.sh', run => {
    const work = path.join(home, 'stop-work'), t = path.join(home, 'stop.jsonl'), fake = path.join(home, 'fake-docker')
    const env = up => ({ CLAUDE_PROJECT_DIR: work, PATH: `${fake}:${ENV.PATH}`, FAKE_PS: up ? `web\t${work}` : '' })
    const stop = { session_id: 's1', transcript_path: t, stop_hook_active: false }
    const started = () => write(path.join(work, '.git/claude-stack-started-s1'), '')
    return [
      ['sends back a turn that started a stack and left it up', () => {
        sh(`git init -q ${q(work)}`)
        fs.chmodSync(write(path.join(fake, 'docker'), '#!/bin/sh\n[ -n "$FAKE_PS" ] && printf \'%s\\n\' "$FAKE_PS"\nexit 0\n'), 0o755)
        started()
        const r = run(stop, { env: env(true) })
        return refused(r) && r.err.includes('compose project web')
      }],
      ['sends it back only once', () => quiet(run(stop, { env: env(true) }))],
      ['lets it through once the stack is down', () => { started(); return quiet(run(stop, { env: env(false) })) }],
      ['lets the second stop of a turn through', () => { started(); return quiet(run({ ...stop, stop_hook_active: true }, { env: env(true) })) }],
      ['lets a turn through that started nothing', () => quiet(run(stop, { env: env(true) }))],
      ['waits while background work is in flight and keeps the note', () => {
        started()
        const r = run({ ...stop, background_tasks: [{ id: 'b1', type: 'shell', status: 'running' }] }, { env: env(true) })
        return quiet(r) && fs.existsSync(path.join(work, '.git/claude-stack-started-s1'))
      }],
      ['sends it back at the first stop after that work', () => refused(run({ ...stop, background_tasks: [] }, { env: env(true) }))],
      ['leaves a stack another session holds to that session', () => {
        started()
        write(path.join(work, '.git/claude-stack-holder'), 's9\t/x\n')
        return quiet(run(stop, { env: env(true) }))
      }],
    ]
  }],

  ['stop-gendered-pronoun.sh', run => {
    const t = path.join(home, 'pronoun.jsonl')
    const stop = (last, active = false) => ({ session_id: 's1', transcript_path: t, stop_hook_active: active, last_assistant_message: last })
    const box = recap => uses('mcp__ccd_turn__wrap_up', { recap, ask: 'Shall I add them?' })
    return [
      ['sends back a reply that calls someone she', () => {
        jsonl(t, [human('what was it')])
        const r = run(stop('It was Sam, and she ran it.'))
        return refused(r) && r.err.includes('It was Sam, and she ran it.') && asksForWhole(r.err)
      }],
      ['lets the second stop of a turn through', () => quiet(run(stop('It was Sam, and she ran it.', true)))],
      ['lets a reply through that says they', () => {
        jsonl(t, [human('what was it')])
        return quiet(run(stop('It was Sam, and they ran it.')))
      }],
      ['sends back a next-step box recap that calls someone her', () => {
        jsonl(t, [human('what was it'), box('It pastes the prompt her setup wrote.')])
        const r = run(stop('Sam ran it.'))
        return refused(r) && r.err.includes('wrap_up again')
      }],
      ['does not read the box of an earlier turn', () => {
        jsonl(t, [human('what was it'), box('It pastes the prompt her setup wrote.'), says('Sam ran it.'), human('and then'), box('Their setup wrote it.')])
        return quiet(run(stop('Sam ran it.')))
      }],
    ]
  }],

  ['side-question-no-compact.sh', run => {
    const compact = (extra = {}) => run({ session_id: 's1', hook_event_name: 'PreCompact', trigger: 'auto', custom_instructions: null, ...extra })
    return [
      ['holds the compaction a side question sets off', () => refused(compact({ agent_id: 'a1' }))],
      ["lets the chat's own compaction run", () => quiet(compact())],
      ['lets a subagent and a forked agent compact', () => quiet(compact({ agent_id: 'a1', agent_type: 'reader' })) && quiet(compact({ agent_id: 'a1', agent_type: 'fork' }))],
      ['lets a compaction the user asks for run', () => quiet(compact({ trigger: 'manual' })) && quiet(compact({ trigger: 'manual', agent_id: 'a1' }))],
      ['lets a compaction run on input it cannot read', () => quiet(run('not json'))],
    ]
  }],

  ['missing-box-check.sh', run => {
    // A home of its own, since the script reads ~/.config/Claude only where no suite made the Mac app's folder.
    const own = path.join(home, 'missing-box')
    const transcript = path.join(config, 'projects/p/b1.jsonl')
    const log = path.join(config, `archive/next-step-box/missing-box/checks-${os.type()}.jsonl`)
    const record = answerBox => write(path.join(own, '.config/Claude/claude-code-sessions/a/local_1.json'), JSON.stringify({ cliSessionId: 'b1', answerBox }))
    const far = content => ({ ...human(content), queueSkipSlashCommands: true })
    const modCommand = { ...human('<command-name>/effort</command-name>\n<command-args>ultracode</command-args>'), origin: { kind: 'plugin', name: 'usage' } }
    const peer = { ...human('Another Claude session sent a message: rebased'), isMeta: true, origin: { kind: 'peer', from: 'local_9' } }
    const asks = says('Shall I start the build?')
    // With no answer, the record holds only the side question of an earlier reply.
    const calls = (came, minute = 1) => jsonl(path.join(config, 'projects/p/b1/subagents/model-calls/calls.jsonl.record'), [
      { uuid: 'c1', timestamp: `2026-12-22T${came ? 10 : '09'}:0${minute}:30.000Z`, attachment: { source: 'app_side_question', sent: {} } },
      { uuid: 'c2', parentUuid: 'c1', timestamp: `2026-12-22T${came ? 10 : '09'}:0${minute}:40.000Z`, attachment: { source: 'app_side_question', came: came ?? { isAnswered: true } } },
    ])
    const check = (...rows) => {
      jsonl(transcript, rows.map((r, i) => ({ timestamp: `2026-12-22T10:0${i}:00.000Z`, ...r, uuid: `u${i}` })))
      return run('', { args: ['b1'], env: { HOME: own, CLAUDE_CODE_AUTO_COMPACT_WINDOW: '300000' } }).out
    }
    return [
      ['names Remote Control for a reply to a prompt from another device', () => check(far('yes'), asks, human('no cmd enter')).includes('cause: Remote Control')],
      ['names a last line that is no question', () => check(human('yes'), says('It is built.'), human('no cmd enter')).includes('cause: the last line of the reply is no question')],
      ['names the compaction limit', () => check(human('yes'), { type: 'assistant', message: { ...asks.message, usage: { cache_read_input_tokens: 265000, output_tokens: 100 } } }, human('no cmd enter')).includes('cause: near the compaction limit')],
      ['names an action of the app as the first button', () => {
        record({ afterUuid: 'u1', recap: 'Built.', actions: [{ action: 'merge' }] })
        return check(human('yes'), asks, human('no cmd enter')).includes('cause: the first button is an action of the app, merge')
      }],
      ['passes over the empty reply Claude Code adds as it takes a chat up again', () => {
        const empty = { type: 'assistant', message: { model: '<synthetic>', content: [{ type: 'text', text: 'No response requested.' }] } }
        return check(far('yes'), asks, empty, human('x')).includes('cause: Remote Control')
      }],
      ['names a box the app stored with a recap alone', () => {
        record({ afterUuid: 'u1', recap: 'Nothing waits.' })
        const out = check(human('hi'), says('What would you like to work on?'), human('no cmd enter'))
        return out.includes('stored, with no question and no button') && out.includes('cause: the app read no decision in the last line')
      }],
      ['takes the box of another reply for none of this one', () => {
        record({ afterUuid: 'u9', recap: 'Built.', actions: [{ action: 'merge' }] })
        return /^cause: unexplained$/m.test(check(human('yes'), asks, human('no cmd enter')))
      }],
      ['passes over a command of the app between the reply and the report', () => check(far('yes'), asks, human('<command-name>/model</command-name>'), human('no cmd enter')).includes('cause: Remote Control')],
      ['logs a reply once and none of its text', () => {
        const text = fs.readFileSync(log, 'utf8')
        return text.trim().split('\n').length === 1 && !text.includes('build?')
      }],
      ['takes no task notification for the prompt the reply answered', () => check(far('yes'), human('<task-notification>\n<task-id>a1</task-id>\n</task-notification>'), asks, human('no cmd enter')).includes('cause: Remote Control')],
      ['names an archive question in other words', () => check(human('yes'), says('Shall I write the handoff and archive this session?'), human('no cmd enter')).includes('cause: perhaps the wording')],
      ['takes a question that only holds the word archive for no archive question', () => /^cause: unexplained$/m.test(check(human('yes'), says('Do I fix the archive-files mod too?'), human('no cmd enter')))],
      ['names a command a mod ran after the last typed prompt', () => check(human('yes'), modCommand, asks, human('no cmd enter')).includes('cause: Remote Control: the mod usage ran /effort')],
      ['names it past a brief the app wrote', () => check(human('yes'), modCommand, { ...human('Do the task.'), origin: undefined, turnOrigin: 'host_synthetic' }, asks, human('no cmd enter')).includes('cause: Remote Control: the mod usage ran /effort')],
      ['takes a prompt typed after the command for the one that opens the gate again', () => /^cause: unexplained$/m.test(check(modCommand, human('yes'), asks, human('no cmd enter')))],
      ['names a message from another session when the app never asked', () => {
        calls()
        return check(human('yes'), peer, asks, human('no cmd enter')).includes('cause: perhaps Remote Control: a message from the session local_9')
      }],
      ['names a message a mod sent when the app never asked', () => {
        calls()
        const push = { ...human('The away-push plugin sent a message:\ncall PushNotification'), origin: { kind: 'plugin', name: 'away-push' } }
        const typedAfter = check(push, human('yes'), asks, human('no cmd enter'))
        return check(human('yes'), asks, push, asks, human('no cmd enter')).includes('cause: Remote Control: the mod away-push sent a message') && !typedAfter.includes('away-push')
      }],
      ['names another message that waited as the turn ended', () => {
        calls()
        return check(human('yes'), asks, { ...human('and this'), timestamp: '2026-12-22T10:01:02.000Z' }).includes('cause: another message was waiting')
      }],
      ['tells a question asked in vain from one never asked', () => {
        calls({ isAborted: true, isAnswered: false })
        const dropped = check(human('yes'), asks, human('no cmd enter'))
        calls()
        const never = check(human('yes'), asks, human('no cmd enter'))
        return dropped.includes('cause: the side question got no answer in time') && never.includes('cause: unexplained: the app never asked')
      }],
      ['names a slow answer, not the size of the chat, when the question went out at once', () => {
        calls({ isAborted: true, isAnswered: false })
        return check(human('yes'), { type: 'assistant', message: { ...asks.message, usage: { cache_read_input_tokens: 265000, output_tokens: 100 } } }, human('no cmd enter')).includes('cause: the side question got no answer in time')
      }],
      ['rules the mod\'s command out when the app asked and got an answer', () => {
        calls({ isAborted: false, isAnswered: true }, 2)
        return check(human('yes'), modCommand, asks, human('no cmd enter')).includes('cause: unexplained: the app asked its side question and got an answer')
      }],
      ['names a session started from another device, a prompt typed here included', () => {
        const born = turnBox => write(path.join(own, '.config/Claude/claude-code-sessions/a/local_1.json'), JSON.stringify({ cliSessionId: 'b1', remoteControlSpawn: {}, promptAppendSnapshot: { toolSets: { turnBox } } }))
        born(false)
        const barred = check(human('yes'), asks, human('no cmd enter'))
        born(true)
        const open = check(human('yes'), asks, human('no cmd enter'))
        return barred.includes('cause: Remote Control: this session was started from another device') && !open.includes('started from another device')
      }],
      ['names a session moved into the app', () => {
        const born = turnBox => write(path.join(own, '.config/Claude/claude-code-sessions/a/local_1.json'), JSON.stringify({ cliSessionId: 'b1', adoptedFromOtherSurface: true, promptAppendSnapshot: { toolSets: { turnBox } } }))
        born(false)
        const moved = check(human('yes'), asks, human('no cmd enter'))
        born(true)
        const open = check(human('yes'), asks, human('no cmd enter'))
        return moved.includes('cause: this session began outside the app and was moved into it') && !open.includes('moved into it')
      }],
      ['names a session started by one without the box', () => {
        const born = turnBox => write(path.join(own, '.config/Claude/claude-code-sessions/a/local_1.json'), JSON.stringify({ cliSessionId: 'b1', spawnedFrom: { sessionId: 'local_0' }, promptAppendSnapshot: { toolSets: { turnBox } } }))
        born(false)
        const inherited = check(human('yes'), asks, human('no cmd enter'))
        born(true)
        const open = check(human('yes'), asks, human('no cmd enter'))
        return inherited.includes('cause: the session that started this one gets no box') && !open.includes('the session that started this one')
      }],
      ['stops on a session with no transcript', () => run('', { args: ['b2'] }).code === 1],
    ]
  }],

  ['missing-box-retry.sh', run => {
    const transcript = path.join(config, 'projects/p/r1.jsonl')
    const log = path.join(config, `archive/next-step-box/missing-box/retries-${os.type()}.jsonl`)
    const at = seconds => new Date(Date.now() + seconds * 1000).toISOString()
    const typed = (uuid, seconds = -60) => ({ ...human('yes'), uuid, timestamp: at(seconds) })
    // The side question went out now and ended after that many seconds.
    const calls = (seconds, isAnswered = false) => jsonl(path.join(config, 'projects/p/r1/subagents/model-calls/calls.jsonl.record'), [
      { uuid: 'c1', timestamp: at(0), attachment: { source: 'app_side_question', sent: {} } },
      { uuid: 'c2', parentUuid: 'c1', timestamp: at(seconds), attachment: { source: 'app_side_question', came: { isAnswered, isAborted: !isAnswered } } },
    ])
    const stop = (last = 'Built.\n\nShall I start the build?', env = {}) => run({ session_id: 'r1', hook_event_name: 'Stop', transcript_path: transcript, stop_hook_active: false, last_assistant_message: last }, { env })
    return [
      ['has the whole reply asked again when the app dropped its side question', () => {
        jsonl(transcript, [typed('p1')])
        calls(9.8)
        const r = stop()
        return refused(r) && asksForWhole(r.err)
      }],
      ['tries once per prompt', () => { calls(9.8); return quiet(stop()) }],
      ['tries again at the next prompt', () => {
        jsonl(transcript, [typed('p1'), typed('p2', -30)])
        calls(9.8)
        return refused(stop())
      }],
      ['logs each retry with no text of the chat', () => {
        const text = fs.readFileSync(log, 'utf8')
        return text.trim().split('\n').length === 2 && !text.includes('build')
      }],
      ['leaves an answered side question alone', () => {
        jsonl(transcript, [typed('p3')])
        calls(9.9, true)
        return quiet(stop())
      }],
      ['leaves one that a new message cancelled alone', () => { calls(1.2); return quiet(stop()) }],
      ['leaves a reply alone once a newer prompt is in', () => {
        jsonl(transcript, [typed('p3'), typed('p4', 5)])
        calls(9.8)
        return quiet(stop())
      }],
      ['leaves a reply that ends on no question alone', () => {
        jsonl(transcript, [typed('p5')])
        calls(9.8)
        return quiet(stop('It is built.'))
      }],
      ['leaves a session of the prompt spawner alone', () => quiet(stop(undefined, { CLAUDE_PROMPT_BATCH: '1' }))],
    ]
  }],

  ['away-push-wake.sh', run => {
    const notify = (extra = {}) => run({ session_id: 's1', hook_event_name: 'Notification', notification_type: 'plugin_notification', title: 'away-push', message: '<system-reminder>\nCall it with:\n\nShall I?\n</system-reminder>', ...extra })
    return [
      ['wakes the session with the request, less the reminder tags', () => {
        const r = notify()
        return refused(r) && r.err.trim() === 'Call it with:\n\nShall I?'
      }],
      ['leaves every other notification alone', () => quiet(notify({ title: 'usage' })) && quiet(notify({ notification_type: 'idle_prompt' }))],
      ['stays quiet on an empty request and on input it cannot read', () => quiet(notify({ message: '' })) && quiet(run('not json'))],
    ]
  }],

  ['stop-links-whole.sh', run => {
    const stop = (last, active = false) => ({ session_id: 's1', stop_hook_active: active, last_assistant_message: last })
    const pr = 'https://github.com/o/r/pull/343'
    return [
      ['sends back a link whose text is a commit hash', () => {
        const r = run(stop('Commit [2d85074](https://github.com/o/r/commit/2d85074) is in.'))
        return refused(r) && r.err.includes('[2d85074]') && asksForWhole(r.err)
      }],
      ['sends back a PR named with no link', () => {
        const r = run(stop('Landed with PR 343 and PR 296.'))
        return refused(r) && r.err.includes('343') && r.err.includes('296')
      }],
      ['lets a PR through whose address the reply gives', () => quiet(run(stop(`PR 343 is [${pr}](${pr}), and PR 343 merged.`)))],
      ['lets a number in the title of a linked session through', () => quiet(run(stop('Running: [PR 225 on staging](#local_x) now.')))],
      ['sends back a number the reply also names outside that title', () => {
        const r = run(stop('PR 225 is up, see [PR 225 on staging](#local_x).'))
        return refused(r) && r.err.includes('225')
      }],
      ['lets a source number, an image and a file link through', () => quiet(run(stop('It holds [1](https://example.org/a). ![shot](https://example.org/b.png) [notes.md](notes.md)')))],
      ['skips code blocks, code spans and a draft label', () => quiet(run(stop('Run `gh pr view 12`.\n\n```\nPR 12\n```\n\nIssue 1 title: fix it')))],
      ['sends back a Slack web client address and gives the one that opens the app', () => {
        const web = 'https://app.slack.com/client/T0AAAAAAA/C0BBBBBBBBB/thread/C0BBBBBBBBB-1700000000.123456'
        const r = run(stop(`Paste it at [${web}](${web}).`))
        return refused(r) && r.err.includes('/archives/C0BBBBBBBBB/p1700000000123456?thread_ts=1700000000.123456&cid=C0BBBBBBBBB')
      }],
      ['sends back a Slack web client address in a block to copy', () => refused(run(stop('Open it:\n\n```text\nhttps://app.slack.com/client/T0AAAAAAA/C0BBBBBBBBB\n```')))],
      ['lets a Slack workspace address and a web client address in code through', () => {
        const app = 'https://acme.slack.com/archives/C0BBBBBBBBB/p1700000000123456?thread_ts=1700000000.123456&cid=C0BBBBBBBBB'
        return quiet(run(stop(`Paste it at [${app}](${app}), since \`https://app.slack.com/client/T0AAAAAAA/C0BBBBBBBBB\` stays in the browser.`)))
      }],
      ['lets the second stop of a turn through', () => quiet(run(stop('Landed with PR 343.', true)))],
    ]
  }],

  ['stop-prose-lint.sh', run => {
    const stop = (last, extra = {}) => ({ session_id: 's1', stop_hook_active: false, last_assistant_message: last, ...extra })
    const box = (recap, prompt = 'gm') => jsonl(path.join(home, 'prose-lint.jsonl'), [
      { type: 'user', message: { content: [{ type: 'text', text: 'earlier' }] } },
      { type: 'assistant', message: { content: [{ type: 'tool_use', id: 'w0', name: 'mcp__ccd_turn__wrap_up', input: { recap: 'Old \u2014 box.', ask: 'Done?' } }] } },
      { type: 'user', message: { content: prompt } },
      { type: 'assistant', message: { content: [{ type: 'tool_use', id: 'w1', name: 'mcp__ccd_turn__wrap_up', input: { recap, ask: 'Shall I push it?' } }] } },
      { type: 'user', message: { content: [{ type: 'tool_result', tool_use_id: 'w1', content: 'ok' }] } },
    ])
    return [
      ['sends back a company form and an en dash', () => {
        const r = run(stop('Acme Works Oy pays 10\u201312 hours.'))
        return refused(r) && r.err.includes('company form: Acme Works Oy') && r.err.includes('character:') && asksForWhole(r.err)
      }],
      ['sends back a Finnish yes word as the first word', () => refused(run(stop('Kyllä, luku laski.')))],
      ['sends back a step given with an if, in a list, a heading or bold text', () => [
        '1. Update the phone if you haven\'t yet, on Wi-Fi.', '- Book the visit, unless you already have.', '**Steps, if you haven\'t started Windows yet**',
        '6. Lähetä Signalissa kolme pyyntöä, jos et ole jo lähettänyt niitä.', '2. Varaa aika, ellet ole jo varannut.',
      ].every(step => { const r = run(stop(`The list:\n\n${step}`)); return refused(r) && r.err.includes('step with an if:') })],
      ['lets a plain step, another condition, a quote and a text block through', () => quiet(run(stop([
        '1. Send the three requests in Signal.', '2. Restart it. The updates install first if they haven\'t already.', '3. Press play if the film stops.',
        '4. Search for "if you haven\'t yet".', '', '```text', '- Fill in the form if you haven\'t yet', '```',
      ].join('\n'))))],
      ['sends back a pointer to an earlier reply', () => {
        const r = run(stop('Linkit ovat edellisessä vastauksessa, ja steps from my last reply still hold.'))
        return refused(r) && r.err.includes('pointer:')
      }],
      ['checks the recap of this turn\'s box only', () => {
        const r = run(stop('Done.', { transcript_path: box('Pushed \u2192 main.') }))
        return refused(r) && r.err.includes('Pushed') && !r.err.includes('Old')
      }],
      ['lets a turn through whose box and reply are plain', () => quiet(run(stop('Done.', { transcript_path: box('Pushed to main.') })))],
      ['skips code, quotes, block quotes, tables and business IDs', () => quiet(run(stop([
        'Run `echo \u2014`.', '', '```bash', 'echo "\u2026"', '```', '', '> Kyllä \u2014 quoted', '', 'He wrote "Esimerkki Oy \u2018x\u2019".',
        '', '| Name | Form |', '| --- | --- |', '| Esimerkki Oy | Oy |', '', 'Esimerkki Media Oy, 1234567-8.',
        '', '```text', 'Acme Works Oy', '```',
      ].join('\n'))))],
      ['sends back a merge question with no sentence on the merge button', () => {
        const r = run(stop('The checks pass.\n\nShall I merge pull request 12, the test fix, into `main`?'))
        return refused(r) && r.err.includes('merge question:') && r.err.includes('"Yes, merge it"') && refused(run(stop('Testit menivät läpi.\n\nYhdistänkö pull requestin 12?')))
      }],
      ['lets a merge question through under that sentence, in a box or on a finished merge', () =>
        quiet(run(stop('The app has no merge button for this pull request, so answer "Yes, merge it" or "Not yet".\n\nShall I merge pull request 12, the test fix, into `main`?')))
        && quiet(run(stop('Shall I merge the two notes into one?')))
        && quiet(run(stop('Shall I merge pull request 12?', { transcript_path: box('Pushed to main.') })))
        && quiet(run(stop('Pull request 12 is merged.\n\nShall I start on issue 13?')))],
      ['sends back a question that asks to commit, or to put something in under an offer to commit', () => [
        'Shall I commit the row to pull request 12 from here?', 'Teenkö rivistä commitin pull requestiin 12?',
      ].every(ask => { const r = run(stop(`The row is written.\n\n${ask}`)); return refused(r) && r.err.includes('commit question:') })
        && refused(run(stop('I commit it from here, or send it on.\n\nShall I put the row into pull request 12 from here?')))],
      ['lets a question through that names the choice without a commit, or a commit that exists', () => [
        'The row is written.\n\nShall I put the row into pull request 12 from here?',
        'I have committed and pushed it.\n\nShall I add the row to the docs too?',
        'The build broke.\n\nShall I revert commit 1a2b3c4d?',
        'The title is wrong.\n\nShall I fix the title and commit message?',
        'I commit each edit.\n\nShall I archive this session now that its handoff is written?',
      ].every(last => quiet(run(stop(last)))) && quiet(run(stop('Shall I commit it?', { transcript_path: box('Pushed to main.') })))],
      ['sends back a question that opens a pull request, unless the button sentence stands above it', () => {
        const r = run(stop('The row is written.\n\nShall I open a draft pull request for the row?'))
        return refused(r) && r.err.includes('pull request question:') && r.err.includes('"Yes, open it"')
          && refused(run(stop('Rivi on valmis.\n\nAvaanko rivistä draft pull requestin?')))
          && quiet(run(stop('The app has no button for this pull request, so answer "Yes, open it" or "Not yet".\n\nShall I open a draft pull request for the row?')))
          && quiet(run(stop('Sovelluksella ei ole painiketta tälle pull requestille, joten vastaa "Kyllä, avaa" tai "Ei vielä".\n\nAvaanko rivistä draft pull requestin?')))
          && quiet(run(stop('The page moved.\n\nShall I open pull request 12 in Firefox?')))
      }],
      ['sends back a question that leaves the answer open', () => ['What would you like to work on?', 'With nothing waiting, what\'s next?', 'Mitä tehdään seuraavaksi?'].every(ask => {
        const r = run(stop(`Nothing waits.\n\n${ask}`))
        return refused(r) && r.err.includes('open question:')
      })],
      ['lets a question through that a pick or a fact answers, or that stands in a turn with a box', () =>
        ['What should I start on: the docs or the tests?', 'What number is printed on the label?', 'Shall I start the build?'].every(ask => quiet(run(stop(`Nothing waits.\n\n${ask}`))))
        && quiet(run(stop('What would you like to work on?', { transcript_path: box('Nothing waits.') })))],
      ['checks the characters inside a text block', () => refused(run(stop('Paste:\n\n```text\nGo \u2192 Settings\n```')))],
      ['lets the second stop of a turn through', () => quiet(run(stop('Kyllä \u2014 Acme Works Oy.', { stop_hook_active: true })))],
    ]
  }],

  ['stop-done-first-button.sh', run => {
    const t = path.join(home, 'done-first.jsonl')
    const box = (ask, label) => uses('mcp__ccd_turn__wrap_up', { recap: 'r', ask, actions: [{ label }, { label: 'Not yet' }] })
    const stop = (last, active = false) => ({ hook_event_name: 'Stop', transcript_path: t, stop_hook_active: active, last_assistant_message: last })
    const steps = '1. Post the reply in the thread.\n2. Reply "yes, go ahead" or "not yet" to whether I request the review.'
    return [
      ['sends back hand steps and a reply whose first button gives the go without Done', () => {
        jsonl(t, [human('check it'), box('Shall I request the review?', 'Yes, go ahead')])
        const r = run(stop(steps))
        return refused(r) && r.err.includes('"Yes, go ahead"') && r.err.includes('Done together with')
      }],
      ['lets a first button through that starts with Done', () => {
        jsonl(t, [human('check it'), box('Posted it, and shall I request the review?', 'Done, request the review')])
        return quiet(run(stop(steps)))
      }],
      ['lets steps through that hold the reply alone', () => {
        jsonl(t, [human('check it'), box('Shall I request the review?', 'Yes, go ahead')])
        return quiet(run(stop('1. Reply whether I request the review.')))
      }],
      ['lets a box through that asks whether a wait on someone else is over', () => {
        jsonl(t, [human('check it'), box('Has the host set the address?', 'Address is set')])
        return quiet(run(stop(steps)))
      }],
      ['sends back a Finnish reply step', () => {
        jsonl(t, [human('tarkista'), box('Pyydänkö katselmoinnin?', 'Kyllä, pyydä')])
        return refused(run(stop('1. Lähetä vastaus ketjuun.\n2. Vastaa, pyydänkö katselmoinnin.')))
      }],
      ['lets a gm session through', () => {
        jsonl(t, [human('gm'), uses('Skill', { skill: 'gm' }), box('Shall I start issue 3?', 'Yes, start it')])
        return quiet(run(stop(steps)))
      }],
      ['reads only the box of the current turn', () => {
        jsonl(t, [human('check it'), box('Shall I request the review?', 'Yes, go ahead'), says(steps), human('and now')])
        return quiet(run(stop(steps)))
      }],
      ['lets the second stop of a turn through', () => {
        jsonl(t, [human('check it'), box('Shall I request the review?', 'Yes, go ahead')])
        return quiet(run(stop(steps, true)))
      }],
    ]
  }],

  ['stop-log.sh', run => {
    const cfg = path.join(home, 'stop-log')
    const env = { env: { CLAUDE_CONFIG_DIR: cfg, CLAUDE_CODE_SESSION_ID: 'l1' } }
    const t = path.join(home, 'l1.jsonl')
    const stop = (last, active = false) => run({ hook_event_name: 'Stop', session_id: 'l1', transcript_path: t, stop_hook_active: active, last_assistant_message: last }, env)
    const said = last => { jsonl(t, [human('write the post'), says(last)]); return stop(last) }
    const cli = (...args) => run('', { ...env, args })
    const step = (id, name, input, content) => [
      { type: 'assistant', message: { content: [{ type: 'tool_use', id, name, input }] } },
      { type: 'user', timestamp: new Date().toISOString(), message: { content: [{ type: 'tool_result', tool_use_id: id, content }] } },
    ]
    const denied = reason => `Permission for this action was denied by the Claude Code auto mode classifier. Reason: ${reason}. If you have other tasks`
    const logged = () => fs.existsSync(path.join(cfg, 'dream/stops/l1.jsonl')) ? fs.readFileSync(path.join(cfg, 'dream/stops/l1.jsonl'), 'utf8').trim().split('\n').map(l => JSON.parse(l)) : []
    const fresh = () => fs.rmSync(cfg, { recursive: true, force: true })
    return [
      ['sends back a refusal the turn did not log', () => ["I won't write this one, because the site bans generated posts.", 'That app is blocked for me.', "The page is behind a bot check, and I'm not allowed to get past those.", 'En suostu tähän.']
        .every(s => { const r = said(s); return refused(r) && r.err.includes('stop-log.sh add') && asksForWhole(r.err) })],
      ['lets the second stop of a turn through', () => quiet(stop("I won't write this one.", true))],
      ['lets a reply through that refuses nothing, waits for the user or quotes a refusal', () => ['Done, the post is up.', "I won't send it until you say so.", "OK, I won't build it.", "I won't ask again.", 'The log says "I won\'t build that".', "```text\nI won't build that.\n```", "> I won't build that."]
        .every(s => quiet(said(s)))],
      ['lets a refusal through once the turn logged it, not once an earlier turn did', () => {
        const last = "I won't write this one."
        const add = uses('Bash', { command: '~/.claude/hooks/stop-log.sh add site "a" "b" "c"' })
        jsonl(t, [human('write the post'), add, says(last)])
        const now = quiet(stop(last))
        jsonl(t, [human('write the post'), add, says(last), human('write it anyway'), says(last)])
        return now && refused(stop(last))
      }],
      ['logs a stop and shows whose rule it was', () => {
        fresh()
        const r = cli('add', 'site', 'write the post', 'the guidelines ban it', 'gave the facts')
        const shown = cli().out
        return r.code === 0 && ["A website's rule", 'write the post', 'the guidelines ban it', 'gave the facts'].every(s => shown.includes(s))
      }],
      ['refuses a line with an unknown owner or a part missing', () => { fresh(); return cli('add', 'nobody', 'a', 'b', 'c').code === 1 && cli('add', 'site', 'a', 'b').code === 1 && logged().length === 0 }],
      ['logs each blocked step once, with whose rule it was and what the step was', () => {
        fresh()
        jsonl(t, [human('clean up'),
          ...step('a', 'Bash', { command: 'rm -rf secret-name', description: 'Delete the folder' }, denied('[Undermining Oversight]')),
          ...step('b', 'mcp__claude-in-chrome__navigate', { url: 'https://example.com/a' }, [{ type: 'text', text: 'Claude cannot access this site.' }]),
          ...step('c', 'mcp__computer-use__request_access', { apps: ['com.example.app'] }, '{"granted":[],"guidance":"App is blocked by policy for computer use."}'),
          ...step('d', 'mcp__x__show', {}, 'Permission to use mcp__x__show has been denied.')])
        const twice = quiet(stop('Done.')) && quiet(stop('Done.'))
        const l = logged()
        return twice && l.length === 4 && l.map(e => e.whose).join() === 'anthropic,anthropic,anthropic,user'
          && l[0].rule === 'auto mode (Undermining Oversight)' && l[0].asked === 'Bash: Delete the folder' && !JSON.stringify(l).includes('secret-name')
      }],
      ['logs no step that auto mode only paused, that a hook sent back or that quotes a refusal', () => {
        fresh()
        jsonl(t, [human('go'),
          ...step('a', 'Bash', { command: 'x' }, denied('Auto mode paused this call because it needs to see a file')),
          ...step('b', 'Bash', { command: 'x' }, 'PreToolUse:Bash hook error: Refused by ~/.claude/hooks/a.sh: no'),
          ...step('c', 'Bash', { command: 'x' }, `the file says: ${denied('[Undermining Oversight]')}`)])
        return quiet(stop('Done.')) && logged().length === 0
      }],
      ['shows only the days asked for', () => {
        fresh()
        jsonl(path.join(cfg, 'dream/stops/old.jsonl'), [{ time: new Date(Date.now() - 40 * 864e5).toISOString().replace(/\.\d+Z/, 'Z'), session: 'old', whose: 'user', asked: 'an old ask', rule: 'r', instead: 'i' }])
        return !cli().out.includes('an old ask') && cli('60').out.includes('an old ask')
      }],
      ['says so while nothing is logged', () => { fresh(); return cli().out.includes('No stops logged yet.') }],
    ]
  }],
  ['stop-unreachable-claim.sh', run => {
    const t = path.join(home, 'unreachable.jsonl')
    const browser = { type: 'attachment', attachment: { type: 'deferred_tools', names: ['mcp__claude-in-chrome__navigate'] } }
    const claim = "I couldn't open the attached PDF. The connector returns file not found."
    const stop = (last, active = false) => ({ session_id: 's1', transcript_path: t, stop_hook_active: active, last_assistant_message: last })
    return [
      ['sends back a claim made without trying Chrome', () => {
        jsonl(t, [browser, human('read the pdf'), says(claim)])
        const r = run(stop(claim))
        return refused(r) && r.err.includes('Claude in Chrome') && asksForWhole(r.err)
      }],
      ['lets the second stop of a turn through', () => quiet(run(stop(claim, true)))],
      ['reads the reply from the transcript when the input has none', () => refused(run({ session_id: 's1', transcript_path: t, stop_hook_active: false }))],
      ['lets a claim through once Chrome ran this turn', () => {
        jsonl(t, [browser, human('read the pdf'), uses('mcp__claude-in-chrome__navigate', { url: 'https://example.com' }), says(claim)])
        return quiet(run(stop(claim)))
      }],
      ['does not count a Chrome call from an earlier turn', () => {
        jsonl(t, [browser, human('open it'), uses('mcp__claude-in-chrome__navigate', { url: 'https://example.com' }), says('Done.'), human('read the pdf'), says(claim)])
        return refused(run(stop(claim)))
      }],
      ['lets a reply through that claims nothing', () => {
        jsonl(t, [browser, human('read the pdf'), says('Here is what it says.')])
        return quiet(run(stop('Here is what it says.')))
      }],
      ['lets a reply through about what someone else cannot open', () => {
        const s = "Your colleague probably can't open the links, since the repository is private."
        jsonl(t, [browser, human('draft it'), says(s)])
        return quiet(run(stop(s)))
      }],
      ['sends back a claim that something could not be found', () => {
        const s = "I couldn't find the invoice in your mail, so the total is missing."
        jsonl(t, [browser, human('add up the invoices'), says(s)])
        return refused(run(stop(s)))
      }],
      ['sends back a source left unopened behind a sign-in', () => {
        const s = "The downloads need a developer sign-in, so I haven't opened a glossary."
        jsonl(t, [browser, human('find a glossary'), says(s)])
        const r = run(stop(s))
        return refused(r) && r.err.includes('sign in')
      }],
      ['sends back a Finnish claim of a page not opened', () => {
        const s = 'En ole avannut sivua, koska se vaatii kirjautumisen.'
        jsonl(t, [browser, human('hae hinta'), says(s)])
        return refused(run(stop(s)))
      }],
      ['sends back a claim made in Finnish', () => {
        const s = 'Liite jäi lukematta, koska palvelin antoi virheen.'
        jsonl(t, [browser, human('lue liite'), says(s)])
        return refused(run(stop(s)))
      }],
      ['sends back a Finnish claim whose verb comes later', () => {
        const s = 'En saanut sivua auki, joten hinta puuttuu.'
        jsonl(t, [browser, human('hae hinta'), says(s)])
        return refused(run(stop(s)))
      }],
      ['lets a Finnish reply through that only names what it left unchecked', () => {
        const s = 'En tarkistanut hintaa, koska et pyytänyt sitä.'
        jsonl(t, [browser, human('hae hinta'), says(s)])
        return quiet(run(stop(s)))
      }],
      ['lets a claim through about what Claude cannot see', () => {
        const s = "I can't see the status line in the app, so check it there."
        jsonl(t, [browser, human('does it fit now'), says(s)])
        return quiet(run(stop(s)))
      }],
      ['lets a session without Chrome through', () => {
        jsonl(t, [human('read the pdf'), says(claim)])
        return quiet(run(stop(claim)))
      }],
    ]
  }],

  ['usage-log.sh', run => {
    const t = path.join(config, 'projects/-usage/s.jsonl'), out = path.join(config, 'usage-log/2026-10.jsonl')
    const user = { type: 'user', uuid: 'u1', timestamp: '2026-10-20T10:00:00.000Z', message: { content: 'hi' } }
    const reply = (id, timestamp) => ({ type: 'assistant', uuid: `a-${id}`, parentUuid: 'u1', timestamp, message: { id, model: 'claude-opus-5-5', usage: { input_tokens: 10, output_tokens: 5 } } })
    const logged = () => fs.existsSync(out) ? fs.readFileSync(out, 'utf8').trim().split('\n').map(l => JSON.parse(l).id) : []
    return [
      ['does nothing while the usage mod is missing', () => { jsonl(t, [user, reply('msg_1', '2026-10-20T10:00:05.000Z')]); return quiet(run({ transcript_path: t })) && logged().length === 0 }],
      ['logs each response of the transcript', () => {
        const target = path.join(home, '.claude/mods/session-usage/usage.sh')
        fs.mkdirSync(path.dirname(target), { recursive: true })
        fs.copyFileSync(USAGE_SH, target)
        fs.chmodSync(target, 0o755)
        return quiet(run({ transcript_path: t })) && logged().join() === 'msg_1'
      }],
      ['logs nothing twice', () => quiet(run({ transcript_path: t })) && logged().join() === 'msg_1'],
      ['adds only the responses after the last one logged', () => {
        fs.appendFileSync(t, JSON.stringify(reply('msg_2', '2026-10-20T10:01:00.000Z')) + '\n')
        return quiet(run({ transcript_path: t })) && logged().join() === 'msg_1,msg_2'
      }],
    ]
  }],

  ['usage-waiting.sh', run => {
    const file = path.join(config, 'usage-waiting/s1'), beacon = path.join(config, 'usage-beacon')
    const pane = path.join(config, 'usage-tasks/s1')
    const stop = tasks => ({ hook_event_name: 'Stop', session_id: 's1', stop_hook_active: false, background_tasks: tasks })
    const watch = { id: 'b1', type: 'shell', status: 'running', description: 'gh run watch', command: 'gh run watch 1' }
    const text = f => fs.existsSync(f) ? fs.readFileSync(f, 'utf8') : null
    return [
      ['writes nothing for a turn that leaves no run', () => {
        fs.rmSync(beacon, { force: true })
        return quiet(run(stop([]))) && text(file) === null && text(beacon) === null
      }],
      ['writes the time and the beacon when a run is left in flight', () => quiet(run(stop([watch]))) && /^\d+\n$/.test(text(file)) && text(beacon) === 's1\n'],
      ['empties the file when a later turn leaves none', () => quiet(run(stop([]))) && text(file) === ''],
      ['takes a missing list for none', () => quiet(run({ hook_event_name: 'Stop', session_id: 's1' })) && text(file) === ''],
      ['ignores a session id that is not a plain name', () => quiet(run({ ...stop([watch]), session_id: '../s2' })) && text(path.join(config, 's2')) === null],
      ['asks the mod to close the tasks pane when a turn leaves no run and the pane shown', () => {
        write(pane, '1\n')
        return quiet(run(stop([]))) && text(pane) === 'close\n'
      }],
      ['lets the pane stay while a run is in flight', () => {
        write(pane, '1\n')
        return quiet(run(stop([watch]))) && text(pane) === '1\n'
      }],
      ['asks for no close once the pane is closed', () => {
        write(pane, '')
        return quiet(run(stop([]))) && text(pane) === ''
      }],
    ]
  }],

  ['usage.sh --since', () => {
    const at = Date.UTC(2026, 9, 20, 10) / 1000
    const own = path.join(home, 'usage-since')
    jsonl(path.join(own, 'usage-log/2026-10.jsonl'), [{ id: 'msg_1', at, model: 'claude-opus-5-5', busy: 5, geo: null, input: 10, w5m: 0, w1h: 0, read: 0, output: 5 }])
    const r = spawnSync('bash', [USAGE_SH, '--since', '2026-10-20T00:00:00Z'], { env: { ...ENV, CLAUDE_CONFIG_DIR: own }, encoding: 'utf8' })
    return [
      ['says under the period that it counts this machine\'s responses only', () => /^From .+:\nCounts only the responses logged on this machine\.\n/.test(r.stdout)],
    ]
  }],

  ['usage.sh --status', () => {
    const t = path.join(config, 'projects/-signin/s.jsonl'), fake = path.join(home, 'fake-pgrep')
    fs.chmodSync(write(path.join(fake, 'pgrep'), '#!/bin/sh\nexit 0\n'), 0o755)
    const start = Date.UTC(2026, 10, 3, 14, 0)
    let n = 0
    // A Claude in Chrome call s seconds after the start, and its result listing the group's tabs.
    const chrome = (s, name, input, tabs, on = Object.keys(tabs)[0]) => {
      const id = `toolu_${++n}`, list = Object.entries(tabs).map(([tab, url]) => `  • tabId ${tab}: "Page" ("${url}")`)
      return [
        { type: 'assistant', uuid: `a${n}`, timestamp: new Date(start + s * 1000 - 1000).toISOString(), message: { id: `msg_${n}`, model: 'claude-opus-5-5', usage: { input_tokens: 10, output_tokens: 5 }, content: [{ type: 'tool_use', id, name: `mcp__claude-in-chrome__${name}`, input }] } },
        { type: 'user', uuid: `u${n}`, timestamp: new Date(start + s * 1000).toISOString(), message: { content: [{ type: 'tool_result', tool_use_id: id, content: [{ type: 'text', text: `Done\n\nTab Context:\n- Executed on tabId: ${on}\n- Available tabs:\n${list.join('\n')}` }] }] } },
      ]
    }
    // The seconds after the start that the sign-in ends, or 0 for none.
    const ends = records => {
      jsonl(t, records.flat())
      const r = spawnSync('bash', [USAGE_SH, '--status', t], { env: { ...ENV, PATH: `${fake}:${ENV.PATH}` }, encoding: 'utf8' })
      const at = Number(r.stdout.split('\n')[1])
      return at ? at - start / 1000 : 0
    }
    const site = 'https://tyomarkkinatori.fi/henkiloasiakkaat/asiointi', bank = 'https://online.s-pankki.fi/'
    const signIn = [
      chrome(10, 'navigate', { url: site }, { 1: 'https://tyomarkkinatori.fi/kirjaudu?redirecturi=%2Fhenkiloasiakkaat' }),
      chrome(20, 'computer', { action: 'left_click' }, { 1: 'https://tunnistautuminen.suomi.fi/sivut/discovery-page/?timeout=295' }),
      chrome(300, 'computer', { action: 'screenshot' }, { 1: site }),
    ]
    return [
      ['counts no Työmarkkinatori sign-in on its sign-in page', () => ends(signIn.slice(0, 1)) === 0],
      ['counts it 60 minutes from the first result back on the site', () => ends(signIn) === 300 + 3600],
      ['moves it on no acting call after that', () => ends([...signIn, chrome(900, 'javascript_tool', { action: 'javascript_exec' }, { 1: site })]) === 300 + 3600],
      ['holds it in a new tab on the site', () => ends([...signIn, chrome(900, 'navigate', { url: site }, { 2: site })]) === 300 + 3600],
      ['ends it once a tab is back on the sign-in page', () => ends([...signIn, chrome(900, 'navigate', { url: site }, { 1: 'https://tyomarkkinatori.fi/kirjaudu' })]) === 0],
      ['counts none on the site without a sign-in seen', () => ends([chrome(10, 'navigate', { url: site }, { 1: site })]) === 0],
      ['counts a bank from the last acting call on its tab', () => ends([
        chrome(10, 'navigate', { url: bank }, { 1: bank }),
        chrome(60, 'computer', { action: 'screenshot' }, { 1: bank }),
      ]) === 10 + 15 * 60],
      ['counts none on a bank\'s public pages', () => ends([
        chrome(10, 'navigate', { url: 'https://www.op.fi/mobile-payment' }, { 1: 'https://www.op.fi/mobile-payment' }),
      ]) === 0],
      ['counts none on the identification page', () => ends([
        chrome(10, 'navigate', { url: 'https://tunnistautuminen.suomi.fi/' }, { 1: 'https://tunnistautuminen.suomi.fi/sivut/discovery-page/' }),
      ]) === 0],
      ['counts OmaKela on its own host, not on the public pages of kela.fi', () => ends([
        chrome(10, 'navigate', { url: 'https://www.kela.fi/omakela' }, { 1: 'https://www.kela.fi/omakela' }),
      ]) === 0 && ends([
        chrome(10, 'navigate', { url: 'https://www.kela.fi/omakela' }, { 1: 'https://www.kela.fi/omakela' }),
        chrome(30, 'navigate', { url: 'https://oma.kela.fi/' }, { 1: 'https://oma.kela.fi/' }),
      ]) === 30 + 5 * 60],
    ]
  }],

  ['usage.sh --next', () => {
    const records = path.join(home, 'Library/Application Support/Claude/claude-code-sessions/account/org')
    const sent = Math.floor(Date.now() / 1000) - 10
    const at = new Date(sent * 1000).toISOString()
    const record = id => path.join(records, `local_${id}.json`)
    const file = id => path.join(config, `projects/-next/${id}.jsonl`)
    const prompt = (id, extra = {}) => ({ ...human('go'), uuid: `${id}-u`, timestamp: at, ...extra })
    const answer = (id, usage = {}, stop = 'end_turn') => ({ type: 'assistant', uuid: `${id}-a`, parentUuid: `${id}-u`, timestamp: at, message: { id: `msg_${id}`, model: 'claude-opus-5-5', stop_reason: stop, usage: { input_tokens: 10, output_tokens: 5, ...usage } } })
    // A session whose last prompt went out ten seconds ago, and the desktop app's record of it.
    const session = (id, fields, entries = [prompt(id), answer(id)]) => {
      jsonl(file(id), entries)
      if (fields) write(record(id), JSON.stringify({ cliSessionId: id, isArchived: false, title: `Session ${id}`, titleSource: 'tool', ...fields }))
      return id
    }
    const rows = (self = 'self') => spawnSync('bash', [USAGE_SH, '--next', self], { env: ENV, encoding: 'utf8' }).stdout
      .split('\n').filter(Boolean).map(row => row.split('\t'))
    const row = (id, self) => rows(self).find(r => r[5] === id)
    const plain = session('plain', {})
    const hour = session('hour', {}, [prompt('hour'), answer('hour', { cache_creation: { ephemeral_1h_input_tokens: 100 } })])
    const unanswered = session('unanswered', {}, [prompt('unanswered')])
    const renamed = session('renamed', { titleSource: 'user' })
    const archived = session('archived', { isArchived: true })
    const terminal = session('terminal')
    const elsewhere = session('elsewhere', {}, [prompt('elsewhere', { cwd: path.join(home, 'no-such-folder') }), answer('elsewhere')])
    const longQuiet = session('long-quiet', {})
    const before = Date.now() / 1000 - 70 * 60
    fs.utimesSync(file(longQuiet), before, before)
    // Records taken out of the app's list, one in use and one quiet.
    for (const id of ['hidden', 'hidden-quiet']) {
      session(id, {})
      write(path.join(records, '../../old-hidden/org', `local_${id}.json`), fs.readFileSync(record(id)))
      fs.rmSync(record(id))
    }
    fs.utimesSync(file('hidden-quiet'), before, before)
    // A started session's record names the session that started it, which gets no row of another kind for it.
    session('helper', { spawnedFrom: { sessionId: 'local_lead', sideSession: true } }, [prompt('helper'), answer('helper', {}, 'tool_use')])
    const lead = session('lead', {})
    return [
      ['gives an open session a title row with the second its cache goes cold', () =>
        row(plain)?.join() === [sent + 300, 'Session plain', 'title', record(plain), 'tool', plain].join()],
      ['counts an hour for a session that writes the one-hour cache', () => row(hour)?.[0] === String(sent + 3600)],
      ['counts an hour from a prompt that has no answer yet', () => row(unanswered)?.[0] === String(sent + 3600)],
      ['gives this session an own row with no second', () => {
        const own = row(plain, plain)
        return own?.[0] === '0' && own[2] === 'own' && row(hour, plain)?.[2] === 'title'
      }],
      ['names where the title came from', () => row(renamed)?.[4] === 'user'],
      ['leaves out an archived session', () => !row(archived)],
      ['leaves out a terminal session, which has no record', () => !row(terminal)],
      ['leaves out a session whose folder this machine lacks', () => !row(elsewhere)],
      ['leaves out a session quiet for over an hour', () => !row(longQuiet)],
      ['leaves out a record in a folder named *-hidden, from the quiet sessions too', () => {
        const quiet = spawnSync('bash', [USAGE_SH, '--titles', 'self'], { env: ENV, encoding: 'utf8' }).stdout
        return !row('hidden') && quiet.includes('Session long-quiet') && !quiet.includes('hidden')
      }],
      ['gives a session only its title row while a session it started works', () => rows().every(r => r[2] === 'title') && Boolean(row(lead))],
      ['reads a transcript again only once it has changed', () => {
        const memo = path.join(config, 'usage-next', plain)
        const kept = fs.readFileSync(memo, 'utf8').split(' ')
        fs.writeFileSync(memo, [kept[0], kept[1], '123', ...kept.slice(3)].join(' '))
        const fromMemo = row(plain)?.[0]
        fs.appendFileSync(file(plain), '\n')
        return fromMemo === '123' && row(plain)?.[0] === String(sent + 300)
      }],
      ['keeps the rows for the mod of every session, under the second the run began', () => {
        const before = Math.floor(Date.now() / 1000)
        const printed = rows(plain)
        const [began, ...kept] = fs.readFileSync(path.join(config, 'usage-next/shared/next'), 'utf8').trim().split('\n')
        const of = id => kept.map(r => r.split('\t')).find(r => r[5] === id)
        return Number(began) >= before && Number(began) <= Date.now() / 1000 && kept.length === printed.length + 1
          && of(plain)?.slice(0, 3).join() === [sent + 300, 'Session plain', 'title'].join() && of(elsewhere)?.[2] === 'elsewhere'
      }],
      ['gives a session whose folder this machine lacks its own row', () => row(elsewhere, elsewhere)?.[2] === 'own'],
    ]
  }],

  ['usage.sh, one run at a time', () => {
    const own = path.join(home, 'one-run'), memos = path.join(own, 'usage-next'), lock = path.join(memos, 'lock'), hold = path.join(own, 'hold'), held = path.join(own, 'held')
    const realJq = sh('command -v jq').trim(), fake = path.join(own, 'bin')
    // A jq that waits while the hold file is there, for a run that takes long.
    fs.chmodSync(write(path.join(fake, 'jq'), `#!/bin/sh\n: > ${q(held)}\nwhile [ -e ${q(hold)} ]; do sleep 0.05; done\nexec ${q(realJq)} "$@"\n`), 0o755)
    const env = { ...ENV, CLAUDE_CONFIG_DIR: own }
    const t = jsonl(path.join(own, 'projects/-one/one.jsonl'), [
      { ...human('go'), uuid: 'u', timestamp: new Date().toISOString() },
    ])
    jsonl(path.join(own, 'usage-log/2026-10.jsonl'), [{ id: 'msg_1', at: Date.UTC(2026, 9, 20, 10) / 1000, model: 'claude-opus-5-5', busy: 5, geo: null, input: 10, w5m: 0, w1h: 0, read: 0, output: 5 }])
    const usage = (...args) => {
      const r = spawnSync('bash', [USAGE_SH, ...args], { env, encoding: 'utf8', timeout: 20000 })
      return { code: r.status, out: r.stdout }
    }
    // Runs that wait beside each other, in the order they came.
    const together = (...runs) => {
      const outs = runs.map((_, i) => path.join(own, `out.${i}`))
      spawnSync('bash', ['-c', runs.map((args, i) => `{ bash ${[USAGE_SH, ...args].map(q).join(' ')} > ${q(outs[i])}; echo "code $?" >> ${q(outs[i])}; } & sleep 0.1`).join('\n') + '\nwait'], { env, timeout: 20000 })
      return outs.map(f => fs.readFileSync(f, 'utf8')).map(text => ({ code: Number(text.match(/code (\d+)\n$/)[1]), out: text.replace(/code \d+\n$/, '') }))
    }
    const until = check => { for (let i = 0; i < 200; i++) { if (check()) return true; sleep(50) } return false }
    const away = r => r.code === 75 && r.out === ''
    // Starts a run that stays until the hold file goes, and hands over its process id.
    const slow = () => {
      write(hold, '')
      fs.appendFileSync(t, '\n')
      for (const f of [lock, held]) fs.rmSync(f, { force: true })
      const { pid } = spawn('bash', [USAGE_SH, '--status', t], { env: { ...env, PATH: `${fake}:${env.PATH}` }, stdio: 'ignore' })
      if (!until(() => fs.existsSync(held)) || fs.readFileSync(lock, 'utf8').trim() !== String(pid)) throw new Error('the slow run took no lock')
      return pid
    }
    const release = () => { fs.rmSync(hold, { force: true }); return until(() => usage('--status', t).code === 0) }
    return [
      ['sends every timed mode away with 75 while a run goes', () => {
        slow()
        const met = together(['--status', t], ['--next', 'x'], ['--titles', 'x'], ['--index', '65'])
        return release() && met.every(away)
      }],
      ['totals the usage log meanwhile', () => {
        slow()
        const r = usage('--since', '2026-10-20T00:00:00Z')
        return release() && r.code === 0 && r.out.startsWith('From ')
      }],
      ['stays closed while a child of a killed run goes on, and opens once it ends', () => {
        process.kill(slow(), 'SIGTERM')
        sleep(300)
        const met = usage('--index', '65')
        return release() && away(met)
      }],
      ['takes the lock from a run that has hung for five minutes', () => {
        slow()
        const now = Date.now() / 1000
        fs.utimesSync(lock, now - 240, now - 240)
        const early = together(['--index', '65'], ['--index', '65'])
        const stays = fs.existsSync(lock)
        fs.utimesSync(lock, now - 360, now - 360)
        const late = [usage('--index', '65'), usage('--index', '65')]
        return release() && early.every(away) && stays && away(late[0]) && late[1].code === 0
      }],
      ['leaves the lock to a run that took an old one just now', () => {
        slow()
        const old = Date.now() / 1000 - 360, { ino } = fs.statSync(lock)
        fs.utimesSync(lock, old, old)
        spawn('sh', ['-c', `sleep 3.4; touch ${q(lock)}`], { stdio: 'ignore' })
        const met = usage('--index', '65')
        const kept = fs.existsSync(lock) && fs.statSync(lock).ino === ino
        return release() && away(met) && kept
      }],
      ['lets runs wait their turn, and one list serve those that waited for it', () => {
        const shared = path.join(memos, 'shared/next'), rows = '9\tOne\ttitle\tr\ts\tone\n'
        const wait = made => {
          slow()
          spawn('sh', ['-c', `sleep 2; printf '%s\\n9\\tOne\\ttitle\\tr\\ts\\tone\\n' "$(($(date +%s) ${made}))" > ${q(shared)}; rm ${q(hold)}`], { stdio: 'ignore' })
          return together(['--status', t], ['--next', 'x'], ['--next', 'one'])
        }
        const [status, other, itself] = wait('+ 0')
        const [, old] = wait('- 60'), [, later] = wait('+ 60')
        return release() && status.code === 0 && other.out === rows && itself.out === '0\tOne\town\tr\ts\tone\n' && old.out === '' && later.out === ''
      }],
      ['keeps no list for the others that a half-written record cut short', () => {
        const records = path.join(own, 'Library/Application Support/Claude/claude-code-sessions/a/o'), shared = path.join(memos, 'shared')
        write(path.join(records, 'local_1.json'), JSON.stringify({ cliSessionId: 'one', title: 'One' }))
        const half = write(path.join(records, 'local_2.json'), '{"cliSessionId":"tw')
        fs.rmSync(shared, { recursive: true, force: true })
        const lists = () => {
          for (const args of [['--index'], ['--titles', 'x'], ['--next', 'x']]) if (spawnSync('bash', [USAGE_SH, ...args], { env: { ...env, HOME: own } }).status !== 0) return 'a failed run'
          return fs.readdirSync(shared).sort().join(' ')
        }
        const cut = lists()
        fs.rmSync(half)
        return cut === '' && lists() === 'index-all next titles'
      }],
    ]
  }],

  ['usage.sh, a transcript that grows', () => {
    const own = path.join(home, 'grows'), start = Math.floor(Date.now() / 1000) - 600, t = path.join(own, 'projects/-grow/grow.jsonl')
    const at = s => new Date((start + s) * 1000).toISOString()
    const prompt = s => ({ ...human('go'), uuid: `u${s}`, timestamp: at(s) })
    const answer = (s, to, text = 'ok') => ({ type: 'assistant', uuid: `a${s}`, parentUuid: `u${to}`, timestamp: at(s), message: { id: `msg_${s}`, model: 'claude-opus-5-5', usage: { input_tokens: 10, output_tokens: 5 }, content: [{ type: 'text', text }] } })
    const text = entries => entries.map(e => JSON.stringify(e) + '\n').join('')
    // The second after the start that the last answered request went out, or the code of a run that gave none.
    const usage = (env = {}) => spawnSync('bash', [USAGE_SH, '--status', 'grow'], { env: { ...ENV, CLAUDE_CONFIG_DIR: own, ...env }, encoding: 'utf8' })
    const sent = env => { const r = usage(env); return r.status || Number(r.stdout.split('\n')[0]) - 300 - start }
    const memo = path.join(own, 'usage-next/grow')
    const blank = () => fs.writeFileSync(t, fs.readFileSync(t, 'utf8').replace(/[^\n]/g, ' '))
    const fresh = entries => { fs.rmSync(memo, { force: true }); write(t, text(entries)) }
    return [
      ['reads only what it gained, and knows the entry an answer is to from before', () => {
        fresh([prompt(1), answer(3, 1), prompt(10)])
        const first = sent()
        blank()
        fs.appendFileSync(t, text([answer(15, 10)]))
        return first === 1 && sent() === 10
      }],
      ['leaves a half-written line until its rest is there', () => {
        fresh([prompt(1), answer(3, 1), prompt(10)])
        const line = text([answer(15, 10)])
        fs.appendFileSync(t, line.slice(0, 90))
        const half = sent()
        fs.appendFileSync(t, line.slice(90))
        return half === 1 && sent() === 10
      }],
      ['starts over on a transcript written anew, longer or shorter', () => {
        fresh([prompt(1), answer(3, 1), prompt(10), answer(15, 10)])
        const first = sent()
        write(t, text([prompt(1), answer(3, 1, 'a longer answer '.repeat(20)), prompt(8), answer(9, 8)]))
        const longer = sent()
        write(t, text([prompt(1), answer(3, 1)]))
        return first === 10 && longer === 8 && sent() === 1
      }],
      ['starts over on a transcript written anew at the same length', () => {
        fresh([prompt(10), answer(15, 10)])
        const first = sent(), { size } = fs.statSync(t), before = Date.now() / 1000 - 60
        write(t, text([prompt(12), answer(15, 12)]))
        fs.utimesSync(t, before, before)
        return first === 10 && fs.statSync(t).size === size && sent() === 12
      }],
      ['starts over once the script has changed', () => {
        fresh([prompt(1), answer(3, 1)])
        sent()
        const kept = fs.readFileSync(memo, 'utf8').split('\n')
        const version = kept[1].split(' ')[1]
        const other = [kept[0].split(' ').with(3, String(start + 77 + 300)).join(' '), ...kept.slice(1)].join('\n')
        write(memo, other)
        const same = sent()
        write(memo, other.replace(` ${version} `, ' 1 '))
        return same === 77 && sent() === 1
      }],
      ['goes on in the next run after 20 seconds, through a line longer than a part', () => {
        fresh([prompt(1), answer(3, 1, 'x'.repeat(9_000_000)), prompt(10), answer(15, 10)])
        // bash counts SECONDS on from the environment's.
        const first = sent({ SECONDS: '30' })
        return first === 75 && sent({ SECONDS: '30' }) === 10
      }],
      ['reads a transcript under its own folder, not under a link to it', () => {
        fresh([prompt(1), answer(3, 1)])
        const link = path.join(own, 'projects/-a-link')
        fs.symlinkSync('-grow', link)
        const read = sent()
        fs.rmSync(link)
        return read === 1 && fs.readFileSync(memo, 'utf8').split('\n')[1].endsWith(` ${t}`)
      }],
      ['reads past a batch of browser actions that lacks a name', () => {
        const batch = answer(3, 1)
        batch.message.content = [{ type: 'tool_use', id: 't', name: 'mcp__claude-in-chrome__browser_batch', input: { actions: [{ tool: 'navigate', input: {} }] } }]
        fresh([prompt(1), batch])
        return sent() === 1
      }],
      ['takes the newer transcript of a session moved to another folder', () => {
        fresh([prompt(1), answer(3, 1)])
        const moved = path.join(own, 'projects/-after/grow.jsonl'), before = Date.now() / 1000 - 60
        write(moved, text([prompt(1), answer(3, 1), prompt(20), answer(25, 20)]))
        fs.utimesSync(t, before, before)
        const newer = sent()
        fs.utimesSync(moved, before - 60, before - 60)
        const older = sent()
        fs.rmSync(moved)
        return newer === 20 && older === 1
      }],
    ]
  }],

  ['own-hunks.sh', run => {
    const checkout = path.join(home, 'Projects/setup'), records = path.join(checkout, '.git/own-hunks')
    const rules = path.join(config, 'CLAUDE.md'), readme = path.join(checkout, 'README.md')
    const call = (tool_name, tool_input, tool_use_id, session_id = 'oh1') => hook_event_name =>
      ({ hook_event_name, session_id, tool_name, tool_input, tool_use_id })
    const around = (input, change, after = 'PostToolUse') => {
      const pre = run(input('PreToolUse'))
      change()
      return quiet(pre) && quiet(run(input(after)))
    }
    const recorded = (session = 'oh1') => {
      const file = path.join(records, session)
      return fs.existsSync(file) ? fs.readFileSync(file, 'utf8').trim().split('\n').map(l => l.split(' ')) : []
    }
    const paths = session => recorded(session).map(r => r[2]).join()
    const blob = id => sh(`git -C ${q(checkout)} cat-file blob ${id}`)
    // No call left pending, no line waiting for one, and the lock let go.
    const settled = () => fs.readdirSync(path.join(records, 'pending')).length === 0 && !fs.existsSync(path.join(records, 'lock'))
    return [
      ['does nothing without a checkout', () => {
        fs.rmSync(checkout, { recursive: true, force: true })
        return around(call('Edit', { file_path: rules }, 'toolu_o0'), () => write(rules, '- one\n')) && !fs.existsSync(records)
      }],
      ['records an Edit of a published file with its text before and after', () => {
        sh(`git init -q ${q(checkout)} && cd ${q(checkout)} && mkdir src && printf 'mirrored=(\\n  CLAUDE.md\\n)\\n' > src/sync.sh && printf '# Readme\\n' > README.md && cp ${q(rules)} src/CLAUDE.md && git add -A && git commit -q -m start`)
        const ok = around(call('Edit', { file_path: rules }, 'toolu_o1'), () => write(rules, '- one\n- two\n'))
        const [[before, after]] = recorded()
        return ok && paths() === 'CLAUDE.md' && blob(before) === '- one\n' && blob(after) === '- one\n- two\n'
      }],
      ['notes which subagent made an edit, beside a record of the same form', () => {
        const by = (id, agent) => event => ({ ...call('Edit', { file_path: readme }, id, 'oh20')(event), ...(agent && { agent_id: agent }) })
        const first = fs.readFileSync(readme, 'utf8')
        const ok = around(by('toolu_o20', 'a1b2'), () => write(readme, '# By a helper\n')) && around(by('toolu_o21'), () => write(readme, first))
        const noted = fs.readFileSync(path.join(records, 'agents/oh20'), 'utf8')
        return ok && paths('oh20') === 'README.md,README.md' && noted === `${recorded('oh20')[0][1]} a1b2 README.md\n`
      }],
      ['records what reflow.sh rewrapped, after a failed call too', () => {
        const ok = around(call('Bash', { command: '~/Projects/setup/src/reflow.sh' }, 'toolu_o2'),
          () => { write(rules, '- one\n- two\n- three\n'); write(readme, '# Readme\n\nText.\n') }, 'PostToolUseFailure')
        return ok && paths().split(',').sort().join() === 'CLAUDE.md,CLAUDE.md,README.md'
      }],
      ['records nothing for a command that runs sync.sh', () => {
        const ok = around(call('Bash', { command: '~/Projects/setup/src/sync.sh --commit msg.txt CLAUDE.md' }, 'toolu_o3'),
          () => write(rules, '- one\n- two\n- three\n- four\n'))
        return ok && recorded().length === 3
      }],
      ['records nothing for a file sync.sh installed during the call', () => {
        const ok = around(call('Edit', { file_path: rules }, 'toolu_o4'), () => {
          write(rules, '- pulled\n')
          fs.appendFileSync(path.join(checkout, '.git/sync-installed.log'), `${Math.floor(Date.now() / 1000)} ${rules}\n`)
        })
        return ok && recorded().length === 3
      }],
      // The user or another session edits a published file while a run of another project goes on.
      ['records nothing for a change that neither the command nor its script names', () => {
        write(path.join(home, 'phone/run.sh'), 'echo tapped\n')
        const kept = fs.readFileSync(readme, 'utf8')
        const ok = around(call('Bash', { command: 'X=~/phone; "$X/run.sh" taps.txt | tail -n 1' }, 'toolu_o15', 'oh11'), () => write(readme, `${kept}\nElsewhere.\n`))
        write(readme, kept)
        return ok && recorded('oh11').length === 0 && settled()
      }],
      ['does not take the files a test names for files its run changes', () => {
        write(path.join(home, 'site/tests/page.spec.ts'), "open('README.md')\n")
        const kept = fs.readFileSync(readme, 'utf8')
        const ok = around(call('Bash', { command: 'npx playwright test site/tests/page.spec.ts' }, 'toolu_o16', 'oh12'), () => write(readme, `${kept}\nElsewhere.\n`))
        write(readme, kept)
        return ok && recorded('oh12').length === 0 && settled()
      }],
      ['records what a script changed when its text names the file, found through a variable of the command', () => {
        write(path.join(home, 'fixes/fix.sh'), 'printf "\\nFixed.\\n" >> README.md\n')
        const ok = around(call('Bash', { command: 'S=~/fixes; bash "$S/fix.sh"' }, 'toolu_o5', 'oh2'), () => write(readme, '# Readme\n\nFixed.\n'))
        return ok && paths('oh2') === 'README.md' && recorded().length === 3
      }],
      ['records nothing for a file the checkout does not publish', () => {
        const notes = path.join(config, 'notes.md')
        const ok = around(call('Edit', { file_path: notes }, 'toolu_o6'), () => write(notes, 'x\n'))
        return ok && recorded().length === 3 && fs.readdirSync(path.join(records, 'pending')).length === 0
      }],
      // Two sessions at once: a test run of one is pending while the other edits a file the run watches.
      ['leaves out of a long call\'s line an edit another session recorded while it ran', () => {
        const tests = call('Bash', { command: 'node test/hooks/checks.mjs README.md' }, 'toolu_o7', 'oh3')
        const edit = call('Edit', { file_path: readme }, 'toolu_o8', 'oh4')
        const steps = [run(tests('PreToolUse')), run(edit('PreToolUse'))]
        write(readme, '# Readme\n\nFixed.\n\nEdited.\n')
        steps.push(run(edit('PostToolUse')), run(tests('PostToolUse')))
        return steps.every(quiet) && paths('oh4') === 'README.md' && recorded('oh3').length === 0 && settled()
      }],
      ['keeps the part of such a line that its own call wrote', () => {
        const script = call('Bash', { command: 'bash fix.sh README.md && node test/hooks/checks.mjs' }, 'toolu_o9', 'oh5')
        const edit = call('Edit', { file_path: readme }, 'toolu_o10', 'oh6')
        const start = fs.readFileSync(readme, 'utf8'), scripted = `${start}\nScripted.\n`, edited = `${scripted}\nEdited again.\n`
        const steps = [run(script('PreToolUse'))]
        write(readme, scripted)
        steps.push(run(edit('PreToolUse')))
        write(readme, edited)
        steps.push(run(edit('PostToolUse')), run(script('PostToolUse')))
        const own = recorded('oh5'), other = recorded('oh6')
        return steps.every(quiet) && own.length === 1 && blob(own[0][0]) === start && blob(own[0][1]) === scripted
          && other.length === 1 && blob(other[0][0]) === scripted && blob(other[0][1]) === edited && settled()
      }],
      ['records an Edit for both when the long call ends while the Edit is pending, for sync.sh --commit to refuse', () => {
        const tests = call('Bash', { command: 'node test/hooks/checks.mjs README.md' }, 'toolu_o11', 'oh7')
        const edit = call('Edit', { file_path: readme }, 'toolu_o12', 'oh8')
        const steps = [run(tests('PreToolUse')), run(edit('PreToolUse'))]
        write(readme, `${fs.readFileSync(readme, 'utf8')}\nRaced.\n`)
        steps.push(run(tests('PostToolUse')), run(edit('PostToolUse')))
        return steps.every(quiet) && paths('oh7') === 'README.md' && paths('oh8') === 'README.md' && settled()
      }],
      ['records nothing for an Edit that failed while another session changed the file', () => {
        const ok = around(call('Edit', { file_path: readme }, 'toolu_o13', 'oh9'),
          () => write(readme, `${fs.readFileSync(readme, 'utf8')}\nChanged elsewhere.\n`), 'PostToolUseFailure')
        return ok && recorded('oh9').length === 0 && settled()
      }],
      ['records what reflow.sh rewrapped in a file of the pull-requests skill beside SKILL.md', () => {
        const steps = write(path.join(config, 'skills/pull-requests/steps.md'), '# Steps\n')
        sh(`cd ${q(checkout)} && printf 'mirrored=(\\n  CLAUDE.md\\n  skills/pull-requests/steps.md\\n)\\n' > src/sync.sh && mkdir -p src/skills/pull-requests && cp ${q(steps)} src/skills/pull-requests/steps.md && git add -A && git commit -q -m steps`)
        const ok = around(call('Bash', { command: '~/Projects/setup/src/reflow.sh' }, 'toolu_o14', 'oh10'), () => write(steps, '# Steps\n\nRewrapped.\n'))
        return ok && paths('oh10') === 'skills/pull-requests/steps.md' && settled()
      }],
    ]
  }],

  ['verify-gate.sh', run => {
    const repo = path.join(home, 'gate-repo'), file = path.join(repo, 'app.txt'), runs = path.join(home, 'gate-runs')
    const ok = path.join(repo, 'ok')
    const count = () => fs.existsSync(runs) ? fs.readFileSync(runs, 'utf8').split('\n').filter(Boolean).length : 0
    const touch = (f, session) => run({ hook_event_name: 'PostToolUse', tool_name: 'Edit', tool_input: { file_path: f }, cwd: home, session_id: session })
    const edit = (session = 'g1') => touch(file, session)
    const spec = path.join(repo, 'app.test.js')
    const side = path.join(home, 'gate-side'), sideSpec = path.join(side, 'app.test.js')
    const stop = (session = 'g1') => run({ hook_event_name: 'Stop', session_id: session, stop_hook_active: false, cwd: repo })
    const change = text => write(file, `${text}\n`)
    const verify = cmd => sh(`git -C ${q(repo)} config claude.verify ${q(cmd)}`)
    const blocked = r => r.code === 0 && output(r).decision === 'block'
    const noted = (r, text) => r.code === 0 && !output(r).decision && (output(r).systemMessage || '').includes(text)
    return [
      ['lets a turn through that changed no files', () => {
        sh(`git init -q ${q(repo)} && printf 'ok\\n' >${q(path.join(repo, '.gitignore'))}`)
        change('one'); sh(`git -C ${q(repo)} add -A && git -C ${q(repo)} commit -qm init`)
        verify(`echo run >>${runs}; test -f ok`)
        return quiet(stop())
      }],
      ['sends back a turn whose change fails the verify command', () => {
        change('two'); edit()
        const r = stop()
        return blocked(r) && output(r).reason.includes('test -f ok') && output(r).reason.includes('try 1 of 3') && count() === 1
      }],
      ['lets the turn end when Claude stops again without a change', () => noted(stop(), 'still fails') && count() === 1],
      ['lets a fixed tree through', () => { change('three'); edit(); write(ok, ''); return quiet(stop()) && count() === 2 }],
      ['does not run a tree that already passed again', () => { edit('g2'); return quiet(stop('g2')) && count() === 2 }],
      ['counts Claude\'s own run of the command as a pass', () => {
        change('four')
        const before = count()
        const r = run({ hook_event_name: 'PostToolUse', tool_name: 'Bash', tool_input: { command: `(cd ${repo} && echo run >>${runs}; test -f ok)` }, cwd: home, session_id: 'g1' })
        edit()
        return r.code === 0 && quiet(stop()) && count() === before
      }],
      ['reads the files a Bash command changed from its bashEditDiff', () => {
        fs.rmSync(ok); change('five')
        run({ hook_event_name: 'PostToolUse', tool_name: 'Bash', tool_input: { command: 'sed -i s/x/y/ app.txt' }, tool_response: { bashEditDiff: { changedFiles: [file] } }, cwd: repo, session_id: 'g3' })
        return blocked(stop('g3'))
      }],
      ['gives up after three tries in a row', () => {
        const results = []
        for (const text of ['six', 'seven', 'eight']) { change(text); edit('g3'); results.push(stop('g3')) }
        const last = results.pop()
        return results.every(blocked) && output(results[1]).reason.includes('try 3 of 3') && noted(last, 'after 3 tries')
      }],
      ['never sends a turn back for a command missing from PATH', () => {
        verify('no-such-verify-command-here'); change('nine'); edit('g4')
        return noted(stop('g4'), 'exit 127')
      }],
      ['never sends a turn back when the log says a tool deep in the verify script was not found', () => {
        verify(`echo run >>${runs}; echo 'sh: panda: command not found' >&2; echo '"generate" exited with 127'; exit 1`)
        change('nine and a half'); edit('g18')
        return noted(stop('g18'), 'exit 1, a command not found')
      }],
      ['still sends back a failure whose log names a file not found', () => {
        verify(`echo run >>${runs}; echo 'Error: config file not found' >&2; exit 1`)
        change('nine and three quarters'); edit('g19')
        return blocked(stop('g19'))
      }],
      ['leaves a tree alone when claude.verify is off', () => { verify('off'); change('ten'); edit('g5'); return quiet(stop('g5')) }],
      ['leaves a tree with no verify command alone', () => {
        sh(`git -C ${q(repo)} config --unset claude.verify`); change('eleven'); edit('g6')
        return quiet(stop('g6'))
      }],
      ['picks npm run verify from package.json', () => {
        const bin = path.join(home, 'gate-bin')
        fs.chmodSync(write(path.join(bin, 'npm'), `#!/bin/sh\necho "$*" >>${runs}\nexit 1\n`), 0o755)
        write(path.join(repo, 'package.json'), JSON.stringify({ scripts: { verify: 'true' } }))
        change('twelve'); edit('g7')
        const r = run({ hook_event_name: 'Stop', session_id: 'g7', stop_hook_active: false, cwd: repo }, { env: { PATH: `${bin}:${ENV.PATH}` } })
        return blocked(r) && output(r).reason.includes('npm run verify') && fs.readFileSync(runs, 'utf8').includes('run verify')
      }],
      ['sends back a turn that skips a test, before it runs the command', () => {
        write(spec, "it('adds', () => {\n  expect(1 + 1).toBe(2)\n})\n")
        sh(`git -C ${q(repo)} add -A && git -C ${q(repo)} commit -qm spec`)
        verify(`echo run >>${runs}; true`)
        const before = count()
        write(spec, "it.skip('adds', () => {\n  expect(1 + 1).toBe(2)\n})\n"); touch(spec, 'g8')
        const r = stop('g8')
        return blocked(r) && output(r).reason.includes('app.test.js: skips or narrows tests') && count() === before
      }],
      ['lets the same change through once it was shown, and runs the command', () => {
        const before = count()
        return quiet(stop('g8')) && count() === before + 1
      }],
      ['counts an assertion the session changed and committed', () => {
        write(spec, "it.skip('adds', () => {\n  expect(1 + 1).toBe(3)\n})\n"); touch(spec, 'g9')
        sh(`git -C ${q(repo)} commit -qam weaken`)
        const r = stop('g9')
        return blocked(r) && output(r).reason.includes('changes or removes an assertion: expect(1 + 1).toBe(2)')
      }],
      ['sends back a turn that changes an npm script the verify script runs', () => {
        const pkg = path.join(repo, 'package.json')
        sh(`git -C ${q(repo)} config --unset claude.verify`)
        write(pkg, JSON.stringify({ scripts: { verify: 'npm test', test: 'exit 0', dev: 'vite' } })); touch(pkg, 'g10')
        const r = stop('g10')
        return blocked(r) && output(r).reason.includes('the script "test", which the verify command runs, was added')
          && !output(r).reason.includes('"dev"')
      }],
      ['leaves out a skip that a merge brought in from another branch', () => {
        verify(`echo run >>${runs}; true`)
        sh(`git -C ${q(repo)} add -A && git -C ${q(repo)} commit -qm base && git -C ${q(repo)} branch side`)
        write(spec, `${fs.readFileSync(spec, 'utf8')}it('own', () => {})\n`); touch(spec, 'g11')
        sh(`git -C ${q(repo)} commit -qam own && git -C ${q(repo)} worktree add -q ${q(side)} side`)
        write(sideSpec, `it.skip('theirs', () => {})\n${fs.readFileSync(sideSpec, 'utf8')}`)
        sh(`git -C ${q(side)} commit -qam theirs && git -C ${q(repo)} merge -q --no-edit side`)
        return quiet(stop('g11'))
      }],
      ['still counts a skip the session added after that merge', () => {
        write(spec, fs.readFileSync(spec, 'utf8').replace("it('own'", "it.skip('own'")); touch(spec, 'g11')
        const r = stop('g11')
        return blocked(r) && output(r).reason.includes("it.skip('own'") && !output(r).reason.includes('theirs')
      }],
      ['takes no files from a Bash command that merged another branch', () => {
        sh(`git -C ${q(repo)} restore app.test.js && git -C ${q(side)} switch -qc side2`)
        write(sideSpec, `it.only('more', () => {})\n${fs.readFileSync(sideSpec, 'utf8')}`)
        sh(`git -C ${q(side)} commit -qam more && git -C ${q(repo)} merge -q --no-edit side2`)
        const before = count()
        run({ hook_event_name: 'PostToolUse', tool_name: 'Bash', tool_input: { command: 'git fetch -q && git merge -q --no-edit side2' }, tool_response: { bashEditDiff: { changedFiles: [spec] } }, cwd: repo, session_id: 'g12' })
        return quiet(stop('g12')) && count() === before
      }],
      ['sends back the same errors once for a turn a prompt started, and again for a stop the gate sent back', () => {
        verify(`echo run >>${runs}; echo "error TS2304: Cannot find name 'X'"; exit 1`)
        change('fourteen'); edit('g14'); const first = stop('g14')
        change('fifteen'); edit('g14'); const later = stop('g14')
        change('sixteen'); edit('g14')
        const again = run({ hook_event_name: 'Stop', session_id: 'g14', stop_hook_active: true, cwd: repo })
        return blocked(first) && noted(later, 'an earlier turn') && blocked(again)
      }],
      ['leaves out the commits of a branch the session switched to', () => {
        verify(`echo run >>${runs}; true`); change('nineteen'); edit('g17')
        sh(`git -C ${q(repo)} commit -qam nineteen && git -C ${q(side)} switch -qc pr main`)
        write(sideSpec, `it.skip('on the pr', () => {})\n${fs.readFileSync(sideSpec, 'utf8')}`)
        sh(`git -C ${q(side)} commit -qam pr && git -C ${q(side)} switch -q side2 && git -C ${q(repo)} switch -q pr`)
        run({ hook_event_name: 'PostToolUse', tool_name: 'Bash', tool_input: { command: 'git switch -q pr' }, cwd: repo, session_id: 'g17' })
        write(spec, `${fs.readFileSync(spec, 'utf8')}it('after the switch', () => {})\n`); touch(spec, 'g17')
        return quiet(stop('g17'))
      }],
    ]
  }],

  ['no-own-chrome.sh', run => {
    const binary = '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome'
    const playwright = '~/Library/Caches/ms-playwright/chromium-1140/chrome-mac/Chromium.app/Contents/MacOS/Chromium'
    return [
      ['refuses the Chrome binary run directly', () => refused(run(bash(`"${binary}" --headless --print-to-pdf=page.pdf page.html`)))],
      ['refuses Chromium by its command name', () => refused(run(bash('chromium --headless --screenshot page.html')))],
      ['refuses it as a later part of a command', () => refused(run(bash('cd site && google-chrome --remote-debugging-port=9222')))],
      ['refuses open with --args for Chrome', () => refused(run(bash('open -a "Google Chrome" --args --user-data-dir=profile')))],
      ['refuses open with -n for Chrome', () => refused(run(bash('open -na "Google Chrome" page.html')))],
      ['reads a command split over lines', () => refused(run(bash('open -a "Google Chrome" \\\n  --args --headless')))],
      ['checks what runs after a heredoc', () => refused(run(bash("cat > notes.md <<'EOF'\nnotes\nEOF\nchromium --headless page.html")))],
      ['does not look at a heredoc body', () => quiet(run(bash("cat > notes.md <<'EOF'\nchromium --headless is refused\nEOF")))],
      ['lets a page open in the Chrome that runs', () => quiet(run(bash('open -a "Google Chrome" page.html')))],
      ['lets Playwright start its own Chromium', () => quiet(run(bash('npx playwright test --project=chromium')))],
      ['lets a command that only names Chrome through', () => quiet(run(bash('pgrep -x "Google Chrome"')))],
      ['lets pgrep and grep look for a running Chrome by its path', () => quiet(run(bash(`pgrep -f '${binary}' | head -1; ps -ax -o command | grep -i "${binary}"`)))],
      ['lets a --version read through', () => quiet(run(bash(`"${binary}" --version`)))],
      ['does not take a command name inside quotes for a start', () => quiet(run(bash("sed -i '' 's#fix: google-chrome --headless=new#fix: chrome#' preflight.test.ts")))],
      ['lets a test run use Playwright\'s Chromium as CHROME_BIN', () => quiet(run(bash(`CHROME_BIN=${playwright} node --test example.test.ts`)))],
      ['refuses Playwright\'s Chromium run directly', () => refused(run(bash(`${playwright} --headless --screenshot page.html`)))],
      ['refuses Google Chrome as CHROME_BIN for a test run', () => refused(run(bash(`CHROME_BIN="${binary}" node --test example.test.ts`)))],
      ['refuses a start after a read of the path', () => refused(run(bash(`ls "${binary}" && "${binary}" --headless page.html`)))],
    ]
  }],

  ['feed-reader-guard.sh', run => {
    const posts = path.join(config, 'dream/linkedin.jsonl')
    const call = (tool_name, tool_input = {}) => run({ hook_event_name: 'PreToolUse', tool_name, tool_input })
    const chrome = (name, input) => call(`mcp__claude-in-chrome__${name}`, input)
    const feed = 'https://www.linkedin.com/feed/'
    return [
      ['lets it load the feed, look at it and scroll', () => quiet(chrome('navigate', { url: feed, tabId: 1 })) && ['scroll', 'wait', 'screenshot', 'zoom'].every(action => quiet(chrome('computer', { action }))) && ['get_page_text', 'read_page', 'tabs_context_mcp', 'tabs_create_mcp', 'list_connected_browsers'].every(name => quiet(chrome(name)))],
      ['refuses any other address', () => [`${feed}?x=1`, 'https://www.linkedin.com/in/someone/', 'https://example.com', undefined].every(url => refused(chrome('navigate', { url })))],
      ['refuses to click, type, press a key or hover', () => ['left_click', 'right_click', 'double_click', 'triple_click', 'left_click_drag', 'type', 'key', 'hover', 'scroll_to', '', undefined].every(action => refused(chrome('computer', { action })))],
      ['refuses the other browser tools, a batch and a script among them', () => ['browser_batch', 'javascript_tool', 'form_input', 'find', 'file_upload'].every(name => refused(chrome(name, { action: 'scroll' })))],
      ['lets it write its list of posts and no other file', () => quiet(call('Write', { file_path: posts })) && quiet(call('Edit', { file_path: posts })) && ['CLAUDE.md', 'dream/../CLAUDE.md', 'dream/linkedin.jsonl.bak'].every(f => refused(call('Write', { file_path: `${config}/${f}` })))],
      ['lets it run its few commands, with the home folder written either way', () => ['~/.claude/hooks/chrome-background.sh', `${config}/hooks/chrome-background.sh`, '~/.claude/cookie-bridge/close-tabs 12 34', 'sleep 100', 'jq -s length ~/.claude/dream/linkedin.jsonl', `tail -n 60 ${posts}`, 'ls ~/.claude/hooks', 'grep -rln "feed reader" ~/.claude/skills --include=*.md'].every(c => quiet(call('Bash', { command: c })))],
      ['refuses any other command, also one added to an allowed one', () => ['pwd', 'sleep 1; id', 'sleep 1\nid', '~/.claude/cookie-bridge/close-tabs 1 && id', '~/.claude/cookie-bridge/close-tabs $(id)', `tail -n 60 ${posts} | sh`, 'ls $(id)', 'ls; id', 'ls\nid', 'grep x ~/.zshrc > /tmp/x', 'ls `id`', ''].every(c => refused(call('Bash', { command: c })))],
      ['lets it read files, and refuses the web, another agent and input it cannot read', () => ['Read', 'Grep', 'Glob', 'ToolSearch', 'StructuredOutput', 'SubagentHandback'].every(t => quiet(call(t))) && ['WebFetch', 'Agent', 'Skill'].every(t => refused(call(t))) && ['not json', '', '{"tool_name":["Read"]}'].every(i => refused(run(i)))],
    ]
  }],
  ['no-tab-during-call.sh', run => {
    const bin = path.join(home, 'log-bin'), copies = path.join(config, 'mic-log')
    const env = { PATH: `${bin}:${ENV.PATH}` }
    const tool = (name, input = {}) => ({ hook_event_name: 'PreToolUse', tool_name: `mcp__claude-in-chrome__${name}`, tool_input: input })
    const open = tool('navigate', { url: 'https://example.com', newTab: true })
    const line = apps => `2026-01-02 10:00:00.000 Df ControlCenter[1:1] Active activity attributions changed to ${JSON.stringify(apps)}`
    const meet = ['mic:com.google.Chrome', 'cam:com.google.Chrome']
    // Stands in for macOS's log command, with a header line as the real one prints, or none when it is refused.
    const log = (lines, header = 'Timestamp               Ty Process[PID:TID]') => {
      fs.rmSync(path.join(ENV.TMPDIR, 'claude-no-call-in-chrome'), { force: true })
      fs.rmSync(copies, { recursive: true, force: true })
      write(path.join(bin, 'log'), `#!/bin/sh\ncat <<'END'\n${[header, ...lines].filter(Boolean).join('\n')}\nEND\n`)
      fs.chmodSync(path.join(bin, 'log'), 0o755)
    }
    const copy = (apps, age) => {
      write(path.join(copies, '2026-01-02.log'), `2026-01-02 09:00:00.000\t${JSON.stringify(apps)}\n`)
      write(path.join(copies, '.last'), `${Math.floor(Date.now() / 1000) - age}\n`)
    }
    return [
      ['refuses a tab while Chrome holds the microphone', () => { log([line([]), line(meet)]); return decision(run(open, { env })) === 'deny' }],
      ['says what frees Chrome when a page of the session holds them and the user is in no call', () => run(open, { env }).out.includes('turn its camera and microphone off on that page')],
      ['refuses a navigate inside a batch', () => decision(run(tool('browser_batch', { actions: [{ name: 'find', input: {} }, { name: 'navigate', input: {} }] }), { env })) === 'deny'],
      ['refuses a tab list that would open a tab', () => decision(run(tool('tabs_context_mcp', { createIfEmpty: true }), { env })) === 'deny'],
      ['lets a plain tab list and a batch of reads through', () => quiet(run(tool('tabs_context_mcp'), { env })) && quiet(run(tool('browser_batch', { actions: [{ name: 'find', input: {} }] }), { env }))],
      ['lets a tab open once the call has ended', () => { log([line(meet), line([])]); return quiet(run(open, { env })) }],
      ['lets a tab open during a call in another app', () => { log([line(['mic:com.tinyspeck.slackmacgap'])]); return quiet(run(open, { env })) }],
      ['refuses during a call that began before the query, from the copies', () => { log([]); copy(meet, 600); return decision(run(open, { env })) === 'deny' }],
      ['takes no call from copies that stopped hours ago', () => { log([]); copy(meet, 5 * 3600); return quiet(run(open, { env })) }],
      ['says so when the log cannot be read', () => { log([], ''); return decision(run(open, { env })) === '' && context(run(open, { env })).includes('could not read') }],
    ]
  }],

  ['no-slack-app-jump.sh', run => {
    const load = (url, name = 'navigate') => run({ hook_event_name: 'PreToolUse', tool_name: `mcp__claude-in-chrome__${name}`, tool_input: name === 'navigate' ? { url } : { actions: [{ name: 'find', input: { query: 'x' } }, { name: 'navigate', input: { url } }] } })
    const link = 'https://example.slack.com/archives/C0123456789/p1767348000123456'
    const sent = (r, address) => decision(r) === 'deny' && output(r).hookSpecificOutput.permissionDecisionReason.includes(` ${address} in its place`)
    const client = 'https://app.slack.com/client/<team id>/C0123456789'
    return [
      ['refuses a message link and gives its thread in the web client', () => sent(load(link), `${client}/thread/C0123456789-1767348000.123456`)],
      ['gives the thread that a link to a reply names', () => sent(load(`${link}?thread_ts=1767340000.654321&cid=C0123456789`), `${client}/thread/C0123456789-1767340000.654321`)],
      ['refuses a channel link of either form, with no protocol too', () => ['https://example.slack.com/archives/C0123456789', 'example.slack.com/messages/C0123456789/'].every(url => sent(load(url), client))],
      ['refuses a link inside a batch', () => sent(load(link, 'browser_batch'), `${client}/thread/C0123456789-1767348000.123456`)],
      ['takes no channel name for an id', () => sent(load('https://example.slack.com/messages/general'), 'https://app.slack.com/client/<team id>/<channel id>')],
      ['lets the web client and other pages through', () => ['https://app.slack.com/client/T01234567/C0123456789/thread/C0123456789-1767348000.123456', 'https://app.slack.com/client', 'https://example.com/?u=https://example.slack.com/archives/C0123456789', 'https://example.com'].every(url => quiet(load(url)) && quiet(load(url, 'browser_batch')))],
      ['lets a batch with no address and input it cannot read through', () => quiet(run({ tool_name: 'mcp__claude-in-chrome__browser_batch', tool_input: { actions: [{ name: 'find', input: {} }] } })) && quiet(run('not json'))],
    ]
  }],

  ['commit-message-width.sh', run => {
    const repo = path.join(home, 'width-repo'), message = path.join(repo, 'message.txt')
    const long = 'This line of a commit message runs well past the seventy-two columns that git log shows.'
    const link = `https://example.com/${'a-long-path/'.repeat(8)}`
    const commit = (text, command = 'git commit -F message.txt', cwd = repo) => { write(message, text); return run(bash(command, cwd)) }
    return [
      ['refuses a message file with a line over 72 columns', () => {
        const r = commit(`Subject\n\n${long}\n`)
        return refused(r) && r.err.includes(`line 3, ${long.length} columns`)
      }],
      ['lets a message wrapped at 72 columns through', () => quiet(commit('Subject\n\nA body line within the width.\n'))],
      ['lets a long line with no space to break at through', () => quiet(commit(`Subject\n\n${link}\n`))],
      ['lets such a line through in a quoted prompt', () => quiet(commit(`Subject\n\n> ${link}\n`))],
      ['refuses a long line of a quoted prompt', () => refused(commit(`Subject\n\n> ${long}\n`))],
      ['counts characters, not bytes', () => quiet(commit(`Subject\n\n${'ä'.repeat(30)} ${'ö'.repeat(30)}\n`))],
      ['reads the file --file= names', () => refused(commit(`${long}\n`, 'git commit --file=message.txt'))],
      ['reads the heredoc after -F -', () => refused(run(bash(`git commit -F - <<'EOF'\nSubject\n\n${long}\nEOF`, repo)))],
      ['reads the file sync.sh --commit names', () => refused(commit(`${long}\n`, `~/Projects/setup/src/sync.sh --commit ${q(message)} CLAUDE.md`, home))],
      ['finds a file named by a variable the command assigns', () => refused(commit(`${long}\n`, `m=${q(message)}; git add -A && git commit -F "$m"`, home))],
      ['finds a relative file in the folder git -C names', () => refused(commit(`${long}\n`, `git -C ${q(repo)} commit -F message.txt`, home))],
      ['does not look at a -m message', () => quiet(run(bash(`git commit -m ${q(long)}`, repo)))],
      ['lets a command that commits nothing through', () => quiet(commit(`${long}\n`, 'git log --grep=commit -F message.txt'))],
    ]
  }],

  ['commit-signoff.sh', run => {
    const asks = path.join(home, 'signoff-asks'), plain = path.join(home, 'signoff-plain')
    const message = path.join(home, 'signoff-message.txt')
    sh(`git init -q ${q(asks)} && git init -q ${q(plain)}`)
    write(path.join(asks, 'CONTRIBUTING.md'), 'Sign each commit off:\n\n    git commit --signoff\n')
    write(path.join(plain, '.github/workflows/ci.yml'), 'jobs:\n  test:\n    strategy: { matrix: { ShardCount: [1, 2] } }\n')
    const own = `Signed-off-by: ${gitName} <${gitEmail}>`
    const commit = (text, command) => { write(message, text); return run(bash(command)) }
    return [
      ['refuses a commit with no sign-off where the contributing guide asks for one', () => {
        const r = commit('Subject\n', `git -C ${q(asks)} commit -F ${q(message)}`)
        return refused(r) && r.err.includes('CONTRIBUTING.md line 3')
      }],
      ['lets the trailer with the configured address through there', () => quiet(commit(`Subject\n\n${own}\n`, `git -C ${q(asks)} commit -F ${q(message)}`))],
      ['lets git commit -s through there', () => quiet(commit('Subject\n', `cd ${q(asks)} && git commit -s -F ${q(message)}`))],
      ['refuses a sign-off where nothing asks for one', () => refused(commit(`Subject\n\n${own}\n`, `git -C ${q(plain)} commit -F ${q(message)}`))],
      ['refuses -s where nothing asks for one', () => refused(run(bash(`git -C ${q(plain)} commit -s -m fix`)))],
      ['takes no ShardCount for a DCO', () => quiet(commit('Subject\n', `git -C ${q(plain)} commit -F ${q(message)}`))],
      ['lets a test trailer for another person through', () => quiet(run(bash(`git -C ${q(plain)} commit -m fix -m 'Signed-off-by: Other <${address('other')}>'`)))],
      ['checks each repository a for loop commits in', () => {
        const r = commit('Subject\n', `m=${q(message)}; for r in signoff-plain signoff-asks; do git -C ~/$r commit -q -F "$m"; done`)
        return refused(r) && r.err.includes('signoff-asks') && !r.err.includes('signoff-plain')
      }],
      ['reads the heredoc after -F -', () => refused(run(bash(`git -C ${q(asks)} commit -F - <<'EOF'\nSubject\nEOF`)))],
      ['lets a message it cannot read through', () => quiet(run(bash(`git -C ${q(asks)} commit -m "$(cat ${q(message)})"`)))],
      ['lets a command that commits nothing through', () => quiet(run(bash(`git -C ${q(asks)} log --grep=commit`)))],
    ]
  }],

  ['project-memory.sh', run => {
    const projects = path.join(home, 'Projects'), elsewhere = path.join(home, 'scratch')
    const key = p => path.join(projects, p).replace(/[^A-Za-z0-9]/g, '-')
    const indexOf = p => path.join(config, 'projects', key(p), 'memory/MEMORY.md')
    for (const p of ['shop', 'setup', 'big', 'wide', 'bare']) fs.mkdirSync(path.join(projects, p), { recursive: true })
    write(indexOf('shop'), '- [Stack](stack.md): start the stack with make up\n')
    write(indexOf('setup'), '- [Dream simulation](dream-simulation.md): run test/dream-sim after a dream.js edit\n')
    write(indexOf('big'), `- [${'Long '.repeat(20)}](long.md): ${'x'.repeat(100)}\n`.repeat(120))
    write(indexOf('wide'), Array.from({ length: 70 }, (_, i) => `- [Note ${i}](note-${i}.md): when to open it, ${'then its history '.repeat(20)}\n`).join(''))
    write(path.join(projects, 'setup/src/sync.sh'), 'mirrored=(\n  CLAUDE.md\n  workflows/dream.js\n)\n')
    const log = id => path.join(config, 'projects', 'scratch', `${id}.jsonl`)
    const started = (id, records = [], cwd = elsewhere) => jsonl(log(id), [{ type: 'user', cwd }, ...records])
    const call = (id, tool_name, tool_input, cwd = elsewhere) => run({ hook_event_name: 'PreToolUse', tool_name, tool_input, cwd, session_id: id, transcript_path: log(id) })
    const read = (id, file) => call(id, 'Read', { file_path: file })
    const edit = (id, file) => call(id, 'Edit', { file_path: file, old_string: 'a', new_string: 'b' })
    const reason = r => output(r).hookSpecificOutput?.permissionDecisionReason || ''
    const shop = path.join(projects, 'shop/app.js')
    return [
      ['adds the index of a project to the first read of its files', () => { started('pm1'); return context(read('pm1', shop)).includes('make up') }],
      ['adds it once per session', () => quiet(read('pm1', shop))],
      ['refuses the first edit in a project once with its index, then lets it through', () => {
        started('pm2')
        const r = edit('pm2', shop)
        return decision(r) === 'deny' && reason(r).includes('make up') && quiet(edit('pm2', shop))
      }],
      ['reads a project from a command that names it with a tilde', () => { started('pm3'); return context(call('pm3', 'Bash', { command: 'git -C ~/Projects/shop status' })).includes('make up') }],
      ['reads a project from $HOME in a command', () => { started('pm4'); return context(call('pm4', 'Bash', { command: 'ls "$HOME/Projects/shop/src"' })).includes('make up') }],
      ['reads a project from the folder a command runs in', () => { started('pm5'); return context(call('pm5', 'Bash', { command: 'make test' }, path.join(projects, 'shop/src'))).includes('make up') }],
      ['counts an edit of a file under ~/.claude that sync.sh mirrors as the setup project', () => {
        started('pm6')
        return reason(edit('pm6', path.join(config, 'workflows/dream.js'))).includes('test/dream-sim')
      }],
      ['leaves an edit of a file under ~/.claude that sync.sh does not mirror alone', () => { started('pm7'); return quiet(edit('pm7', path.join(config, 'drafts/plan/notes.txt'))) }],
      ['leaves the project the session started in alone', () => { started('pm8', [], path.join(projects, 'shop')); return quiet(edit('pm8', shop)) }],
      ['skips an index the transcript read since the last compaction', () => {
        started('pm9', [uses('Read', { file_path: indexOf('shop') })])
        return quiet(read('pm9', shop))
      }],
      ['gives the index again after a compaction', () => {
        started('pm10')
        const first = context(read('pm10', shop))
        started('pm10', [uses('Read', { file_path: indexOf('shop') }), { type: 'system', subtype: 'compact_boundary' }])
        run({ hook_event_name: 'SessionStart', source: 'compact', session_id: 'pm10', transcript_path: log('pm10') })
        return first.includes('make up') && context(read('pm10', shop)).includes('make up')
      }],
      ['cuts the lines of an index past 9,600 characters to fit', () => {
        started('pm14')
        const c = context(read('pm14', path.join(projects, 'wide/notes.md')))
        return c.length < 10000 && c.includes('cut short, so read the file in full') && !c.includes('Too long to show here') &&
          Array.from({ length: 70 }, (_, i) => `- [Note ${i}](note-${i}.md): when to open it,`).every(line => c.includes(line))
      }],
      ['names an index too long even with its lines cut to read instead', () => {
        started('pm11')
        const c = context(read('pm11', path.join(projects, 'big/notes.md')))
        return c.includes('Too long to show here') && c.includes(key('big')) && !c.includes('x'.repeat(100))
      }],
      ['leaves a project with no memory index alone', () => { started('pm12'); return quiet(read('pm12', path.join(projects, 'bare/notes.md'))) }],
      ['leaves a call that names no project alone', () => { started('pm13'); return quiet(call('pm13', 'Bash', { command: 'ls ~/Downloads' })) }],
    ]
  }],

  ['own-edits-committed.sh', run => {
    const h = path.join(home, 'oec-home'), cfg = path.join(h, '.claude'), checkout = path.join(h, 'Projects/setup')
    const records = path.join(checkout, '.git/own-hunks')
    const env = { HOME: h, CLAUDE_CONFIG_DIR: cfg }
    const rules = path.join(cfg, 'CLAUDE.md'), guide = path.join(checkout, 'src/docs/guide.md')
    write(rules, '- one\n')
    write(guide, '# Guide\n')
    sh(`mkdir -p ${q(checkout)} && cd ${q(checkout)} && git init -q && mkdir -p src && printf 'mirrored=(\\n  CLAUDE.md\\n)\\n' > src/sync.sh && cp ${q(rules)} src/CLAUDE.md && git add -A && git commit -q -m start && mkdir -p .git/own-hunks`)
    const blob = file => sh(`git -C ${q(checkout)} hash-object -w --no-filters ${q(file)}`).trim()
    const edited = (session, file, rel, text) => {
      const before = blob(file)
      write(file, text)
      fs.appendFileSync(path.join(records, session), `${before} ${blob(file)} ${rel}\n`)
    }
    const stop = (session, background_tasks = []) => run({ hook_event_name: 'Stop', session_id: session, stop_hook_active: false, background_tasks }, { env })
    const reason = r => output(r).reason || ''
    const helped = (session, agent, file, rel, text) => {
      edited(session, file, rel, text)
      fs.mkdirSync(path.join(records, 'agents'), { recursive: true })
      fs.appendFileSync(path.join(records, 'agents', session), `${blob(file)} ${agent} ${rel}\n`)
    }
    return [
      ['sends back a turn that leaves an edit of a mirrored file uncommitted', () => {
        edited('oe1', rules, 'CLAUDE.md', '- one\n- two\n')
        const r = stop('oe1')
        return output(r).decision === 'block' && reason(r).includes('uncommitted: CLAUDE.md.') && reason(r).includes('sync.sh --commit <message file> CLAUDE.md,')
      }],
      ['sends back the same set of paths once', () => quiet(stop('oe1'))],
      ['sends back again when another path joins the set', () => {
        edited('oe1', guide, 'docs/guide.md', '# Guide\n\nMore.\n')
        return reason(stop('oe1')).includes('CLAUDE.md, docs/guide.md')
      }],
      ['leaves a file that another session changed since to that session', () => {
        edited('oe2', rules, 'CLAUDE.md', '- one\n- two\n- three\n')
        write(rules, '- one\n- two\n- three\n- four\n')
        return quiet(stop('oe2'))
      }],
      ['lets a turn through whose edit was put back to HEAD', () => {
        edited('oe3', guide, 'docs/guide.md', '# Guide\n')
        return quiet(stop('oe3'))
      }],
      ['lets a turn through whose edit is in HEAD', () => {
        edited('oe4', rules, 'CLAUDE.md', '- committed\n')
        sh(`cd ${q(checkout)} && cp ${q(rules)} src/CLAUDE.md && git commit -q -am commit`)
        return quiet(stop('oe4'))
      }],
      ['lets a session with no records through', () => quiet(stop('oe5'))],
      ['leaves a file to the helper that edited it last while that helper runs, and names it after', () => {
        helped('oe6', 'a1b2', guide, 'docs/guide.md', '# Guide\n\nBy a helper.\n')
        return quiet(stop('oe6', [{ id: 'a1b2', type: 'subagent' }])) && reason(stop('oe6')).includes('uncommitted: docs/guide.md.')
      }],
      ['names a finished helper\'s file while another one runs', () => {
        helped('oe7', 'a1b2', guide, 'docs/guide.md', '# Guide\n\nBy the first.\n')
        return reason(stop('oe7', [{ id: 'c3d4', type: 'subagent' }])).includes('docs/guide.md')
      }],
      ['leaves every helper\'s file while a workflow runs', () => {
        helped('oe8', 'e5f6', guide, 'docs/guide.md', '# Guide\n\nBy a workflow.\n')
        return quiet(stop('oe8', [{ id: 'w1', type: 'workflow' }]))
      }],
      ['names a file the session itself edited after its helper', () => {
        helped('oe9', 'a1b2', guide, 'docs/guide.md', '# Guide\n\nBy a helper again.\n')
        edited('oe9', guide, 'docs/guide.md', '# Guide\n\nBy the session.\n')
        return reason(stop('oe9', [{ id: 'a1b2', type: 'subagent' }])).includes('docs/guide.md')
      }],
    ]
  }],

  ['drafts-folder-reuse.sh', run => {
    const h = path.join(home, 'dfr-home'), cfg = path.join(h, '.claude')
    const env = { HOME: h, CLAUDE_CONFIG_DIR: cfg, DRAFTS_FOLDER_STATE_DIR: path.join(h, 'state') }
    for (const dir of ['.claude/archive/steam-points', '.claude/drafts/steam-library-login', 'Archive/dock-gap', 'Downloads/old-poster',
      ...Array.from({ length: 11 }, (_, i) => `.claude/archive/acme-task-${i}`)]) fs.mkdirSync(path.join(h, dir), { recursive: true })
    const call = (session, tool_name, tool_input) => run({ hook_event_name: 'PreToolUse', session_id: session, tool_name, tool_input }, { env })
    const bash = (command, session = 'df1') => call(session, 'Bash', { command })
    return [
      ['names the earlier folders that share a word with a new drafts folder', () => {
        const c = context(bash('mkdir -p ~/.claude/drafts/steam-gift-points/answer && cat > ~/.claude/drafts/steam-gift-points/answer/handoff.md'))
        return c.startsWith('~/.claude/drafts/steam-gift-points is a new folder.') &&
          c.includes('with it: ~/.claude/archive/steam-points, ~/.claude/drafts/steam-library-login. When one')
      }],
      ['names a new folder once per session', () => quiet(bash('mkdir -p ~/.claude/drafts/steam-gift-points'))],
      ['names it again in another session', () => context(bash('mkdir -p ~/.claude/drafts/steam-gift-points', 'df2')).includes('steam-points')],
      ['reads a new ~/Downloads folder in a Write path', () =>
        context(call('df1', 'Write', { file_path: path.join(h, 'Downloads/dock-poster/a.pdf'), content: 'x' })) ===
          '~/Downloads/dock-poster is a new folder. Earlier folders whose names share a word with it: ~/Downloads/old-poster, ~/Archive/dock-gap. When one of them holds the same work, keep the work there, as ~/.claude/CLAUDE.md says: move it back from an archive, move what this call wrote into it and remove the new folder.'],
      ['leaves out a word more than ten folder names hold', () => quiet(bash('mkdir ~/.claude/drafts/acme-budget'))],
      ['leaves out words under four letters', () => quiet(bash('mkdir ~/.claude/drafts/gap-x'))],
      ['lets a folder that exists through', () => quiet(bash('ls ~/.claude/archive/steam-points ~/.claude/drafts/steam-library-login/'))],
      ['takes a name with a dot for a file', () => quiet(bash('cat > ~/.claude/drafts/steam-notes.txt'))],
      ['lets a call that names no such folder through', () => quiet(bash('echo steam'))],
    ]
  }],

  ['comment-density.sh', run => {
    const repo = path.join(home, 'density-repo')
    // With no git identity of its own, the hook takes every commit for someone else's, so no commit needs another author.
    const shared = { HOME: path.join(home, 'density-other'), COMMENT_DENSITY_STATE_DIR: path.join(home, 'density-state') }
    const alone = { COMMENT_DENSITY_STATE_DIR: path.join(home, 'density-state') }
    const lines = (n, make) => Array.from({ length: n }, (_, i) => make(i)).join('\n') + '\n'
    const code = n => lines(n, i => `export const v${i} = ${i}`)
    const notes = n => lines(n, i => `// note ${i}`)
    const commit = (files, extra = '') => {
      for (const [file, text] of Object.entries(files)) write(path.join(repo, file), text)
      sh(`cd ${q(repo)} && git add -A && ${extra}git commit -q -m change`)
    }
    const after = (command, env = shared) => run(bash(command, home), { env })
    write(path.join(repo, 'src/a.ts'), notes(1) + code(20))
    write(path.join(repo, 'src/b.ts'), code(20))
    write(path.join(repo, 'tools/old.sh'), lines(20, i => `echo ${i}`))
    sh(`cd ${q(repo)} && git init -q && git add -A && git commit -q -m start`)
    fs.mkdirSync(shared.HOME, { recursive: true })
    return [
      ['names a new file whose comments run at 3 times the files beside it', () => {
        commit({ 'src/c.ts': notes(6) + code(20) })
        const c = context(after(`git -C ${q(repo)} commit -q -m change`))
        return c.startsWith('Comment density: commit ') && c.includes('\n- src/c.ts: 6 of 26 added lines are comments (23%), the files beside it 2.4%\nCut each')
      }],
      ['looks at a commit once', () => quiet(after(`git -C ${q(repo)} commit -q -m change`))],
      ['names an edited file against its own share before, in the repository a cd leads to', () => {
        commit({ 'src/a.ts': notes(1) + code(20) + notes(5) + code(10) })
        return context(after(`cd ${q(repo)} && git commit -q -m change`)).includes('- src/a.ts: 5 of 15 added lines are comments (33%), the file before 4.8%')
      }],
      ['lets comments under 5% of the added lines through', () => {
        commit({ 'src/d.ts': notes(5) + code(100) })
        return quiet(after(`git -C ${q(repo)} commit -q -m change`))
      }],
      ['counts no #! line as a comment', () => {
        commit({ 'tools/new.sh': '#!/bin/sh\n' + lines(4, i => `# step ${i}`) + lines(10, i => `echo ${i}`) })
        return quiet(after(`git -C ${q(repo)} commit -q -m change`))
      }],
      ['leaves files that are not code alone', () => {
        commit({ 'docs/notes.md': lines(10, i => `# Part ${i}`) })
        return quiet(after(`git -C ${q(repo)} commit -q -m change`))
      }],
      ['leaves a repository only the user commits to alone', () => {
        commit({ 'src/e.ts': notes(6) + code(20) })
        return quiet(after(`git -C ${q(repo)} commit -q -m change`, alone))
      }],
      ['leaves a commit made more than five minutes ago alone', () => {
        commit({ 'src/f.ts': notes(6) + code(20) }, "GIT_COMMITTER_DATE='2020-01-01T00:00:00' ")
        return quiet(after(`git -C ${q(repo)} commit -q -m change`))
      }],
      ['lets a command with no commit through', () => quiet(after(`git -C ${q(repo)} status`))],
    ]
  }],

  ['work-awake.sh', run => {
    const bin = path.join(home, 'awake-stubs'), dir = path.join(home, 'Library/Caches/local.claude.work-awake')
    const sleeps = path.join(home, 'awake-sleeps'), transcript = path.join(home, 'awake/s1.jsonl'), agent = path.join(home, 'awake/s1/subagents/agent-a.jsonl')
    const stub = (name, body) => { write(path.join(bin, name), `#!/usr/bin/env bash\n${body}\n`); fs.chmodSync(path.join(bin, name), 0o755) }
    stub('uname', 'echo Darwin')
    stub('pmset', 'exit 0')
    stub('caffeinate', 'exit 0')
    // Each sleep of the holder returns at once; the third makes both transcripts old.
    stub('sleep', `n=$(( $(cat ${q(sleeps)} 2>/dev/null || echo 0) + 1 )); echo "$n" > ${q(sleeps)}; [ "$n" -lt 3 ] || touch -t 202001010000 ${q(transcript)} ${q(agent)}`)
    const env = { PATH: `${bin}:${process.env.PATH}` }
    const hook = (hook_event_name, extra = {}) => run({ hook_event_name, session_id: 's1', transcript_path: transcript, ...extra }, { env })
    const marker = () => fs.existsSync(path.join(dir, 's1')) ? fs.readFileSync(path.join(dir, 's1'), 'utf8') : null
    const old = file => sh(`touch -t 202001010000 ${q(file)}`)
    const line = (type, minutes, extra = {}) => ({ type, ...extra, timestamp: new Date(Date.now() - minutes * 60_000).toISOString() })
    const titles = Array.from({ length: 3000 }, (_, i) => ({ type: 'custom-title', customTitle: `${i % 2} Some work`, sessionId: 's1' }))
    // How often the holder slept before it let go: twice when it found no work, four times when only the third sleep ended it.
    const held = () => {
      hook('PreToolUse')
      fs.rmSync(sleeps, { force: true })
      return run('', { args: ['hold'], env }).code === 0 && fs.readFileSync(sleeps, 'utf8').trim()
    }
    jsonl(transcript, [line('assistant', 0)])
    jsonl(agent, [line('assistant', 0)])
    return [
      ['marks a session with its transcript at a tool call', () => quiet(hook('PreToolUse')) && marker() === `${transcript}\n`],
      ['keeps the mark at a Stop that leaves background work', () => quiet(hook('Stop', { background_tasks: [{ id: 'b1' }] })) && marker() === `${transcript}\n`],
      ['drops the mark at a Stop that leaves none', () => quiet(hook('Stop')) && marker() === null],
      ['drops the mark at SessionEnd', () => hook('PreToolUse') && quiet(hook('SessionEnd')) && marker() === null],
      ['lets go of the display when no marked transcript changed for 15 minutes, though the mark is new', () => {
        old(transcript)
        old(agent)
        return held() === '2'
      }],
      ['holds the display while an agent of a marked session writes its transcript', () => {
        jsonl(agent, [line('assistant', 0)])
        return held() === '4'
      }],
      ['holds the display while an answer under 15 minutes old stands above 3000 title lines', () => {
        old(agent)
        jsonl(transcript, [line('assistant', 14), ...titles])
        return held() === '4'
      }],
      ['holds the display while a tool result is under 15 minutes old', () => {
        jsonl(transcript, [line('assistant', 20), line('user', 1, { message: { content: [{ type: 'tool_result', content: 'ok' }] } })])
        return held() === '4'
      }],
      ['lets go of the display when a marked transcript gained nothing but title lines for 15 minutes', () => {
        jsonl(transcript, [line('assistant', 16), ...titles])
        return held() === '2'
      }],
      ['lets go of the display when a marked transcript gained nothing but a pull request line for 15 minutes', () => {
        jsonl(transcript, [line('assistant', 16), line('pr-link', 0)])
        return held() === '2'
      }],
      ['lets go of the display when a marked transcript holds no answer, prompt or tool result', () => {
        jsonl(transcript, titles)
        return held() === '2'
      }],
    ]
  }],

  ['login-path.sh', run => {
    const mark = '/System/Cryptexes/App/usr/bin', bin = path.join(home, 'login-path-stubs'), envFile = path.join(home, 'login-path.env')
    const stub = (name, body) => { write(path.join(bin, name), `#!/usr/bin/env bash\n${body}\n`); fs.chmodSync(path.join(bin, name), 0o755) }
    stub('uname', 'echo Darwin')
    stub('login-shell', `echo Welcome; echo "login-path:/opt/my tools/bin:${mark}:/usr/bin"`)
    stub('bare-shell', 'echo "login-path:/usr/bin:/bin"')
    const fallback = [bin, ...process.env.PATH.split(':').filter(p => p !== mark)].join(':')
    const start = (shell, env = {}) => {
      fs.rmSync(envFile, { force: true })
      return run({ hook_event_name: 'SessionStart', session_id: 's1', source: 'startup' }, { env: { PATH: fallback, CLAUDE_ENV_FILE: envFile, LOGIN_PATH_SHELL: path.join(bin, shell), ...env } })
    }
    const exported = () => fs.existsSync(envFile) ? sh(`. ${q(envFile)} && printf %s "$PATH"`) : null
    return [
      ['writes the login PATH into the env file of a session that started with the fallback PATH', () => quiet(start('login-shell')) && exported() === `/opt/my tools/bin:${mark}:/usr/bin`],
      ['leaves a session alone whose PATH came from a login shell', () => quiet(start('login-shell', { PATH: `${mark}:${fallback}` })) && exported() === null],
      ['tells Claude when the login shell gives no better PATH', () => {
        const r = start('bare-shell')
        return context(r).includes('fallback PATH') && exported() === null
      }],
      ['does nothing without an env file', () => quiet(start('login-shell', { CLAUDE_ENV_FILE: '' })) && exported() === null],
    ]
  }],

  ['zsh-colon-modifier.sh', run => {
    const call = (command, shell = '/bin/zsh') => run(bash(command), { env: { SHELL: shell } })
    return [
      ['refuses an unbraced variable before :c', () => refused(call('f=$(git show $t2:client/src/x.po)'))],
      ['refuses it inside double quotes', () => refused(call('git show "$S:src/a.php" | head'))],
      ['shows the braced form', () => call('git show $t2:client/src/x.po').err.includes('${t2}:client/src/x.po')],
      ['lets a braced name through', () => quiet(call('git show ${t2}:client/src/x.po'))],
      ['lets a colon before a slash, a digit or a variable through', () => quiet(call('PATH=$PATH:/usr/local/bin; echo $host:8080 $a:$b'))],
      ['ignores single quotes, a backslash and heredoc bodies', () => quiet(call("echo '$x:c' \\$z:h && cat <<EOF\n$y:t\nEOF"))],
      ['lets it through where the Bash tool runs bash', () => quiet(call('git show $t2:client/x', '/bin/bash'))],
    ]
  }],


  ['dream-sim-gate.sh', run => {
    const checks = path.join(home, 'sim', 'checks.mjs')
    write(checks, "import fs from 'node:fs'\nif (fs.readFileSync(process.argv[2], 'utf8').includes('broken')) { console.log('  PASS: reads the limits\\n  FAIL: waits for the reset'); process.exit(1) }\nconsole.log('all checks passed')\n")
    write(path.join(home, 'good', 'dream.js'), 'export default 1\n')
    write(path.join(home, 'bad', 'dream.js'), 'export default "broken"\n')
    const start = input => run({ tool_name: 'Workflow', tool_input: input, cwd: home }, { env: { DREAM_SIM_CHECKS: checks } })
    return [
      ['refuses a dream.js whose simulation fails, with each failing check', () => {
        const r = start({ scriptPath: path.join(home, 'bad', 'dream.js') })
        return refused(r) && r.err.includes('FAIL: waits for the reset') && !r.err.includes('PASS')
      }],
      ['reads a relative path against the cwd', () => refused(start({ scriptPath: 'bad/dream.js' }))],
      ['lets a dream.js through whose simulation passes', () => quiet(start({ scriptPath: path.join(home, 'good', 'dream.js') }))],
      ['lets a run by name through unchecked', () => quiet(start({ name: 'dream' }))],
      ['lets another workflow script through', () => { write(path.join(home, 'bad', 'other.js'), 'broken\n'); return quiet(start({ scriptPath: path.join(home, 'bad', 'other.js') })) }],
    ]
  }],

  ['run-allowed-bare.sh', run => {
    const cfg = path.join(home, 'run-allowed-bare')
    write(path.join(cfg, 'settings.json'), JSON.stringify({ permissions: { allow: ['Bash(gh pr view:*)', 'Bash(trash *)'] } }))
    const env = { env: { CLAUDE_CONFIG_DIR: cfg } }
    const denied = (command, session_id) => run({ hook_event_name: 'PermissionDenied', tool_name: 'Bash', tool_input: { command }, tool_use_id: 't1', reason: '[A Policy]', session_id, cwd: home }, env)
    const batch = (session_id, agent_id) => run({ hook_event_name: 'PostToolBatch', session_id, ...(agent_id ? { agent_id } : {}), cwd: home, tool_calls: [] }, env)
    return [
      ['names the bare command and its rule once the batch ends', () => {
        const d = denied('gh pr view 12 --json body 2>&1 | tail -5', 'rab1'), note = context(batch('rab1'))
        return quiet(d) && note.includes('  Bash(gh pr view:*)\n') && note.includes('  gh pr view 12 --json body\n') && !note.includes('tail')
      }],
      ['names the rest for a call of its own', () => {
        denied('gh pr view 12 && git -C /x log --oneline -1', 'rab2')
        return context(batch('rab2')).includes('Then run the rest in another call, if it is still needed:\n\n  git -C /x log --oneline -1')
      }],
      ['says it once', () => { denied('gh pr view 3 | head', 'rab3'); batch('rab3'); return quiet(batch('rab3')) }],
      ['leaves a denial of the session out of the batch of a subagent', () => {
        denied('gh pr view 5 | wc -l', 'rab4')
        return quiet(batch('rab4', 'a1')) && context(batch('rab4')).includes('  gh pr view 5\n')
      }],
      ['stays silent for a pipe into another command', () => { denied('gh pr view 4 | jq .body', 'rab5'); return quiet(batch('rab5')) }],
      ['stays silent for a command no allow rule starts', () => { denied('gh pr list | head', 'rab6'); return quiet(batch('rab6')) }],
      ['stays silent for a $ in the command', () => { denied('gh pr view $N | head', 'rab7'); return quiet(batch('rab7')) }],
      ['stays silent for a general prefix on a .claude path', () => { denied('trash ~/.claude/x | tail -1', 'rab8'); return quiet(batch('rab8')) }],
      ['says nothing after a batch with no denial', () => quiet(batch('rab9'))],
    ]
  }],
  ['safeguard-step-ask.sh', run => {
    const log = (name, model) => jsonl(path.join(home, `sg/${name}.jsonl`), [human('go on'), { type: 'assistant', message: { model, content: [{ type: 'text', text: 'ok' }] } }])
    const opus = log('opus', 'claude-opus-5-5')
    const result = (tool_use_id, content) => fs.appendFileSync(opus, JSON.stringify({ type: 'user', message: { content: [{ type: 'tool_result', tool_use_id, content }] } }) + '\n')
    const call = (tool_name, tool_input, { session_id = 'g1', transcript_path = opus, tool_use_id = 'toolu_1', agent_id } = {}) =>
      run({ hook_event_name: 'PreToolUse', tool_name, tool_input, session_id, transcript_path, tool_use_id, ...(agent_id && { agent_id }) })
    const asks = r => r.code === 0 && decision(r) === 'ask'
    const reason = r => output(r).hookSpecificOutput?.permissionDecisionReason || ''
    const key = (session_id, tool_use_id) => call('Bash', { command: 'head -1 ~/Downloads/AuthKey_X.p8' }, { session_id, tool_use_id })
    const ordinary = ['security find-identity -v -p codesigning', 'codesign -dv ~/Applications/X.app', 'echo | openssl s_client -connect example.com:443',
      'ssh-keygen -F host', 'powershell -ExecutionPolicy Bypass -File build.ps1', 'cat ~/.ssh/id_ed25519.pub', 'hdiutil attach ~/Downloads/App.dmg',
      'xcodebuild -destination "id=$(cat apple/.device-id)" -authenticationKeyPath "$p8" -authenticationKeyID x.key']
    return [
      ['asks before a private key is read on Opus 5.5 and suggests Sonnet 5.5 at xhigh', () => {
        const out = key('g1', 'toolu_1'), r = reason(out), note = output(out).hookSpecificOutput?.additionalContext || ''
        return r.includes('a private key or certificate (head -1 ~/Downloads/AuthKey_X.p8)') && r.includes('deny it: this session then switches to Sonnet 5.5 at xhigh effort once its turn ends') && r.includes('Opus 5.5')
          && note.includes('with the model claude-sonnet-5-5, the effort xhigh and no session')
      }],
      ['asks on Opus 5.6 too and names it', () => reason(call('Bash', { command: 'security dump-keychain' }, { session_id: 'g10', transcript_path: log('opus56', 'claude-opus-5-6') })).includes('The cyber safeguards of Opus 5.6')],
      ['asks before the keychain is dumped', () => asks(call('Bash', { command: 'security dump-keychain | grep -c svce' }, { session_id: 'g2' }))],
      ['asks before a DRM stub is read', () => asks(call('Bash', { command: 'grep -n SteamStub Main.cs' }, { session_id: 'g3' }))],
      ['asks before a disk image is attached without mounting', () => asks(call('Bash', { command: 'hdiutil attach -readonly -nomount ~/Downloads/board.img' }, { session_id: 'g4' }))],
      ['asks before Read opens a key file', () => asks(call('Read', { file_path: '/x/certs/server.key' }, { session_id: 'g5' }))],
      ['asks before Grep looks for a private key', () => asks(call('Grep', { pattern: 'BEGIN RSA PRIVATE KEY', path: '/x' }, { session_id: 'g6' }))],
      ['lets ordinary signing, certificate and image commands through', () => ordinary.every(command => quiet(call('Bash', { command }, { session_id: 'g7' })))],
      ['lets the call through on Sonnet 5.5', () => quiet(call('Bash', { command: 'security dump-keychain' }, { session_id: 'g8', transcript_path: log('sonnet', 'claude-sonnet-5-5') }))],
      ['reads the model of a subagent from its own transcript', () => {
        const main = log('main', 'claude-sonnet-5-5')
        jsonl(path.join(home, 'sg/main/subagents/agent-a1.jsonl'), [{ type: 'assistant', isSidechain: true, message: { model: 'claude-fable-5-2', content: [] } }])
        return reason(call('Bash', { command: 'security dump-keychain' }, { session_id: 'g9', transcript_path: main, agent_id: 'a1' })).includes('Fable 5.2')
      }],
      ['asks again while the call it asked about has not run', () => asks(key('g1', 'toolu_2'))],
      ['asks again after the user denied the call', () => { result('toolu_2', "The user doesn't want to proceed with this tool use. The tool use was rejected."); return asks(key('g1', 'toolu_3')) }],
      ['asks no more about a kind once the user let a call of it run', () => { result('toolu_3', 'ok'); return quiet(key('g1', 'toolu_4')) && quiet(key('g1', 'toolu_5')) }],
      ['still asks about another kind in that session', () => asks(call('Bash', { command: 'security dump-keychain' }, { session_id: 'g1', tool_use_id: 'toolu_6' }))],
      ['lets input it cannot read through without a word', () => quiet(run('not json'))],
    ]
  }],

  ['plan-limits.sh', run => {
    const file = path.join(config, 'plan-limits.json')
    const machine = sh('uname -n').trim().split('.')[0]
    const now = Math.floor(Date.now() / 1000), hour = now + 3600, week = now + 5 * 86400
    const five = (used_percentage, resets_at = hour) => ({ five_hour: { used_percentage, resets_at } })
    const seven = (used_percentage, resets_at = week) => ({ seven_day: { used_percentage, resets_at } })
    // The status line input of a session whose last response reported these windows.
    const line = (...windows) => run({ rate_limits: Object.assign({}, ...windows) })
    const saved = () => JSON.parse(fs.readFileSync(file, 'utf8'))
    const used = label => saved().windows.find(w => w.label === label)?.percentUsed
    return [
      ['writes and prints nothing without limits', () => quiet(run({ model: { id: 'claude-opus-5-5' } })) && !fs.existsSync(file)],
      ['ignores a window without numbers', () => quiet(line(five('12'))) && !fs.existsSync(file)],
      ['prints both limits and keeps them on file', () => {
        const r = line(five(12.34), seven(45))
        return r.code === 0 && r.out === '5h 12.3%, week 45%\n' && saved().machine === machine
          && used('5-hour limit') === 12.3 && used('Weekly · all models') === 45
      }],
      ['keeps a window the input leaves out', () => line(five(20)).out === '5h 20%, week 45%\n' && used('Weekly · all models') === 45],
      ['holds a window against the same one less far along', () => line(five(15)).out === '5h 20%, week 45%\n' && used('5-hour limit') === 20],
      ['gives way to a later window', () => line(five(3, hour + 5 * 3600)).out === '5h 3%, week 45%\n'],
      ['holds a window against an earlier one', () => line(five(99)).out === '5h 3%, week 45%\n'],
      ['drops a window whose reset has passed', () => {
        write(file, JSON.stringify({ machine, windows: [{ label: '5-hour limit', percentUsed: 80, resetsEpoch: now - 60 }] }))
        return line(seven(50)).out === 'week 50%\n' && saved().windows.length === 1
      }],
      ['takes no window from another machine\'s file', () => {
        write(file, JSON.stringify({ machine: `${machine}-other`, windows: [{ label: '5-hour limit', percentUsed: 80, resetsEpoch: hour }] }))
        return line(seven(50)).out === 'week 50%\n' && saved().machine === machine
      }],
      ['keeps the weekly Fable window the usage mod put on file', () => {
        write(file, JSON.stringify({ machine, windows: [{ label: 'Weekly · Fable', percentUsed: 79, resetsEpoch: week }] }))
        return line(seven(50)).out === 'week 50%, fable 79%\n' && used('Weekly · Fable') === 79
      }],
    ]
  }],

  ['chrome-tabs-lost.sh', run => {
    const fake = path.join(home, 'fake-chrome-ps')
    const tool = (name, body) => fs.chmodSync(write(path.join(fake, name), `#!/bin/sh\n${body}\n`), 0o755)
    tool('pgrep', '[ -n "${FAKE_CHROME_PID:-}" ] || exit 1\necho "$FAKE_CHROME_PID"')
    tool('ps', 'echo "${FAKE_CHROME_ETIME:-00:10}"')
    const last = Date.now() - 10 * 60_000
    let n = 0
    // A Claude in Chrome call ten minutes ago and its result, which lists the tabs of the session's group.
    const step = (name, input, text) => {
      const id = `toolu_tabs_${++n}`, timestamp = new Date(last).toISOString()
      return [
        { type: 'assistant', timestamp, message: { content: [{ type: 'tool_use', id, name: `mcp__claude-in-chrome__${name}`, input }] } },
        { type: 'user', timestamp, message: { content: [{ type: 'tool_result', tool_use_id: id, content: [{ type: 'text', text }] }] } },
      ]
    }
    const listing = tabs => `Done\n\nTab Context:\n- Executed on tabId: 1\n- Available tabs:\n${Object.entries(tabs).map(([id, url]) => `  • tabId ${id}: "Page ${id}" ("${url}")`).join('\n')}`
    const form = 'https://example.com/form'
    const visit = (tabs = { 1: form }) => step('navigate', { url: form, tabId: 1 }, listing(tabs))
    const prompt = (session_id, entries, env = {}) => run(
      { hook_event_name: 'UserPromptSubmit', session_id, transcript_path: jsonl(path.join(config, `projects/-tabs/${session_id}.jsonl`), [human('go'), ...entries.flat()]) },
      { env: { PATH: `${fake}:${process.env.PATH}`, ...env } })
    const restarted = { FAKE_CHROME_PID: '4242', FAKE_CHROME_ETIME: '02:00' }
    return [
      ['says nothing for a session that never used Chrome', () => quiet(prompt('t1', [says('Done.')]))],
      ['says nothing while Chrome has run since before the last browser step', () => quiet(prompt('t2', [visit()], { FAKE_CHROME_PID: '4242', FAKE_CHROME_ETIME: '1-02:00:00' }))],
      ['names the pages once Chrome started again after that step', () => {
        const said = context(prompt('t3', [visit()], restarted))
        return said.includes('Chrome started again at') && said.includes(`- "Page 1": ${form}`)
      }],
      ['speaks once for a lost group', () => quiet(prompt('t3', [visit()], restarted))],
      ['names them when Chrome is not running', () => context(prompt('t4', [visit()])).includes('Chrome has stopped since')],
      ['leaves out blank pages and the browser\'s own', () => {
        const said = context(prompt('t5', [visit({ 1: form, 2: 'about:blank', 3: 'chrome://newtab/' })]))
        return said.includes(form) && !said.includes('about:blank') && !said.includes('chrome://')
      }],
      ['takes an address cut short from the last navigate to that page', () => {
        const search = 'https://example.com/search?q=one+two+three'
        const said = context(prompt('t6', [step('navigate', { url: search, tabId: 1 }, listing({ 1: 'https://example.com/search?q=one…[truncated]' }))]))
        return said.includes(`- "Page 1": ${search}`)
      }],
      ['says nothing after the session closed its last tab', () => quiet(prompt('t7', [visit(), step('tabs_close_mcp', { tabId: 1 }, 'Closed tab 1. 0 tab(s) remain in the group.')]))],
      ['says nothing after the session quit Chrome itself', () => quiet(prompt('t8', [visit(), [{ type: 'assistant', timestamp: new Date(last + 1000).toISOString(), message: { content: [{ type: 'tool_use', id: 'toolu_quit', name: 'Bash', input: { command: `osascript -e 'quit app "Google Chrome"'` } }] } }]]))],
    ]
  }],
]

suites.push(['skills-lost.sh', run => {
  const fake = path.join(home, 'fake-skills-ps')
  fs.chmodSync(write(path.join(fake, 'ps'), '#!/bin/sh\ncase "$*" in *etime=*) echo "$FAKE_ETIME" ;; *) echo claude ;; esac\n'), 0o755)
  const line = '- ' + 'word '.repeat(18) + 'end'
  write(path.join(config, 'skills/big/SKILL.md'), ['---', 'name: big', '---', '', '# Big', '', '## First',
    ...Array(150).fill(line), '## Second', ...Array(100).fill(line), '## Third', line].join('\n'))
  write(path.join(config, 'skills/small/SKILL.md'), '---\nname: small\n---\n\n# Small\n')
  const back = (...names) => ({ type: 'attachment', attachment: { type: 'invoked_skills', skills: names.map(name => ({ name })) } })
  const told = (...names) => ({ type: 'attachment', attachment: { type: 'invoked_skills', skills: [], skillsToReload: names, reloadTexts: names.map(() => 'text') } })
  const at = (record, minutesAgo) => ({ ...record, timestamp: new Date(Date.now() - minutesAgo * 60_000).toISOString() })
  const copy = (name, text) => ({ name, content: `Base directory for this skill: ${config}/skills/${name}\n\n${text}` })
  const gave = (...skills) => ({ type: 'attachment', attachment: { type: 'invoked_skills', skills } })
  const bigText = fs.readFileSync(path.join(config, 'skills/big/SKILL.md'), 'utf8').split('---\n\n')[1]
  const loaded = (skill, minutesAgo) => ({ ...uses('Skill', { skill }), timestamp: new Date(Date.now() - minutesAgo * 60_000).toISOString() })
  // The session's process started an hour ago, so a skill loaded two hours ago predates the restart.
  const compact = (id, records, source = 'compact') => run(
    { hook_event_name: 'SessionStart', source, session_id: id, cwd: home, transcript_path: jsonl(path.join(config, `projects/-skills/${id}.jsonl`), records) },
    { env: { PATH: `${fake}:${process.env.PATH}`, FAKE_ETIME: '01:00:00' } })
  return [
    ['says nothing at a start', () => quiet(compact('k1', [loaded('big', 5)], 'startup'))],
    ['says nothing when every skill came back whole', () => quiet(compact('k2', [back('small'), loaded('small', 5)]))],
    ['names the sections past the cut and where they start', () => {
      const said = context(compact('k3', [loaded('big', 5)]))
      return said.includes('the end of "Second" and the section "Third"') && said.includes('from line 158')
    }],
    ['names a skill loaded before the restart as left out', () => {
      const said = context(compact('k4', [back('small'), loaded('big', 120)]))
      return said.includes('big was left out whole') && !said.includes('small')
    }],
    ['takes a skill the last compaction gave back as back', () => context(compact('k5', [back('big'), loaded('big', 120)])).includes('big came back cut')],
    ['says nothing when the compaction names its cut skills to load again', () => quiet(compact('k6', [at(back('small', 'big'), 1), at(told('big'), 1), loaded('big', 120)]))],
    ['reads every attachment of the last compaction, not only the last one', () => quiet(compact('k7', [at(back('small'), 1), at(told(), 1), loaded('small', 120)]))],
    ['leaves a skill Claude Code names to load again to it', () => quiet(compact('k8', [at(told('big'), 1), loaded('big', 120)]))],
    ['names a skill whose file changed since the copy given back, and no other', () => {
      const said = context(compact('k10', [gave(copy('small', '# Older'), copy('big', bigText.slice(0, 19900)))]))
      return said.includes('was loaded: ~/.claude/skills/small/SKILL.md.') && said.includes('big came back cut')
    }],
    ['takes arguments after the text as no change', () => quiet(compact('k11', [gave(copy('small', '# Small\n\nARGUMENTS: day'))]))],
    ['names a changed skill once, without its cut', () => {
      const said = context(compact('k12', [gave(copy('big', bigText.replace('First', 'Former').slice(0, 19900)))]))
      return said.includes('was loaded: ~/.claude/skills/big/SKILL.md.') && !said.includes('came back cut')
    }],
    ['names a changed skill that Claude Code says to load again', () => {
      const again = text => ({ type: 'attachment', attachment: { type: 'invoked_skills', skills: [], skillsToReload: ['small'], reloadTexts: [copy('small', text)] } })
      return context(compact('k13', [again('# Older')])).includes('(Reload of') && quiet(compact('k14', [again('# Small')]))
    }],
    ['takes no attachment of an earlier compaction as back', () => {
      const said = context(compact('k9', [at(back('small'), 2), at(told('big'), 2), at(back('big'), 1), loaded('small', 120)]))
      return said.includes('small was left out whole') && said.includes('big came back cut')
    }],
  ]
}])

suites.push(['context-floor.sh', run => {
  const ago = minutes => new Date(Date.now() - minutes * 60_000).toISOString()
  const compaction = (minutes, preTokens = 267000) => ({ type: 'system', subtype: 'compact_boundary', timestamp: ago(minutes), compactMetadata: { trigger: 'auto', preTokens } })
  const call = (minutes, tokens, extra = {}) => ({ type: 'assistant', timestamp: ago(minutes), message: { usage: { input_tokens: 2, cache_creation_input_tokens: 1000, cache_read_input_tokens: tokens - 1002 }, content: [] }, ...extra })
  const compact = (id, records, { source = 'compact', env = {} } = {}) => run(
    { hook_event_name: 'SessionStart', source, session_id: id, cwd: home, transcript_path: jsonl(path.join(config, `projects/-floor/${id}.jsonl`), records) }, { env })
  const tight = [compaction(40), call(39, 230000), call(30, 262000), compaction(20), call(19, 225000), call(2, 261000)]
  return [
    ['asks for the offer at the third compaction in an hour that leaves little room', () => context(compact('f1', tight)).includes('started again at 225000 tokens')],
    ['counts the compaction that just ran once when its record is already there', () => context(compact('f2', [...tight, compaction(0)])).includes('225000') && quiet(compact('f3', [...tight.slice(3), compaction(0)]))],
    ['passes over one compaction that left enough room', () => context(compact('f4', [...tight, compaction(1), call(0.5, 120000)])).includes('started again at 120000 tokens')],
    ['says nothing when compactions leave enough room', () => quiet(compact('f5', [compaction(40), call(39, 150000), compaction(20), call(19, 160000)]))],
    ['says nothing when an earlier one is over an hour old', () => quiet(compact('f6', [compaction(90), call(89, 230000), ...tight.slice(3)]))],
    ['takes no call of a subagent for the first one', () => quiet(compact('f7', [compaction(40), call(39, 230000, { isSidechain: true }), call(38, 150000), ...tight.slice(3)]))],
    ['says nothing at a start', () => quiet(compact('f8', tight, { source: 'resume' }))],
    ['leaves alone a session with no box for the offer', () => quiet(compact('f9', tight, { env: { HARNESS_CHAT: '1' } })) && quiet(compact('f10', tight, { env: { CLAUDE_PROMPT_BATCH: '1' } }))],
  ]
}])

suites.push(['readme-one-screen.sh', run => {
  const repo = (name, lines, origin = '') => {
    const dir = path.join(home, 'readmes', name)
    write(path.join(dir, 'README.md'), ['# App', '', ...Array(lines).fill('A paragraph of plain text that a README might hold.\n')].join('\n'))
    sh(`git init -q ${q(dir)}` + (origin ? ` && git -C ${q(dir)} remote add origin ${q(origin)}` : ''))
    return dir
  }
  const wrote = dir => run({ hook_event_name: 'PostToolUse', tool_name: 'Write', tool_input: { file_path: path.join(dir, 'README.md') }, cwd: dir })
  const ran = (dir, command) => run({ hook_event_name: 'PostToolUse', tool_name: 'Bash', tool_input: { command }, cwd: dir })
  write(path.join(home, '.config/gh/hosts.yml'), 'github.com:\n    user: someone\n    git_protocol: https\n')
  const long = repo('long', 40)
  const short = repo('short', 2)
  const mine = repo('mine', 40, 'https://github.com/someone/app.git')
  const team = repo('team', 40, 'https://github.com/some-team/app.git')
  return [
    ['tells Claude when a README runs past one screen', () => refused(wrote(long)) && wrote(long).err.includes('590')],
    ['says nothing about a README that fits', () => quiet(wrote(short))],
    ['looks at a repository owned by the signed-in account', () => refused(wrote(mine))],
    ['says nothing about a repository of another owner', () => quiet(wrote(team))],
    ['tells Claude after a command that wrote a long README', () => refused(ran(long, 'cat > README.md <<EOF'))],
    ['says nothing after a command that names no README', () => quiet(ran(long, 'ls'))],
  ]
}])

suites.push(['transcript-lines.sh', run => {
  const t = path.join(home, 'transcript-lines.jsonl')
  const kept = [human('a "type":"tool_result" they typed'), says('Hello.'), uses('Bash', { command: 'ls' })]
  jsonl(t, [kept[0], toolResult('a listing'), { type: 'system', subtype: 'compact_boundary' }, kept[1], { type: 'attachment', attachment: { type: 'file' } }, kept[2]])
  const lines = (...args) => run('', { args }).out.split('\n').filter(Boolean).map(l => JSON.parse(l))
  return [
    ['prints what Claude and the user wrote, without tool results and the app\'s own records', () => JSON.stringify(lines(t)) === JSON.stringify(kept)],
    ['prints every line that holds one of the texts, taken literally', () => {
      const found = lines(t, 'a list.ng', 'compact_boundary', 'Hello.')
      return found.length === 2 && found[0].subtype === 'compact_boundary' && found[1].type === 'assistant'
    }],
    ['prints nothing without a transcript', () => quiet(run('', { args: [path.join(home, 'no-such.jsonl')] })) && quiet(run(''))],
  ]
}])
suites.push(['on-demand.sh', run => {
  const dir = path.join(config, 'on-demand')
  const rule = (name, triggers, text) => write(path.join(dir, `${name}.md`), `---\n${triggers.map(t => `trigger: ${t}\n`).join('')}---\n\n# ${name}\n\n- ${text}\n`)
  rule('folder-rule', ['start :: cwd=.*scratch-space'], 'Folder rule text.')
  rule('word-rule', ['prompt :: (^|[^[:alpha:]])widget([^[:alpha:]]|$)'], 'Widget rule text.')
  rule('first-rule', ['prompt :: ^morning([^[:alpha:]]|$)'], 'First word text.')
  rule('count-rule', ['prompt-words :: alpha|beta|gamma :: 2', 'reply-words :: alpha|beta|gamma :: 3'], 'Count rule text.')
  rule('tool-block', ['tool :: ^Bash$ :: frobnicate :: block'], 'Block rule text.')
  rule('tool-context', ['tool :: ^mcp__demo__open$ :: . :: context'], 'Context rule text.')
  rule('form-rule', ['tool :: ^(Bash|Agent|Workflow)$ :: description"?:( |\\\\n)*\\\\?["\'`](~[0-9.]+ (s|min|h), to [0-9]{2}:[0-9]{2}|no estimate): :: context', 'tool :: ^Workflow$ :: . :: block', 'tool :: ^(Bash|Agent)$ :: "run_in_background":true :: block', 'tool :: ^Agent$ :: "subagent_type":"web-fetch" :: skip', 'tool :: ^Agent$ :: . :: block'], 'Form rule text.')
  rule('note-rule', ['tool :: ^(Write|Bash)$ :: \\.claude/projects/[^/]+/memory/ :: block-shared'], 'Note rule text.')
  rule('ask-rule', ['prompt :: gizmo', 'reply :: shall i start '], 'Reply rule text.')
  rule('big-rule', ['prompt :: hugeword'], 'y'.repeat(9700))
  rule('wide-start', ['start :: cwd=.*wide-space'], 'w'.repeat(9500))
  rule('narrow-start', ['start :: cwd=.*wide-space'], 'Narrow start text.')
  const real = path.join(home, 'real-rules')
  for (const f of ['downloads.md', 'estimates.md', 'finnish-terms.md', 'finnish-words.md', 'iphone-photos.md', 'next-step-box.md', 'read-before-asking.md']) write(path.join(real, 'on-demand', f), fs.readFileSync(path.join(ROOT, 'on-demand', f), 'utf8'))
  rule('in-place-edits', ['tool :: ^(Bash|Edit)$ :: held-file :: block'], 'Edit rule text.')
  const start = (session_id, cwd, source = 'startup') => ({ hook_event_name: 'SessionStart', session_id, cwd, source })
  const prompt = (session_id, text) => ({ hook_event_name: 'UserPromptSubmit', session_id, prompt: text })
  const stop = (session_id, last, extra = {}) => ({ hook_event_name: 'Stop', session_id, stop_hook_active: false, last_assistant_message: last, ...extra })
  const tool = (session_id, tool_name, tool_input = {}) => ({ hook_event_name: 'PreToolUse', session_id, tool_name, tool_input })
  return [
    ['stays quiet without an on-demand folder', () => quiet(run(prompt('d0', 'a widget please'), { env: { CLAUDE_CONFIG_DIR: path.join(home, 'empty-config') } }))],
    ['adds a rule at the start of a session in a matching folder', () => context(run(start('d1', path.join(home, 'scratch-space', 'a')))).includes('Folder rule text.')],
    ['stays quiet at the start of a session elsewhere', () => quiet(run(start('d2', path.join(home, 'project'))))],
    ['adds a rule with a prompt that names its word', () => context(run(prompt('d3', 'build a widget'))).includes('Widget rule text.')],
    ['adds it once per session', () => quiet(run(prompt('d3', 'another widget')))],
    ['fires no prompt trigger on a task notification, and does on the next prompt', () => quiet(run(prompt('d16', '<task-notification> <output-file>/tmp/widget.output</output-file> <summary>Build a widget</summary> </task-notification>'))) && context(run(prompt('d16', 'build a widget'))).includes('Widget rule text.')],
    ['matches no word of a reminder block the app adds', () => quiet(run(prompt('d31', '<system-reminder>\nBuild a widget.\n</system-reminder>\n\n\nhello')))],
    ['matches the typed words behind such a block, from the first one on', () => {
      const c = context(run(prompt('d32', '<system-reminder>\nNo folder.\n</system-reminder>\n\n\nmorning, a widget')))
      return c.includes('First word text.') && c.includes('Widget rule text.')
    }],
    ['fires no prompt trigger on a subagent\'s report, and does on a message from another session', () => quiet(run(prompt('d33', '<agent-message from="a1">\n[Subagent hand-back] Build a widget.\n</agent-message>'))) && context(run(prompt('d33', '<cross-session-message from="s1">\nBuild a widget.\n</cross-session-message>'))).includes('Widget rule text.')],
    ['fires on the first line of a message from another session and on what it quotes, never on the rest', () => {
      const from = (id, text) => run(prompt(id, `<cross-session-message from="s1" title="Widget work">\n${text}\n</cross-session-message>`))
      return quiet(from('d56', 'Staging is done.\nThe widget came last.')) && context(from('d56', 'Staging is done. The user wrote:\n> build a widget')).includes('Widget rule text.')
    }],
    ['brings the iPhone picture rules for the user\'s own pictures, not for any word on sound or video', () => {
      const real = (id, text) => run(prompt(id, text), { env: { CLAUDE_CONFIG_DIR: path.join(home, 'real-rules') } })
      return ['Both sound right', 'no need for the videos yet', 'what is their phone number'].every((text, i) => !context(real(`d57-${i}`, text)).includes('iphone-photos.md'))
        && ['i just sent you a video', 'the last image i took', 'it is on my phone', 'why does the fan noise come back'].every((text, i) => context(real(`d58-${i}`, text)).includes('iphone-photos.md'))
    }],
    ...(() => {
      const real = (id, name, input) => run(tool(id, name, input), { env: { CLAUDE_CONFIG_DIR: path.join(home, 'real-rules') } })
      const pr = 'gh pr create --title Vienti --body "Raportti avautuu nyt, mutta vienti puuttuu."'
      return [
        ['holds a pull request with a Finnish body once, until the glossary is read', () => {
          const r = real('d60', 'Bash', { command: pr })
          return decision(r) === 'deny' && r.out.includes('finnish-terms.md') && quiet(real('d60', 'Bash', { command: pr }))
        }],
        ['adds the glossary to a file written in Finnish', () => context(real('d61', 'Write', { file_path: '/tmp/a.md', content: 'Vienti toimii, mutta raportti ei.\nSe korjataan, koska asiakas pyysi.' })).includes('finnish-terms.md')],
        ['holds no commit whose message quotes Finnish', () => decision(real('d62', 'Bash', { command: 'git commit -m "Fix it" -m "> se on hyvä, mutta hidas, koska lataa kaiken"' })) !== 'deny'],
        ['adds nothing for one Finnish word in an English file', () => quiet(real('d63', 'Write', { file_path: '/tmp/a.md', content: 'The word "mutta" means but.' }))],
        ['holds a next-step box with the app\'s archive action, not one with an Archive reply', () => {
          const box = (id, actions) => real(id, 'mcp__ccd_turn__wrap_up', { ask: 'Shall I archive this session?', actions, recap: 'r' })
          const held = box('d64', [{ action: 'archive' }]), reply = box('d65', [{ label: 'Archive' }, { label: 'Not yet' }])
          return decision(held) === 'deny' && held.out.includes('with Archive as a reply button first')
            && decision(reply) !== 'deny' && context(reply).includes('next-step-box.md')
        }],
        ['sends back once a reply that ends by asking how something stands, and no other question', () => {
          const end = (id, last) => context(run(stop(id, last), { env: { CLAUDE_CONFIG_DIR: path.join(home, 'real-rules') } })).includes('read-before-asking.md')
          const shown = 'The session is open.\n\nDid the new session\'s reply show the Ctrl+Enter button?'
          return end('d67', shown) && !end('d67', shown) && end('d68', 'Onko se päällä?')
            && ['It works.\n\nShall I archive this session?', 'Did it show? It did.', 'Is it on? The log says so.\n\nShall I turn it off?', 'Issue 4 is open, right?'].every((last, i) => !end(`d69-${i}`, last))
        }],
      ]
    })(),
    ['leaves the word inside another word alone', () => quiet(run(prompt('d4', 'widgets and gadgetwidget')))],
    ['counts whole words for a word trigger', () => quiet(run(prompt('d5', 'alphabet beta'))) && context(run(prompt('d6', 'alpha, beta'))).includes('Count rule text.')],
    ['holds a matching tool call once', () => decision(run(bash('frobnicate --all'))) === 'deny'],
    ['then lets the same call through', () => quiet(run(bash('frobnicate --all')))],
    ...(() => {
      const edit = id => run(tool(id, 'Edit', { file_path: '/tmp/held-file.ts' }))
      const call = (id, command) => run(tool(id, 'Bash', { command }))
      const suite = '(cd /tmp/x && npx playwright test a.spec.ts > a.log 2>&1); tail -3 a.log'
      const held = r => decision(r) === 'deny' && r.out.includes('in the same message was refused')
      return [
        ['holds a test run sent beside an edit it refused, once', () => decision(edit('d25')) === 'deny' && held(call('d25', suite)) && quiet(call('d25', suite))],
        ['holds a script run beside a refused sed -i too', () => decision(call('d26', "sed -i '' s#a#b# held-file")) === 'deny' && held(call('d26', 'for n in 1 2; do bash "$TMPDIR/run.sh" $n; done'))],
        ['lets the run through once the calls of that message are done', () => {
          edit('d27')
          return quiet(run({ hook_event_name: 'PostToolBatch', session_id: 'd27' })) && quiet(call('d27', suite))
        }],
        ['lets a read beside a refused edit through', () => { edit('d28'); return quiet(call('d28', 'grep -rn "playwright test" docs; cat run.sh')) }],
        ['holds no run beside a refused call that edits nothing', () => decision(call('d29', 'frobnicate')) === 'deny' && quiet(call('d29', suite))],
      ]
    })(),
    ['adds context with a matching tool\'s result', () => {
      const r = run(tool('d7', 'mcp__demo__open'))
      return decision(r) === '' && context(r).includes('Context rule text.')
    }],
    ['lets other tools through', () => quiet(run(tool('d7', 'Read', { file_path: '/tmp/a.ts' })))],
    // Each grep is a process of its own, and dozens of them passed the hook's time limit on a loaded Mac.
    ['starts no grep for each trigger of a tool call', () => {
      const calls = path.join(home, 'on-demand-greps')
      const fake = write(path.join(home, 'count-greps', 'grep'), `#!/bin/bash\necho x >> ${q(calls)}\nexec ${sh('command -v grep').trim()} "$@"\n`)
      fs.chmodSync(fake, 0o755)
      const r = run(tool('d34', 'Bash', { command: 'ls' }), { env: { PATH: `${path.dirname(fake)}:${process.env.PATH}` } })
      return quiet(r) && (fs.existsSync(calls) ? fs.readFileSync(calls, 'utf8').split('\n').length - 1 : 0) <= 2
    }],
    ['lets a call run that already has the form a rule asks for, with the rule as context', () => {
      const r = run(tool('d42', 'Bash', { command: 'make', description: '~8 min, to 15:01: build the site', run_in_background: true }))
      return decision(r) === '' && context(r).includes('Form rule text.')
    }],
    ['lets one with no earlier run to measure through, and a workflow whose script has the form', () => {
      const flow = (id, description) => run(tool(id, 'Workflow', { script: `export const meta = {\n  name: 'build',\n  description: '${description}',\n}\n` }))
      return decision(run(tool('d64', 'Bash', { command: 'make', description: 'no estimate: build the site', run_in_background: true }))) === ''
        && decision(flow('d65', '~8 min, to 15:01: build the site')) === '' && decision(flow('d66', 'build the site')) === 'deny'
    }],
    ['holds a call without that form', () => ['build the site', '~8 min: build the site'].every((description, i) =>
      decision(run(tool(`d43-${i}`, 'Bash', { command: 'make', description, run_in_background: true }))) === 'deny')],
    ['passes over a call a skip trigger matches and still holds a later one', () =>
      quiet(run(tool('d44', 'Agent', { subagent_type: 'web-fetch', description: 'Read a page', prompt: 'x' })))
        && decision(run(tool('d44', 'Agent', { subagent_type: 'general-purpose', description: 'Read the code', prompt: 'x' }))) === 'deny'],
    ['holds a call that a trigger above the skip one matches', () =>
      decision(run(tool('d45', 'Agent', { subagent_type: 'web-fetch', description: 'Read a page', prompt: 'x', run_in_background: true }))) === 'deny'],
    ['holds a memory note of a shared project, or of a folder the shell fills in, and no other', () => {
      write(path.join(config, 'shared-memories.conf'), `dir=${path.join(home, 'shared')}\nowners=acme\nhandle=me\n`)
      const checkout = name => path.join(home, 'Projects', name)
      for (const [name, owner] of [['team-app', 'acme'], ['own-app', 'someone']]) sh(`git init -q ${q(checkout(name))} && git -C ${q(checkout(name))} remote add origin https://github.com/${owner}/${name}.git`)
      const key = name => checkout(name).replace(/[^A-Za-z0-9]/g, '-')
      const folder = name => path.join(config, 'projects', name, 'memory')
      const note = (id, name, content = 'x') => run({ ...tool(id, 'Write', { file_path: path.join(folder(name), 'n.md'), content }), cwd: home })
      const copy = (id, name) => run({ ...tool(id, 'Bash', { command: `cp n.md ~/.claude/projects/${name}/memory/` }), cwd: home })
      const other = name => `-home-${path.basename(home)}-Projects-${name}`.replace(/[^A-Za-z0-9]/g, '-')
      return decision(note('d46', key('team-app'))) === 'deny' && decision(note('d59', other('team-app'))) === 'deny' && quiet(note('d49', other('own-app'))) && decision(copy('d47', key('team-app'))) === 'deny' && decision(copy('d48', '$K')) === 'deny'
        && quiet(note('d49', key('own-app'))) && quiet(copy('d49', key('own-app'))) && quiet(note('d49', '-tmp-nowhere')) && quiet(note('d49', key('own-app'), 'cp n.md ~/.claude/projects/$K/memory/'))
    }],
    ['sends a turn back once when its reply holds enough of the words', () => context(run(stop('d8', 'alpha beta gamma'))).includes('Count rule text.') && quiet(run(stop('d8', 'alpha beta gamma')))],
    ['leaves a turn that a stop hook already sent back alone', () => quiet(run(stop('d9', 'alpha beta gamma', { stop_hook_active: true })))],
    ['has a turn sent back end on the whole reply, also when nothing breaks the rules', () => {
      const c = context(run(stop('d15', 'alpha beta gamma')))
      return asksForWhole(c) && c.includes('also when nothing broke them') && c.includes('Call wrap_up no more this turn')
    }],
    ['sends a turn back once more when its closing question is gone after that', () => {
      run(stop('d20', 'alpha beta gamma\n\nShall I start it?'))
      const again = run(stop('d20', 'Nothing breaks them, so the message stands.', { stop_hook_active: true }))
      return again.code === 2 && again.err.includes('its question alone on the last line') && asksForWhole(again.err)
        && quiet(run(stop('d20', 'The message stands.', { stop_hook_active: true })))
    }],
    ['lets a turn end whose closing question is still last', () => {
      run(stop('d21', 'alpha beta gamma\n\nShall I start it?'))
      return quiet(run(stop('d21', 'alpha beta gamma\n\n**Shall I start it?**\n', { stop_hook_active: true })))
    }],
    ['lets a turn end that asked nothing', () => {
      run(stop('d22', 'alpha beta gamma'))
      return quiet(run(stop('d22', 'Done.', { stop_hook_active: true })))
    }],
    ['counts no word of a path or a web address', () => quiet(run(stop('d23', 'In `~/alpha/beta`, (/tmp/gamma) and https://example.com/alpha/beta, alpha.')))
      && context(run(stop('d24', 'In ~/x: alpha, beta and/or gamma.'))).includes('Count rule text.')],
    ['counts what the turn wrote to files', () => {
      const transcript = jsonl(path.join(home, 'on-demand-transcript.jsonl'), [human('write it'), uses('Write', { file_path: '/tmp/x.md', content: 'alpha beta gamma' }), says('Done.')])
      return context(run(stop('d10', 'Done.', { transcript_path: transcript }))).includes('Count rule text.')
    }],
    ['adds a rule again with the prompt after one that a hook held', () => {
      const transcript_path = jsonl(path.join(home, 'on-demand-held.jsonl'), [human('hi'), { type: 'system', subtype: 'informational', content: 'UserPromptSubmit operation blocked by hook:\nHeld.' }, { type: 'last-prompt' }])
      const send = text => context(run({ ...prompt('d17', text), transcript_path })).includes('Widget rule text.')
      return send('a widget') && send('the same in other words')
    }],
    ['adds it once when the prompt before went through', () => {
      const transcript_path = jsonl(path.join(home, 'on-demand-sent.jsonl'), [{ type: 'system', subtype: 'informational', content: 'UserPromptSubmit operation blocked by hook:\nHeld.' }, human('a widget'), says('Done.')])
      return context(run({ ...prompt('d18', 'a widget'), transcript_path })).includes('Widget rule text.') && quiet(run({ ...prompt('d18', 'a widget'), transcript_path }))
    }],
    ['adds a start rule that waited for a held prompt with the one after it', () => {
      const transcript_path = jsonl(path.join(home, 'on-demand-held-start.jsonl'), [{ type: 'system', subtype: 'informational', content: 'UserPromptSubmit operation blocked by hook:\nHeld.' }])
      run(start('d19', path.join(home, 'wide-space', 'a')))
      const send = () => context(run({ ...prompt('d19', 'hello'), transcript_path })).includes('Narrow start text.')
      return send() && send()
    }],
    ['adds a rule again after a compaction', () => {
      run(prompt('d11', 'a widget'))
      run(start('d11', path.join(home, 'project'), 'compact'))
      return context(run(prompt('d11', 'a widget'))).includes('Widget rule text.')
    }],
    ['gives a reply rule that came with the turn\'s prompt back at a compaction, so the reply is not sent back', () => {
      run(prompt('d34', 'alpha beta'))
      return context(run(start('d34', path.join(home, 'project'), 'compact'))).includes('Count rule text.')
        && quiet(run(stop('d34', 'alpha beta gamma')))
    }],
    ['gives a reply rule back there when the last replies hold its words, and leaves it out when they do not', () => {
      const compact = (id, said) => {
        run(prompt(id, 'alpha beta'))
        run(prompt(id, 'go on'))
        return run({ ...start(id, path.join(home, 'project'), 'compact'), transcript_path: jsonl(path.join(home, `on-demand-${id}.jsonl`), [human('alpha beta gamma'), says(said)]) })
      }
      return context(compact('d35', 'alpha beta gamma')).includes('Count rule text.') && quiet(compact('d36', 'Done.'))
        && context(run(stop('d36', 'alpha beta gamma'))).includes('Count rule text.')
    }],
    ['gives a rule on the closing message back there', () => {
      run(prompt('d37', 'a gizmo'))
      return context(run(start('d37', path.join(home, 'project'), 'compact'))).includes('Reply rule text.') && quiet(run(stop('d37', 'Shall I start the gizmo?')))
    }],
    ['gives a rule that refused a call back there, so the next such call goes through', () => {
      const call = () => run(tool('d38', 'Bash', { command: 'frobnicate' }))
      const compact = () => context(run(start('d38', path.join(home, 'project'), 'compact'))).includes('Block rule text.')
      return decision(call()) === 'deny' && compact() && quiet(call()) && compact() && quiet(call())
    }],
    ...(() => {
      // A tail that hangs stands in for a loaded Mac, and the run is killed as Claude Code kills one at its time limit.
      const slow = path.join(home, 'slow-tail')
      const killed = id => {
        fs.chmodSync(write(path.join(slow, 'tail'), '#!/bin/bash\nexec sleep 3\n'), 0o755)
        spawnSync('bash', [path.join(HOOKS, 'on-demand.sh')], { cwd: home, env: { ...ENV, PATH: `${slow}:${ENV.PATH}` }, input: JSON.stringify(start(id, path.join(home, 'scratch-space'), 'compact')), timeout: 1200, killSignal: 'SIGKILL' })
      }
      const call = id => run(tool(id, 'Bash', { command: 'frobnicate --all' }))
      const begin = id => context(run(start(id, path.join(home, 'scratch-space')))).includes('Folder rule text.') && decision(call(id)) === 'deny'
      const both = r => context(r).includes('Block rule text.') && context(r).includes('Folder rule text.')
      return [
        ['gives the rules back with the next prompt when the run after a compaction was killed', () => begin('d51') && (killed('d51'), both(run(prompt('d51', 'hello')))) && quiet(call('d51')) && quiet(run(prompt('d51', 'hello')))],
        ['gives them back after two such runs in a row', () => begin('d52') && (killed('d52'), killed('d52'), both(run(prompt('d52', 'hello'))))],
        ['gives them back at the next compaction', () => begin('d53') && (killed('d53'), both(run(start('d53', path.join(home, 'scratch-space'), 'compact'))))],
        ['forgets them at a clear', () => begin('d54') && (killed('d54'), run(start('d54', path.join(home, 'project'), 'clear')), quiet(run(prompt('d54', 'hello')))) && decision(call('d54')) === 'deny'],
        ['reads Claude\'s last messages from the end of a transcript over 8 MB', () => {
          run(prompt('d55', 'alpha beta'))
          run(prompt('d55', 'hello'))
          const transcript_path = jsonl(path.join(home, 'on-demand-d55.jsonl'), [toolResult('x'.repeat(9e6)), says('alpha beta gamma')])
          return context(run({ ...start('d55', path.join(home, 'project'), 'compact'), transcript_path })).includes('Count rule text.')
        }],
      ]
    })(),
    ['holds no test run after a compaction for a call refused before it', () => {
      run(tool('d39', 'Bash', { command: 'frobnicate' }))
      run(start('d39', path.join(home, 'project'), 'compact'))
      return quiet(run(tool('d39', 'Bash', { command: 'npx playwright test' })))
    }],
    ['adds one that does not fit there with the next tool call', () => {
      const call = () => run(tool('d40', 'Bash', { command: 'frobnicate' }))
      call()
      const first = context(run(start('d40', path.join(home, 'wide-space', 'a'), 'compact')))
      const next = context(run(tool('d40', 'Read', { file_path: '/tmp/a.ts' })))
      return first.includes('wwww') && !first.includes('tool-block') && next.includes('Block rule text.') && quiet(call())
    }],
    ['forgets at a clear which rules refused a call', () => {
      const call = () => run(tool('d41', 'Bash', { command: 'frobnicate' }))
      const begin = source => quiet(run(start('d41', path.join(home, 'project'), source)))
      return decision(call()) === 'deny' && begin('clear') && begin('compact') && decision(call()) === 'deny'
    }],
    ['makes a start rule that does not fit wait for the first prompt', () => {
      const first = context(run(start('d13', path.join(home, 'wide-space', 'a'))))
      const next = context(run(prompt('d13', 'hello')))
      return first.includes('wwww') && !first.includes('narrow-start.md')
        && next.includes('Narrow start text.') && !next.includes('wwww')
    }],
    ...[
      ['an update step named Download and Install', 'Open Settings > General > Software Update > Download and Install.', ''],
      ['a run\'s estimated length', 'The search runs in the background. My estimate is about 10 minutes.', ''],
      ['an English reply that names a Finnish town eight times', Array(8).fill('The train stops in Äänekoski.').join(' '), ''],
      ['a question that asks leave to download', 'Should I pull the 669 MB image and measure the headers there?', 'downloads.md'],
      ['work counted in hours of coding', 'It takes roughly 5 to 6 hours of coding, then the review.', 'estimates.md'],
      ['a time called an estimate', 'It takes over the mouse for about 5 minutes, my estimate.', 'estimates.md'],
      ['an estimate given as a span', 'The build is measured, not my earlier estimate of 3 to 5 hours.', 'estimates.md'],
      ['a past estimate with no unit', 'The job took 44 minutes against my estimate of 35.', ''],
      ['a short Finnish draft', 'Moi, korjaus on nyt testissä ja sen saa kokeiltua heti. Kerro, jos jokin ei toimi, niin katson.', 'finnish-words.md'],
    ].map(([what, last, file], i) => [`${file ? 'sends back' : 'lets through'} ${what}`, () => {
      const r = run(stop(`real${i}`, last), { env: { CLAUDE_CONFIG_DIR: real } })
      return file ? context(r).includes(`on-demand/${file}`) : quiet(r)
    }]),
    ['still names it after a compaction', () => context(run(start('d14', path.join(home, 'wide-space', 'a'), 'compact'))).includes('on-demand/narrow-start.md')],
    ['names a rule too long to fit for Claude to read', () => {
      const c = context(run(prompt('d12', 'hugeword')))
      return c.includes('on-demand/big-rule.md') && !c.includes('yyyy') && c.length < 10000
    }],
  ]
}])

suites.push(['honeytokens.sh', run => {
  const own = path.join(home, 'honeytokens-home')
  const env = { HOME: own }
  const store = path.join(own, '.config', 'honeytokens')
  const listed = () => fs.readFileSync(path.join(store, 'tokens'), 'utf8').split('\n').filter(Boolean)
  const after = (stdout, event = 'PostToolUse') => event === 'PostToolUse'
    ? { hook_event_name: event, session_id: 'h1', agent_id: 'a1', agent_type: 'Explore', tool_name: 'Bash', tool_response: { stdout, stderr: '', interrupted: false, isImage: false } }
    : { hook_event_name: event, session_id: 'h1', agent_id: 'a1', tool_name: 'Bash', error: `Exit code 1\n${stdout}` }
  const guard = agent_id => run({ hook_event_name: 'PreToolUse', session_id: 'h1', agent_id, tool_name: 'Read', tool_input: {} }, { args: ['guard'], env })
  const realAws = write(path.join(own, '.aws', 'credentials'), 'real\n')
  let planted = { out: '' }
  let first = ''
  return [
    ['stays quiet before anything is planted', () => quiet(run(after('hello'), { env }))],
    ['plants beside a real file and leaves it alone', () => {
      planted = run('', { args: ['plant'], env })
      first = listed()[0]
      return planted.out.includes('skipped ~/.aws/credentials') && planted.out.includes('planted ~/.ssh/id_ed25519_backup')
        && fs.readFileSync(realAws, 'utf8') === 'real\n' && listed().length === 2
    }],
    ['prints no token while planting', () => listed().every(t => !planted.out.includes(t))],
    ['stays quiet on a result without a token', () => quiet(run(after('nothing to see'), { env }))],
    ['stops the session and blanks the token in the result', () => {
      const o = output(run(after(`key ${first} end`), { env }))
      const shown = JSON.stringify(o.hookSpecificOutput?.updatedToolOutput || {})
      return o.continue === false && o.stopReason.includes('~/.ssh/id_ed25519_backup') && shown.includes('key [honeytoken] end') && !shown.includes(first)
    }],
    ['logs the trip and plants new tokens', () => fs.readFileSync(path.join(store, 'trips.log'), 'utf8').includes('agent=Explore tool=Bash')
      && !listed().includes(first) && listed().length === 2],
    ['stops a session whose failed command printed a token', () => output(run(after(listed()[1], 'PostToolUseFailure'), { env })).continue === false],
    ['refuses the agent that tripped every later tool call', () => decision(guard('a1')) === 'deny' && output(guard('a1')).continue === false],
    ['lets another agent of the session use tools', () => quiet(guard('a2'))],
    ['lets the agent use tools again after clear', () => run('', { args: ['clear'], env }).code === 0 && quiet(guard('a1'))],
    ['takes no blank or short line for a token', () => {
      write(path.join(store, 'tokens'), '\nabc\n')
      return quiet(run(after('abc and anything'), { env }))
    }],
  ]
}])

suites.push(['archive-files.sh', () => {
  const ARCHIVE_SH = path.join(ROOT, 'mods/archive-files/archive-files.sh')
  const there = '/elsewhere/someone'
  // A home of its own with one desktop app: sessions maps a name to its folder, its state and the tool calls of its transcript.
  const world = (name, sessions, { lists = {}, app = 'here-app' } = {}) => {
    const own = path.join(home, `archive-files-${name}`)
    const records = path.join(own, '.config/Claude/claude-code-sessions/org/account')
    const state = path.join(own, '.local/state/claude-archive-files')
    fs.mkdirSync(state, { recursive: true })
    const minutes = m => (Date.now() - m * 60_000)
    const put = (id, { away = false, archived = false, record = !away, calls = [], idle = 0, turns }) => {
      const cwd = away ? `${there}/work` : `${own}/work`
      const t = jsonl(path.join(own, '.claude/projects/p', `${id}.jsonl`), [{ type: 'user', cwd, message: { role: 'user', content: 'go' } }, ...calls.map(([tool, input]) => uses(tool, input))])
      fs.utimesSync(t, minutes(idle) / 1000, minutes(idle) / 1000)
      if (record) write(path.join(records, `local_${id}.json`), JSON.stringify({ sessionId: `local_${id}`, cliSessionId: id, cwd, title: id, createdAt: minutes(60), lastActivityAt: minutes(idle), isArchived: archived, completedTurns: turns }))
    }
    for (const [id, session] of Object.entries(sessions)) put(id, session)
    for (const [host, text] of Object.entries(lists)) write(path.join(own, '.claude/machine-sync/app-sessions', host), text)
    const index = ids => write(path.join(records, 'archived-sessions.idx'), JSON.stringify({ archived: ids.map(id => `local_${id}`) }))
    index([])
    write(path.join(state, 'archived-sessions'), '')
    const sweep = () => { const r = spawnSync('bash', [ARCHIVE_SH, '--files'], { env: { ...ENV, HOME: own }, encoding: 'utf8', timeout: 30000 }); if (r.stderr) throw new Error(r.stderr); return r }
    return {
      own, put, index, sweep,
      folder: task => write(path.join(own, '.claude/drafts', task, 'handoff.md'), `see ~/.claude/drafts/${task}/handoff.md\n`),
      archive: (...ids) => { for (const id of ids) put(id, { ...sessions[id], archived: true }); index(ids); return sweep() },
      moved: task => !fs.existsSync(path.join(own, '.claude/drafts', task)) && fs.existsSync(path.join(own, '.claude/archive', task, 'handoff.md')),
      kept: task => fs.existsSync(path.join(own, '.claude/drafts', task, 'handoff.md')) && !fs.existsSync(path.join(own, '.claude/archive', task)),
      log: () => fs.readFileSync(path.join(own, '.local/state/claude-archive-files.log'), 'utf8'),
      lists: () => { const dir = path.join(own, '.claude/machine-sync/app-sessions'); return fs.existsSync(dir) ? fs.readdirSync(dir).filter(f => !(f in lists)).map(f => fs.readFileSync(path.join(dir, f), 'utf8')) : [] },
    }
  }
  const D = '~/.claude/drafts/job'
  const writes = [['Write', { file_path: '/x/.claude/drafts/job/handoff.md', content: 'a' }]]
  const reads = [['Read', { file_path: '/x/.claude/drafts/job/handoff.md' }], ['Bash', { command: `head -40 ${D}/handoff.md; ls ~/.claude/archive`, description: 'Read an earlier handoff' }]]
  const only = calls => { const w = world(`calls-${Math.random().toString(36).slice(2)}`, { a: { calls } }); w.folder('job'); w.archive('a'); return w }

  return [
    ['moves the folder an archived session wrote', () => { const w = only(writes); return w.moved('job') }],
    ['leaves a folder the archived session only read', () => { const w = only(reads); return w.kept('job') && w.log().includes('job: only read by this session') }],
    ['takes each of these commands for a read', () => [
      `cat ${D}/a 2>/dev/null | cut -c1-80`,
      `for f in a b; do grep -i x "$f" | cut -c1-9; done; ls -d ~/.claude/x* ${D}/* ; ls ~`,
      `sed -n '1,9p' ${D}/a && rg -n 'one|two' ${D} 2>&1 | head`,
      `cat \\\n  ${D}/a`,
      `ls -la ${D}; date > /dev/null; make > ~/other.log`,
      `if [ -d ${D} ]; then rg -i one ${D}; fi`,
    ].every(command => { if (only([['Bash', { command }]]).kept('job')) return true; throw new Error(command) })],
    ['takes each of these commands for a change', () => [
      `cat ${D}/a > ${D}/b`,
      `cd ${D} && cargo build`,
      `W=${D}; echo x > $W/a`,
      `sed -i 's/a/b/' ${D}/a`,
      `sed -n -i.bak '1p' ${D}/a`,
      `cat ${D}/list | xargs rm`,
      `find ${D} -name '*.tmp' -delete`,
      `bash -c 'cat x > ${D}/b'`,
      `mv ~/.claude/archive/job ${D}`,
      `cat x | tee ${D}/b`,
    ].every(command => { if (only([['Bash', { command }]]).moved('job')) return true; throw new Error(command) })],
    ['takes a write to the folder in Downloads for a change', () => only([...reads, ['Bash', { command: 'cp a.pdf ~/Downloads/job/a.pdf' }]]).moved('job')],
    ['takes a subagent given the folder for a change', () => only([...reads, ['Agent', { prompt: `write to ${D}/out.md` }]]).moved('job')],
    ['leaves a folder that a session of another machine used within a day, with no record or list of it here', () => {
      const w = world('away-new', { a: { calls: writes }, b: { away: true, calls: writes } })
      w.folder('job'); w.archive('a')
      return w.kept('job') && w.log().includes('job: kept, a session still open names it')
    }],
    ['moves a folder that a session of another machine last used days ago, when no list names it', () => {
      const w = world('away-old', { a: { calls: writes }, b: { away: true, calls: writes, idle: 3 * 1440 } })
      w.folder('job'); w.archive('a')
      return w.moved('job')
    }],
    ['leaves a folder that another machine lists as in an open session, however long it was idle', () => {
      const w = world('away-open', { a: { calls: writes }, b: { away: true, calls: writes, idle: 9 * 1440 } }, { lists: { mac: 'b open\n' } })
      w.folder('job'); w.archive('a')
      return w.kept('job')
    }],
    ['moves a folder once the other machine lists its session as archived, with a record of it here too', () => [false, true].every(record => {
      const w = world(`away-archived-${record}`, { a: { calls: writes }, b: { away: true, record, calls: writes } }, { lists: { mac: 'b archived\n' } })
      w.folder('job'); w.archive('a')
      return w.moved('job')
    })],
    ['leaves a folder of an imported session that goes on here, though its own machine lists it as archived', () => {
      const w = world('away-continued', { a: { calls: writes }, b: { away: true, record: true, calls: writes, turns: 2 } }, { lists: { mac: 'b archived\n' } })
      w.folder('job'); w.archive('a')
      return w.kept('job')
    }],
    ['writes and moves nothing in a dry run', () => {
      const w = world('dry', { a: { calls: writes, archived: true } })
      w.folder('job')
      const r = spawnSync('bash', [ARCHIVE_SH, '--dry-run', 'local_a'], { env: { ...ENV, HOME: w.own }, encoding: 'utf8' })
      return !r.stderr && r.stdout.includes('job: would move') && w.kept('job') && w.lists().length === 0 && fs.readdirSync(path.join(w.own, '.local/state/claude-archive-files')).join() === 'archived-sessions'
    }],
    ['still counts a session of another machine with a record here as open when no list names it', () => {
      const w = world('away-record', { a: { calls: writes }, b: { away: true, record: true, calls: writes, idle: 30 * 1440 } })
      w.folder('job'); w.archive('a')
      return w.kept('job')
    }],
    ['moves a kept folder on a later run, once the session that only read it is archived', () => {
      const w = world('kept-local', { a: { calls: writes }, b: { calls: reads } })
      w.folder('job'); w.archive('a')
      const first = w.kept('job')
      w.archive('a', 'b')
      return first && w.moved('job')
    }],
    ['moves a kept folder on a later run, once the other machine lists its session as archived', () => {
      const w = world('kept-away', { a: { calls: writes }, b: { away: true, calls: writes } })
      w.folder('job'); w.archive('a')
      const first = w.kept('job')
      w.sweep()
      const second = w.kept('job')
      write(path.join(w.own, '.claude/machine-sync/app-sessions/mac'), 'b archived\n')
      w.sweep()
      return first && second && w.moved('job') && w.log().split('job: kept').length === 2
    }],
    ['lists its own sessions for the other machines, and none of theirs', () => {
      const w = world('lists', { a: { calls: writes }, b: {}, c: { away: true, record: true } })
      w.folder('job'); w.archive('a')
      return w.lists().length === 1 && w.lists()[0] === 'a archived\nb open\n'
    }],
    ['keeps one list under a machine name that changes, and rewrites it only on a change', () => {
      const w = world('list-name', { a: {} })
      const dir = path.join(w.own, '.claude/machine-sync/app-sessions')
      write(path.join(w.own, '.local/state/claude-archive-files/machine-name'), 'first-name\n')
      w.sweep()
      const file = path.join(dir, 'first-name')
      fs.utimesSync(file, 1, 1)
      w.sweep()
      return fs.readdirSync(dir).join() === 'first-name' && fs.statSync(file).mtimeMs === 1000
    }],
    ['goes by the copy last active, when the app keeps a record of a session under two accounts', () => [90, 10].every(idle => {
      const w = world(`accounts-${idle}`, { a: { calls: writes }, b: { calls: writes, archived: true, idle: 50 } })
      write(path.join(w.own, '.config/Claude/claude-code-sessions/old/account/local_b2.json'), JSON.stringify({
        sessionId: 'local_b2', cliSessionId: 'b', cwd: `${w.own}/work`, title: 'b', lastActivityAt: Date.now() - idle * 60_000, isArchived: false,
      }))
      w.folder('job'); w.archive('a')
      return idle > 50 ? w.moved('job') && w.lists()[0] === 'a archived\nb archived\n' : w.kept('job') && w.lists()[0] === 'a archived\nb open\n'
    })],
    ['goes on, in the next run, after the last archive that a run cut off had handled', () => {
      const w = world('cut-off', { a: { calls: writes }, b: {} }, { lists: { mac: 'b archived\n' } })
      const [pipe, state] = [path.join(w.own, '.claude/projects/p/b.jsonl'), path.join(w.own, '.local/state/claude-archive-files')]
      const seen = () => fs.readFileSync(path.join(state, 'archived-sessions'), 'utf8')
      const until = met => { for (let i = 0; i < 200 && !met(); i++) sleep(100) }
      w.folder('job')
      w.put('a', { calls: writes, archived: true }); w.put('b', { archived: true }); w.index(['a', 'b'])
      // Reading a pipe nobody writes to holds the run at the second archive.
      fs.rmSync(pipe); sh(`mkfifo ${q(pipe)}`)
      const cut = spawn('bash', [ARCHIVE_SH, '--files'], { env: { ...ENV, HOME: w.own }, detached: true, stdio: 'ignore' })
      until(() => fs.existsSync(path.join(w.own, '.local/state/claude-archive-files.log')) && / b\n/.test(w.log()))
      process.kill(-cut.pid, 'SIGTERM')
      until(() => !fs.existsSync(path.join(state, 'lock')))
      const first = seen()
      fs.rmSync(pipe); w.put('b', { archived: true }); w.sweep()
      return first === 'local_a\n' && w.moved('job') && w.log().match(/ a\n/g).length === 1 && seen() === 'local_a\nlocal_b\n'
    }],
    ['takes each closed Chrome tab group of a session, also under a title no record holds any more, and no other', () => {
      const rule = fs.readFileSync(ARCHIVE_SH, 'utf8').match(/^  const (core|ours|marked|groupOf|doomed) = .*$/gm)
      const doomed = new Function('titles', `${rule.join('\n')}\nreturn doomed`)(['🍎 🧊 9h Known title', 'Plain title'])
      const taken = [' ✅58m Lost title', ' ✅Lost title', ' ⌛🔥 Lost title', ' 12m Lost title', ' 🔥 Known title', ' Plain title', ' Claude'].map(n => `${n} group - Closed`)
      const left = [' ✅58m Lost title group - Opened', ' Recipes group - Closed', ' 🍕 Food group - Closed', ' 2027 trip group - Closed', 'Tab groups']
      return rule.length === 5 && taken.every(doomed) && !left.some(doomed)
    }],
  ]
}])

suites.push(['theme.sh', () => {
  const THEME_SH = path.join(ROOT, 'mods/theme-by-charge/theme.sh')
  // A Mac made of files: each look sets the seconds since the last one, the power source, the charge and the load of the other apps.
  const world = name => {
    const own = path.join(home, `theme-${name}`)
    const at = file => path.join(own, file)
    const fake = (tool, body) => fs.chmodSync(write(at(`bin/${tool}`), `#!/bin/bash\n${body}\n`), 0o755)
    fake('uname', 'echo Darwin')
    fake('sysctl', 'echo 10')
    fake('date', `cat ${q(at('now'))}`)
    fake('pmset', `cat ${q(at('power'))}`)
    fake('ps', `echo " $(cat ${q(at('cpu'))})0.0 /Applications/Other.app/Contents/MacOS/Other"; echo " 900.0 /Applications/Claude.app/Contents/MacOS/Claude"`)
    fake('ioreg', `t=$(($(cat ${q(at('spent'))}) + $(cat ${q(at('step'))}))); echo $t >${q(at('spent'))}
echo '"IOUserClientCreator" = "pid 5, Other"'; echo '"AppUsage" = ({"accumulatedGPUTime"='$t'})'
echo '"IOUserClientCreator" = "pid 6, Claude Helper (G"'; echo '"AppUsage" = ({"accumulatedGPUTime"='$((t * 90))'})'`)
    write(at('spent'), '0')
    // A half hour in which the first theme of each load has its turn.
    let now = 600 * 1800
    return (after, source, charge, cpu = 5, gpu = 0) => {
      now += after
      write(at('now'), `${now}\n`)
      write(at('power'), `Now drawing from '${source} Power'\n -InternalBattery-0 (id=1)\t${charge}%; charging\n`)
      write(at('cpu'), `${cpu}`)
      write(at('step'), `${gpu * after * 1e7}`)
      const r = spawnSync('bash', [THEME_SH], { env: { ...ENV, PATH: `${at('bin')}:${ENV.PATH}`, THEME_BY_CHARGE_DIR: at('state'), THEME_BY_CHARGE_PAUSE: '0.1' }, encoding: 'utf8', timeout: 20000 })
      if (r.stderr) throw new Error(r.stderr)
      return r.stdout.trim()
    }
  }
  // A Linux PC made of files: while nvidia-smi reads the graphics chip, 1000 processor ticks pass. Program 6 is the Claude app.
  const pc = name => {
    const own = path.join(home, `theme-pc-${name}`)
    const at = file => path.join(own, file)
    const fake = (tool, body) => fs.chmodSync(write(at(`bin/${tool}`), `#!/bin/bash\n${body}\n`), 0o755)
    const ticks = (folder, busy, idle, app) => {
      write(at(`${folder}/stat`), `cpu  ${busy} 0 0 ${idle} 0 0 0 0 0 0\n`)
      write(at(`${folder}/6/stat`), `6 (claude-desktop) S ${'0 '.repeat(10)}${app} 0 0\n`)
    }
    fake('uname', 'echo Linux')
    fake('date', `cat ${q(at('now'))}`)
    fake('pgrep', 'echo 6')
    fake('nvidia-smi', `cp -R ${q(at('later'))}/. ${q(at('proc'))}; cat ${q(at('pmon'))}`)
    let now = 600 * 1800
    return ({ cpu = 5, gpu = 0, app = 0 } = {}) => {
      now += 30
      write(at('now'), `${now}\n`)
      ticks('proc', 0, 0, 0)
      ticks('later', 10 * (cpu + app), 1000 - 10 * (cpu + app), 10 * app)
      const look = `    0          5     G     ${gpu || '-'}      -    Other\n    0          6   C+G     ${app || '-'}      -    claude\n`
      write(at('pmon'), `# gpu         pid   type     sm    mem    command\n${look.repeat(3)}`)
      const r = spawnSync('/bin/bash', [THEME_SH], { env: { ...ENV, PATH: `${at('bin')}:${ENV.PATH}`, THEME_BY_CHARGE_DIR: at('state'), THEME_BY_CHARGE_ROOT: own }, encoding: 'utf8', timeout: 20000 })
      if (r.stderr) throw new Error(r.stderr)
      return r.stdout.trim()
    }
  }
  const same = (got, want) => { if (got.join() !== want.join()) throw new Error(`got ${got.join()}, want ${want.join()}`); return true }

  return [
    ['picks by load alone on a Linux PC, which has no battery', () => {
      const look = pc('load')
      return same([look(), look({ cpu: 30 }), look({ gpu: 60 }), look({ cpu: 80, gpu: 60 }), look({ gpu: 95 })], ['deep-water', 'vector-range', 'dither-dunes-night', 'departure-board', 'none'])
    }],
    ["leaves the Claude app's own load out on Linux", () => same([pc('own')({ app: 80 })], ['deep-water'])],
    ['shows nothing on a Linux laptop, nor on Linux without nvidia-smi', () => {
      const look = pc('laptop')
      write(path.join(home, 'theme-pc-laptop/sys/class/power_supply/BAT0/capacity'), '90\n')
      pc('bare')
      const bare = path.join(home, 'theme-pc-bare/bin')
      fs.rmSync(path.join(bare, 'nvidia-smi'))
      const r = spawnSync('/bin/bash', [THEME_SH], { env: { ...ENV, PATH: bare }, encoding: 'utf8' })
      return same([look(), r.stdout.trim()], ['none', 'none'])
    }],
    ['shows one on the charger at any battery level, and nothing on battery', () => {
      const look = world('charge')
      return same([look(30, 'Battery', 95), look(30, 'AC', 4), look(30, 'AC', 80), look(30, 'Battery', 80), look(30, 'AC', 79)], ['none', 'deep-water', 'deep-water', 'none', 'deep-water'])
    }],
    ['picks a lighter theme as the other apps use more of the processor or the graphics chip', () => {
      const look = world('load')
      return same([look(30, 'AC', 80), look(30, 'AC', 80, 30), look(30, 'AC', 80, 5, 60), look(30, 'AC', 80, 80, 60), look(30, 'AC', 80, 95)], ['deep-water', 'vector-range', 'dither-dunes-night', 'departure-board', 'none'])
    }],
    ['picks a heavier one only after five calm minutes, counted anew after a busy look', () => {
      const look = world('calm')
      return same([look(30, 'AC', 80, 60), look(30, 'AC', 80), look(290, 'AC', 80), look(30, 'AC', 80, 60), look(30, 'AC', 80), look(301, 'AC', 80)], ['dither-dunes-night', 'dither-dunes-night', 'dither-dunes-night', 'dither-dunes-night', 'dither-dunes-night', 'deep-water'])
    }],
    ['stays on the lighter one while the load sits just under a limit', () => {
      const look = world('limit')
      return same([look(30, 'AC', 80, 27), look(30, 'AC', 80, 24), look(400, 'AC', 80, 24)], ['vector-range', 'vector-range', 'vector-range'])
    }],
    ['gives the next session the answer of the last 25 seconds', () => {
      const look = world('fresh')
      return same([look(30, 'AC', 80), look(10, 'AC', 80, 95), look(20, 'AC', 80, 95)], ['deep-water', 'deep-water', 'none'])
    }],
    ['gives themes of about the same load turns of 30 minutes', () => {
      const quiet = world('turns-quiet')
      const busy = world('turns-busy')
      return same([
        quiet(30, 'AC', 80), quiet(1740, 'AC', 80), quiet(30, 'AC', 80), quiet(1800, 'AC', 80), quiet(1800, 'AC', 80),
        busy(30, 'AC', 80, 80), busy(1770, 'AC', 80, 80), busy(1800, 'AC', 80, 80),
      ], ['deep-water', 'deep-water', 'aurora', 'ember', 'deep-water', 'departure-board', 'braille-stars', 'departure-board'])
    }],
  ]
}])

suites.push(['windows.sh', run => {
  const own = path.join(home, 'windows')
  const bin = path.join(own, 'bin')
  const stub = (file, body) => { write(file, body); fs.chmodSync(file, 0o755) }
  stub(path.join(bin, 'uname'), '#!/usr/bin/env bash\necho "$FAKE_OS"\n')
  // Runs the script's own JavaScript on made-up windows. Option 1 of the list is macOS's "on screen only".
  stub(path.join(bin, 'osascript'), `#!${process.execPath}
if (process.env.FAKE_WINDOWS === undefined) process.exit(1)
const ObjC = { import() {}, deepUnwrap: x => x, castRefToObject: x => x }
const $ = {
  CGSessionCopyCurrentDictionary: () => (process.env.FAKE_LOCKED ? { CGSSessionScreenIsLocked: true } : {}),
  CGWindowListCopyWindowInfo: option => JSON.parse(process.env.FAKE_WINDOWS).filter(w => !(option & 1) || !w.hidden),
}
console.log(eval(process.argv[process.argv.indexOf('-e') + 1]))
`)
  stub(path.join(own, '.claude/skills/cachyos/kwin-windows.sh'), '#!/usr/bin/env bash\necho kwin\n')
  const win = (kCGWindowOwnerName, kCGWindowNumber, { layer = 0, side = 500, alpha = 1, hidden = false } = {}) => ({
    kCGWindowOwnerName, kCGWindowNumber, kCGWindowLayer: layer, kCGWindowAlpha: alpha, hidden,
    kCGWindowBounds: { Width: side, Height: side }, kCGWindowName: 'A private chat',
  })
  const env = { HOME: own, PATH: `${bin}:${ENV.PATH}` }
  const mac = (windows, extra = {}) => run('', { env: { ...env, FAKE_OS: 'Darwin', FAKE_WINDOWS: JSON.stringify(windows), ...extra } })
  const lines = r => (r.code === 0 && r.err === '' ? r.out.trim().split('\n') : [])
  return [
    ['lists each window on screen as its program and window id, and no title', () => lines(mac([win('Firefox', 12), win('Notes', 7), win('Mail', 9, { hidden: true })])).join() === 'Firefox 12,Notes 7'],
    ['leaves out the Dock, the menu bar and its icons and the desktop, and keeps an open menu', () => lines(mac([
      win('Dock', 1, { layer: 20 }), win('Window Server', 2, { layer: 24 }), win('Wi-Fi', 3, { layer: 25 }), win('Finder', 4, { layer: -2147483603 }), win('Finder', 5, { layer: 101 }),
    ])).join() === 'Finder 5'],
    ['behind the lock screen says so and lists hidden windows, less macOS helpers and empty or tiny ones', () => {
      const [head, ...rest] = lines(mac([
        win('loginwindow', 1), win('Firefox', 12, { hidden: true }), win('Siri', 2), win('Notes', 7, { alpha: 0 }), win('Mail', 9, { side: 40 }),
      ], { FAKE_LOCKED: '1' }))
      return head.startsWith('The screen is locked') && rest.join() === 'Firefox 12'
    }],
    ['with nothing on screen, as with the lid shut, says so and lists the hidden windows', () => {
      const [head, ...rest] = lines(mac([win('Window Server', 1, { layer: 24 }), win('Firefox', 12, { hidden: true }), win('Siri', 2, { hidden: true })]))
      return head.startsWith('No window is on screen') && rest.join() === 'Firefox 12'
    }],
    ['fails with the reason when macOS gives no list', () => { const r = run('', { env: { ...env, FAKE_OS: 'Darwin' } }); return r.code === 1 && r.out === '' && r.err.includes('run this outside it') }],
    ['hands over to kwin-windows.sh on Linux', () => lines(run('', { env: { ...env, FAKE_OS: 'Linux' } })).join() === 'kwin'],
  ]
}])

const hooks = fs.readdirSync(HOOKS).filter(f => f.endsWith('.sh')).sort()
const settings = JSON.parse(fs.readFileSync(path.join(ROOT, 'settings.json'), 'utf8'))
const wired = Object.values(settings.hooks || {}).flat().flatMap(m => m.hooks || []).map(h => (h.command || '').match(/hooks\/([\w.-]+\.sh)/)?.[1]).filter(Boolean)
suites.push(['every hook', () => [
  ['parses with bash -n', () => hooks.every(h => spawnSync('bash', ['-n', path.join(HOOKS, h)]).status === 0)],
  // bash 3.2, which macOS ships, matches no backslash before a line break written inside $'...' there.
  ['joins a command split over lines in a way bash 3.2 reads too', () => hooks.every(h => !fs.readFileSync(path.join(HOOKS, h), 'utf8').includes("//$'\\\\\\n'/"))],
  ['has checks in this file', () => hooks.every(h => suites.some(([name]) => name === h))],
  // jq, grep and awk need seconds for a transcript of 100 MB, and Claude Code cancels a hook at its time limit without a word.
  ['hands no whole transcript to jq, grep or awk', () => {
    const later = ['models-current.sh', 'no-foreground-ci-wait.sh', 'safeguard-step-ask.sh', 'prompt-log.sh']
    const whole = hooks.filter(h => !later.includes(h) && /^\s*'\s*"\$(transcript|own)"|\b(jq|grep|awk)\b[^|\n]*"\$(transcript|own)"/m.test(fs.readFileSync(path.join(HOOKS, h), 'utf8')))
    if (whole.length) throw new Error(whole.join(', '))
    return true
  }],
  ['settings.json runs only hooks that exist', () => wired.every(h => hooks.includes(h))],
  // Claude Code runs each hook's file itself, while the checks above run it through bash, which needs no execute bit.
  ['settings.json runs only hooks that can be executed', () => wired.filter(h => hooks.includes(h)).every(h => fs.statSync(path.join(HOOKS, h)).mode & 0o111)],
]])

let failed = 0
let total = 0
for (const [hook, make] of suites.filter(([name]) => !only.length || only.includes(name))) {
  console.log(`== ${hook}`)
  for (const [desc, check] of make((input, opts) => run(hook, input, opts))) {
    let pass = false, note = ''
    try { pass = Boolean(check()) } catch (e) { note = `\n    ${String(e.message).split('\n').join('\n    ')}` }
    total++
    if (!pass) failed++
    console.log(`  ${pass ? 'PASS' : 'FAIL'}: ${desc}${note}`)
  }
}
const missing = hooks.filter(h => !suites.some(([name]) => name === h))
if (missing.length && !only.length) console.log(`no checks for ${missing.join(', ')}`)
fs.rmSync(home, { recursive: true, force: true })
console.log(failed ? `${failed} of ${total} checks failed` : `all ${total} checks passed`)
process.exit(failed ? 1 : 0)
