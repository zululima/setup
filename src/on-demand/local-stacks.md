---
trigger: tool :: ^Bash$ :: (docker|podman)[ -]compose :: context
trigger: tool :: ^Bash$ :: (docker|podman) (container )?run :: context
trigger: tool :: ^Bash$ :: setpgrp; :: context
trigger: tool :: ^Bash$ :: (npx|pnpx|bunx|uvx)( -y| --yes)? [^ ;|&]*mcp|method\\":\\"initialize|(npm|pnpm|yarn|bun) (run )?(dev|start|serve|preview)([^[:alnum:]:_-]|$)|-m http\.server :: block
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
- A server a session starts to test it, such as an MCP server through `npx` or a dev server, is
  stopped before the turn ends together with every process it started. A time limit, such as
  `perl -e 'alarm 50; exec @ARGV'`, or a `kill` of the launcher ends the launcher alone, and the
  server it started runs on with no parent. So the server starts in a process group of its own,
  `perl -e 'setpgrp; exec @ARGV' <command> & g=$!`, and `kill -- -$g` ends the whole group.
- The session then checks that nothing of that server is left: `kill -0 -- -$g` says `no such
  process`. `operation not permitted` means that it still runs and that the sandbox keeps a later
  command from stopping it, so the stop stands in the command that started it, or runs with the
  sandbox off. `ps` and `pgrep` fail in the sandbox, so no output from them shows nothing, and a
  search for the launcher's name misses a server that runs under another: `npx @scope/mcp` leaves
  `node .../.bin/mcp`.
