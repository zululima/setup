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
| [Hook tests](../test/hooks/checks.mjs) | every hook, fed the input Claude Code sends it | 818 of 818 pass |
| [Sync tests](../test/sync/checks.mjs) | what `sync.sh` pulls and copies between two computers, against a throwaway remote | 40 of 40 pass |
| [Dream simulation](../test/dream-sim/checks.mjs) | how `/dream` spends usage and when it stops | 278 of 278 pass |
| [Usage mod tests](../mods/session-usage/hooks/register.test.ts) | the line under the prompt box | 33 of 33 pass |

How often Claude kept rules from [`CLAUDE.md`](../CLAUDE.md) from 2026-12-13 to 2026-12-20, in 222 of my own sessions and the commits of the 12 repositories they worked in, counted by [`test/rules/adherence.mjs`](../test/rules/adherence.mjs):

| Rule | Kept |
| --- | --- |
| No long dashes in replies | 98% (1009 of 1023 replies) |
| Plain quotes, arrows and dots in replies | 99% (1020 of 1023 replies) |
| Feedback on the prompt at the end of each reply to a typed one | 69% (586 of 843 replies) |
| Commit message lines within 72 columns | 99% (679 of 683 commits) |
| No Claude attribution in commits | 100% (683 of 683 commits) |
<!-- evals:end -->
