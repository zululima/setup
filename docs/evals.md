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
| [Hook tests](../test/hooks/checks.mjs) | every hook, fed the input Claude Code sends it | 477 of 478 pass |
| [Sync tests](../test/sync/checks.mjs) | what `sync.sh` pulls and copies between two computers, against a throwaway remote | 35 of 35 pass |
| [Dream simulation](../test/dream-sim/checks.mjs) | how `/dream` spends usage and when it stops | 239 of 239 pass |
| [Usage mod tests](../mods/session-usage/hooks/register.test.ts) | the line under the prompt box | 21 of 21 pass |

How often Claude kept rules from [`CLAUDE.md`](../CLAUDE.md) from 2026-11-26 to 2026-12-03, in 129 of my own sessions and the commits of the 8 repositories they worked in, counted by [`test/rules/adherence.mjs`](../test/rules/adherence.mjs):

| Rule | Kept |
| --- | --- |
| No long dashes in replies | 99% (590 of 592 replies) |
| Plain quotes, arrows and dots in replies | 100% (592 of 592 replies) |
| A Prompt feedback section after each typed prompt | 96% (386 of 402 replies) |
| Commit message lines within 72 columns | 99% (186 of 187 commits) |
| No Claude attribution in commits | 100% (187 of 187 commits) |
<!-- evals:end -->
