#!/usr/bin/env bash

# PreToolUse hook of agents/feed-reader.md, in that file's frontmatter and not
# in settings.json. The agent reads the user's LinkedIn feed in their own
# signed-in browser, and what a post says must not be able to make it do more
# than that. So this lets through only loading the feed, scrolling, looking,
# reading files, writing the list of posts it read, and the scripts that start
# the browser and close its tab. Exit 2 refuses a call, and every call it
# cannot read is refused too.

set -u

refuse() { echo "The feed reader only reads: $1" >&2; exit 2; }

command -v jq >/dev/null || refuse "jq is missing, so no call can be checked."
input=$(cat)
field() { jq -er "$1 // empty | strings" <<<"$input" 2>/dev/null; }
tool=$(field .tool_name) || refuse "the call names no tool."

posts="$HOME/.claude/dream/linkedin.jsonl"
number='[0-9]{1,12}'

case $tool in
  mcp__claude-in-chrome__navigate)
    [ "$(field .tool_input.url)" = https://www.linkedin.com/feed/ ] ||
      refuse "the one address it loads is https://www.linkedin.com/feed/."
    ;;
  mcp__claude-in-chrome__computer)
    case $(field .tool_input.action) in
      scroll | wait | screenshot | zoom) ;;
      *) refuse "it scrolls, waits and takes screenshots, and never clicks, types or hovers." ;;
    esac
    ;;
  mcp__claude-in-chrome__get_page_text | mcp__claude-in-chrome__read_page | \
    mcp__claude-in-chrome__tabs_context_mcp | mcp__claude-in-chrome__tabs_create_mcp | \
    mcp__claude-in-chrome__list_connected_browsers) ;;
  Write | Edit)
    [ "$(field .tool_input.file_path)" = "$posts" ] || refuse "the one file it writes is $posts."
    ;;
  Bash)
    command=$(field .tool_input.command) || refuse "the command is empty."
    command=${command//\~\//$HOME/}
    # ls and grep of the setup, with no character a shell would act on.
    [[ $command =~ ^(ls|grep)\ [A-Za-z0-9_./*=\"\'\ -]+$ ||
      $command == "$HOME/.claude/hooks/chrome-background.sh" ||
      $command =~ ^"$HOME"/\.claude/cookie-bridge/close-tabs(\ $number)+$ ||
      $command =~ ^sleep\ [0-9]{1,3}$ ||
      $command == "jq -s length $posts" || $command == "tail -n 60 $posts" ]] ||
      refuse "in Bash it runs only ls or grep in plain letters (-e for each word, no |), chrome-background.sh, close-tabs <tab id>, sleep <seconds>, jq -s length $posts or tail -n 60 $posts, each bare."
    ;;
  # The last two hand its result back, to a workflow and to a session.
  Read | Grep | Glob | ToolSearch | StructuredOutput | SubagentHandback) ;;
  *) refuse "$tool is not one of its tools." ;;
esac
exit 0
