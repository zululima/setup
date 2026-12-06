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
| [Hook tests](../test/hooks/checks.mjs) | every hook, fed the input Claude Code sends it | 530 of 532 pass |
| [Sync tests](../test/sync/checks.mjs) | what `sync.sh` pulls and copies between two computers, against a throwaway remote | 35 of 35 pass |
| [Dream simulation](../test/dream-sim/checks.mjs) | how `/dream` spends usage and when it stops | 244 of 245 pass |
| [Usage mod tests](../mods/session-usage/hooks/register.test.ts) | the line under the prompt box | 22 of 22 pass |

How often Claude kept rules from [`CLAUDE.md`](../CLAUDE.md) from 2026-11-29 to 2026-12-06, in 174 of my own sessions and the commits of the 10 repositories they worked in, counted by [`test/rules/adherence.mjs`](../test/rules/adherence.mjs):

| Rule | Kept |
| --- | --- |
| No long dashes in replies | 99% (744 of 745 replies) |
| Plain quotes, arrows and dots in replies | 100% (745 of 745 replies) |
| A Prompt feedback section after each typed prompt | 94% (467 of 492 replies) |
| Commit message lines within 72 columns | 99% (202 of 204 commits) |
| No Claude attribution in commits | 100% (204 of 204 commits) |
<!-- evals:end -->
