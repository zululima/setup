# Evals

These are the numbers from the last `/dream` run, or from the last time I ran the evals by hand. The
rule counts come from my own sessions, and only the counts leave my computer. To run the evals on
your copy:

```bash
node ~/Projects/setup/src/test/evals.mjs
```

<!-- evals:start -->
| Suite | What it checks | Result |
| --- | --- | --- |
| [Hook tests](../test/hooks/checks.mjs) | every hook, fed the input Claude Code sends it | 1156 of 1156 pass |
| [Sync tests](../test/sync/checks.mjs) | what `sync.sh` pulls and copies between two computers, against a throwaway remote | 49 of 49 pass |
| [Recall tests](../test/recall/checks.mjs) | searches of an index `recall.py` cannot write, as in the sandbox | 2 of 2 pass |
| [Dream simulation](../test/dream-sim/checks.mjs) | how `/dream` spends usage and when it stops | 340 of 340 pass |
| [Usage mod tests](../mods/session-usage/hooks/register.test.ts) | the line under the prompt box | 88 of 88 pass |

How often Claude kept rules from [`CLAUDE.md`](../CLAUDE.md) from 2026-12-25 to 2027-01-01, in 229 of my own sessions and the commits of the 16 repositories they worked in, counted by [`test/rules/adherence.mjs`](../test/rules/adherence.mjs):

| Rule | Kept |
| --- | --- |
| No long dashes in replies | 99% (1123 of 1127 replies) |
| Plain quotes, arrows and dots in replies | 99% (1126 of 1127 replies) |
| Feedback on the prompt at the end of each reply to a typed one | 55% (551 of 993 replies) |
| Commit message lines within 72 columns | 99% (368 of 370 commits) |
| No Claude attribution in commits | 100% (370 of 370 commits) |
<!-- evals:end -->
