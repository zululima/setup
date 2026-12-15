---
trigger: tool :: ^Bash$ :: "run_in_background":true :: block
trigger: tool :: ^(Monitor|Agent|Workflow)$ :: . :: block
---

# Background runs

- A run a session starts in the background, with Bash's `run_in_background`, a `Monitor`, a
  subagent or a workflow, opens the name the tasks pane shows for it, its description, with how long
  it should take and the clock time it should end, such as `~30 min, to 15:45: wait for the
  Playwright run on dev`, since the pane cuts a row after about 30 characters. The length is
  measured on earlier runs of the same job, such as `gh run list` for a CI run or the timestamps of
  an earlier run's log, leaving out a run that hung, and the clock time comes from `date`. A job with
  no earlier run to measure opens with `no estimate:` instead.
