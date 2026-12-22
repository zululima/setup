#!/usr/bin/env bash

# Claude Code PreCompact hook. The desktop app builds the next-step box from a
# side question it asks once a turn ends, and drops the answer after 10
# seconds. In a chat just under the auto-compact limit that question itself
# passes the limit, and compacting first takes longer than that, so the box
# never shows. This holds the compaction for the side question alone, which
# carries an agent id and no agent type. The chat's own compaction has no
# agent id and a subagent's names its type, so both run as before.

set -u

command -v jq >/dev/null 2>&1 || exit 0
jq -e '.trigger == "auto" and (.agent_id // "") != "" and (.agent_type // "") == ""' >/dev/null 2>&1 || exit 0

echo "Held: a side question is answered before the chat is compacted." >&2
exit 2
