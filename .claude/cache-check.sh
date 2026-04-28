#!/bin/bash
INPUT=$(cat)
[[ "$INPUT" =~ \"session_id\":\"([^\"]+)\" ]] && SESSION_ID="${BASH_REMATCH[1]}"
[ -z "$SESSION_ID" ] && exit 0

STATE_FILE="/tmp/claude-cache-state-${SESSION_ID}"
WARNED_FILE="/tmp/claude-cache-warned-${SESSION_ID}"

# If we already warned recently (within 60s), this is a re-submit — let it through
if read -r WARNED_TS < "$WARNED_FILE" 2>/dev/null && [ -n "$WARNED_TS" ]; then
    SINCE_WARN=$(( $(date +%s) - WARNED_TS ))
    if [ "$SINCE_WARN" -ge 0 ] && [ "$SINCE_WARN" -lt 60 ]; then
        exit 0
    fi
fi

read -r LAST_API_TS < "$STATE_FILE" 2>/dev/null || exit 0
[ -z "$LAST_API_TS" ] && exit 0

CACHE_TTL=300
ELAPSED=$(( $(date +%s) - LAST_API_TS ))

if [ "$ELAPSED" -ge "$CACHE_TTL" ]; then
    if [ "$ELAPSED" -ge 3600 ]; then
        TIME_STR="$((ELAPSED/3600))h $((ELAPSED%3600/60))m"
    elif [ "$ELAPSED" -ge 60 ]; then
        TIME_STR="$((ELAPSED/60))m $((ELAPSED%60))s"
    else
        TIME_STR="${ELAPSED}s"
    fi
    date +%s > "$WARNED_FILE"
    echo "Cache likely expired (idle ${TIME_STR}). Continuing will re-cache the full conversation." >&2
    echo "  -> Re-submit to continue anyway" >&2
    exit 2
fi
exit 0
