#!/bin/bash
# Pure bash — no python, no jq — to stay under the 300ms debounce window.
# ONLY reads the timestamp from state file; hooks write it.

INPUT=$(cat)
[[ "$INPUT" =~ \"session_id\":\"([^\"]+)\" ]] && SESSION_ID="${BASH_REMATCH[1]}"

if [ -z "$SESSION_ID" ]; then
    echo "Time to cache expiry: --:--"
    exit 0
fi

STATE_FILE="/tmp/claude-cache-state-${SESSION_ID}"

if ! read -r LAST_API_TS < "$STATE_FILE" 2>/dev/null || [ -z "$LAST_API_TS" ]; then
    echo "Time to cache expiry: --:--"
    exit 0
fi

CACHE_TTL=300
ELAPSED=$(( $(date +%s) - LAST_API_TS ))

GREEN='\033[32m'
YELLOW='\033[33m'
RED='\033[31m'
RESET='\033[0m'

if [ "$ELAPSED" -ge "$CACHE_TTL" ]; then
    OVER=$((ELAPSED - CACHE_TTL))
    if [ "$OVER" -ge 3600 ]; then
        printf "${RED}CACHE EXPIRED (%dh %dm ago)${RESET}\n" $((OVER/3600)) $(((OVER%3600)/60))
    elif [ "$OVER" -ge 60 ]; then
        printf "${RED}CACHE EXPIRED (%dm %ds ago)${RESET}\n" $((OVER/60)) $((OVER%60))
    else
        printf "${RED}CACHE EXPIRED (%ds ago)${RESET}\n" "$OVER"
    fi
else
    REMAINING=$((CACHE_TTL - ELAPSED))
    if [ "$REMAINING" -gt 180 ]; then
        COLOR=$GREEN
    elif [ "$REMAINING" -gt 30 ]; then
        COLOR=$YELLOW
    else
        COLOR=$RED
    fi
    printf "${COLOR}Time to cache expiry: %d:%02d${RESET}\n" $((REMAINING/60)) $((REMAINING%60))
fi
