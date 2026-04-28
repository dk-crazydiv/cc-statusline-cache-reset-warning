#!/bin/bash
INPUT=$(cat)
[[ "$INPUT" =~ \"session_id\":\"([^\"]+)\" ]] && SESSION_ID="${BASH_REMATCH[1]}"
[ -n "$SESSION_ID" ] && date +%s > "/tmp/claude-cache-state-${SESSION_ID}"
