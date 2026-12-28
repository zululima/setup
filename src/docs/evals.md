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
| [Hook tests](../test/hooks/checks.mjs) | every hook, fed the input Claude Code sends it | 1093 of 1093 pass |
| [Sync tests](../test/sync/checks.mjs) | what `sync.sh` pulls and copies between two computers, against a throwaway remote | 49 of 49 pass |
| [Recall tests](../test/recall/checks.mjs) | searches of an index `recall.py` cannot write, as in the sandbox | 2 of 2 pass |
| [Dream simulation](../test/dream-sim/checks.mjs) | how `/dream` spends usage and when it stops | 309 of 309 pass |
| [Usage mod tests](../mods/session-usage/hooks/register.test.ts) | the line under the prompt box | 74 of 74 pass |

How often Claude kept rules from [`CLAUDE.md`](../CLAUDE.md) from 2026-12-21 to 2026-12-28, in 210 of my own sessions and the commits of the 13 repositories they worked in, counted by [`test/rules/adherence.mjs`](../test/rules/adherence.mjs):

| Rule | Kept |
| --- | --- |
| No long dashes in replies | 100% (828 of 828 replies) |
| Plain quotes, arrows and dots in replies | 99% (827 of 828 replies) |
| Feedback on the prompt at the end of each reply to a typed one | 56% (430 of 767 replies) |
| Commit message lines within 72 columns | 99% (409 of 412 commits) |
| No Claude attribution in commits | 100% (412 of 412 commits) |
<!-- evals:end -->
