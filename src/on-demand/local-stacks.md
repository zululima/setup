---
trigger: tool :: ^Bash$ :: (docker|podman)[ -]compose :: context
trigger: tool :: ^Bash$ :: (docker|podman) (container )?run :: context
---

# Local stacks

- Starting a local stack to debug is fine. Nothing may still be running when the turn ends:
  stop the project's container stack with the project's own stop command before the reply,
  every turn, even when the next turn will start it again, and say in the reply that it is
  stopped. A project memory that says to keep a stack up does not override this.
- A single container a session starts, such as with `docker run`, is gone when the turn ends too.
  The Bash tool's timeout kills the `docker` client and leaves the container running, and a shell
  that runs as a container's first process ignores the stop signal, so it holds up every later stop
  of all containers. Start it with `--rm`, `--init` and a `--name`, and remove it with
  `docker rm -f` and that name once its output is read, also after a timeout or an interrupt.
- A compose stack with fixed container names is one per machine, shared by every session of
  the repository and its worktrees. A stack another live session started stays that session's
  until its containers are down: ask it with SendMessage to say when they are, and run what
  needs no stack meanwhile. A notice sent before a start is not an ask, and a send result saying the
  message is not yet read is no answer.
