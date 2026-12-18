# Evals

These are the numbers from the last `/dream` run, or from the last time I ran the evals by hand. The
rule counts come from my own sessions, and only the counts leave my computer. To run the evals on
your copy:

```bash
node ~/Projects/setup/test/evals.mjs
```

<!-- evals:start -->
| Suite | What it checks | Result |
| --- | --- | --- |
| [Hook tests](../test/hooks/checks.mjs) | every hook, fed the input Claude Code sends it | 556 of 562 pass |
| [Sync tests](../test/sync/checks.mjs) | what `sync.sh` pulls and copies between two computers, against a throwaway remote | 35 of 35 pass |
| [Dream simulation](../test/dream-sim/checks.mjs) | how `/dream` spends usage and when it stops | 277 of 277 pass |
| [Usage mod tests](../mods/session-usage/hooks/register.test.ts) | the line under the prompt box | 25 of 25 pass |

How often Claude kept rules from [`CLAUDE.md`](../CLAUDE.md) from 2026-12-11 to 2026-12-18, in 190 of my own sessions and the commits of the 6 repositories they worked in, counted by [`test/rules/adherence.mjs`](../test/rules/adherence.mjs):

| Rule | Kept |
| --- | --- |
| No long dashes in replies | 99% (884 of 890 replies) |
| Plain quotes, arrows and dots in replies | 99% (889 of 890 replies) |
| Feedback on the prompt at the end of each reply to a typed one | 73% (515 of 701 replies) |
| Commit message lines within 72 columns | 97% (256 of 262 commits) |
| No Claude attribution in commits | 100% (262 of 262 commits) |
<!-- evals:end -->
