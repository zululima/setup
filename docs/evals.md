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
| [Hook tests](../test/hooks/checks.mjs) | every hook, fed the input Claude Code sends it | 482 of 483 pass |
| [Sync tests](../test/sync/checks.mjs) | what `sync.sh` pulls and copies between two computers, against a throwaway remote | 35 of 35 pass |
| [Dream simulation](../test/dream-sim/checks.mjs) | how `/dream` spends usage and when it stops | 239 of 239 pass |
| [Usage mod tests](../mods/session-usage/hooks/register.test.ts) | the line under the prompt box | 22 of 22 pass |

How often Claude kept rules from [`CLAUDE.md`](../CLAUDE.md) from 2026-11-27 to 2026-12-04, in 135 of my own sessions and the commits of the 9 repositories they worked in, counted by [`test/rules/adherence.mjs`](../test/rules/adherence.mjs):

| Rule | Kept |
| --- | --- |
| No long dashes in replies | 99% (612 of 614 replies) |
| Plain quotes, arrows and dots in replies | 100% (614 of 614 replies) |
| A Prompt feedback section after each typed prompt | 95% (399 of 419 replies) |
| Commit message lines within 72 columns | 99% (180 of 181 commits) |
| No Claude attribution in commits | 100% (181 of 181 commits) |
<!-- evals:end -->
