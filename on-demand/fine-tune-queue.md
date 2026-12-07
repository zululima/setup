---
trigger: tool :: ^Bash$ :: fine-tune-queue[[:space:]]+add :: block
---

# Jobs in fine-tune-queue

- A session that queues jobs with `fine-tune-queue add` starts `fine-tune-queue wait`, bare, with
  Bash's `run_in_background` in the message after its last add, and shows the tasks pane with it.
  The jobs then stand in the tasks pane and keep the gear on the session's title until the last one
  is done or failed, at a lid close that may come days later. The wait then prints how each job
  ended with the end of its log, and the turn it wakes reports those results.
- A session whose wait no longer runs, such as after the app restarted, starts it again bare while
  a job it queued is still in the queue, which `fine-tune-queue status` shows.
