#!/usr/bin/env bash

# Claude Code hook for SessionStart. The desktop app starts Claude Code with
# the PATH of a login shell, and when reading one fails it falls back to a
# fixed list of folders, which leaves out what ~/.zshrc adds and puts the
# oldest nvm Node first. macOS's own login PATH holds /System/Cryptexes/App/
# usr/bin and that list does not, so in such a session this reads the PATH of
# a login shell and writes it to the env file that the Bash tool reads before
# each command. Mac only.

set -u
[ "$(uname)" = Darwin ] || exit 0
[ -n "${CLAUDE_ENV_FILE:-}" ] || exit 0
mark=/System/Cryptexes/App/usr/bin
case ":$PATH:" in *":$mark:"*) exit 0 ;; esac
login_path="$("${LOGIN_PATH_SHELL:-/bin/zsh}" -lic 'print -r -- "login-path:$PATH"' </dev/null 2>/dev/null | sed -n 's/^login-path://p' | tail -n 1)"
case ":$login_path:" in
  *":$mark:"*)
    printf 'export PATH=%q\n' "$login_path" >>"$CLAUDE_ENV_FILE"
    ;;
  *)
    command -v jq >/dev/null 2>&1 || exit 0
    jq -n --arg c "This session started with the desktop app's fallback PATH, which leaves out what ~/.zshrc adds and puts the oldest nvm Node first, and a login shell gave no better one. A command not found or the wrong Node version may come from that: run the tool by its full path, or start a new session." \
      '{hookSpecificOutput: {hookEventName: "SessionStart", additionalContext: $c}}'
    ;;
esac
exit 0
