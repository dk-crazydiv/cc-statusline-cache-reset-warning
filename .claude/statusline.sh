#!/bin/bash
# Pure bash — no python, no jq — to stay under the 300ms debounce window.
# Order: cache timer | model | dir-basename (git-branch)

INPUT=$(cat)

[[ "$INPUT" =~ \"session_id\":\"([^\"]+)\" ]] && SESSION_ID="${BASH_REMATCH[1]}"
[[ "$INPUT" =~ \"display_name\":\"([^\"]+)\" ]] && MODEL_NAME="${BASH_REMATCH[1]}"
[[ "$INPUT" =~ \"current_dir\":\"([^\"]+)\" ]] && CUR_DIR="${BASH_REMATCH[1]}"
[[ -z "$CUR_DIR" && "$INPUT" =~ \"cwd\":\"([^\"]+)\" ]] && CUR_DIR="${BASH_REMATCH[1]}"
[[ "$INPUT" =~ \"output_style\":\{\"name\":\"([^\"]+)\" ]] && STYLE="${BASH_REMATCH[1]}"

DIR_BASENAME="${CUR_DIR##*/}"

CYAN='\033[36m'
BLUE='\033[34m'
MAGENTA='\033[35m'
DIM='\033[2m'
GREEN='\033[32m'
YELLOW='\033[33m'
RED='\033[31m'
RESET='\033[0m'

# Walk up from CUR_DIR to find a .git and read HEAD — pure bash, no fork.
find_branch() {
    local d="$1" head_content gitdir
    while [ -n "$d" ] && [ "$d" != "/" ]; do
        if [ -d "$d/.git" ] && [ -f "$d/.git/HEAD" ]; then
            read -r head_content < "$d/.git/HEAD"
        elif [ -f "$d/.git" ]; then
            read -r _ gitdir < "$d/.git"
            [ -f "$gitdir/HEAD" ] && read -r head_content < "$gitdir/HEAD"
        fi
        if [ -n "$head_content" ]; then
            if [[ "$head_content" == ref:* ]]; then
                printf '%s' "${head_content##*/}"
            else
                printf '%s' "${head_content:0:7}"
            fi
            return 0
        fi
        d="${d%/*}"
    done
    return 1
}

BRANCH=$(find_branch "$CUR_DIR")

render_cache() {
    if [ -z "$SESSION_ID" ]; then
        echo "Time to cache expiry: --:--"
        return
    fi
    local STATE_FILE="/tmp/claude-cache-state-${SESSION_ID}"
    local LAST_API_TS=""
    [ -r "$STATE_FILE" ] && read -r LAST_API_TS < "$STATE_FILE"
    if [ -z "$LAST_API_TS" ]; then
        echo "Time to cache expiry: --:--"
        return
    fi

    local CACHE_TTL=300
    local ELAPSED=$(( $(date +%s) - LAST_API_TS ))

    if [ "$ELAPSED" -ge "$CACHE_TTL" ]; then
        local OVER=$((ELAPSED - CACHE_TTL))
        if [ "$OVER" -ge 3600 ]; then
            printf "${RED}CACHE EXPIRED (%dh %dm ago)${RESET}" $((OVER/3600)) $(((OVER%3600)/60))
        elif [ "$OVER" -ge 60 ]; then
            printf "${RED}CACHE EXPIRED (%dm %ds ago)${RESET}" $((OVER/60)) $((OVER%60))
        else
            printf "${RED}CACHE EXPIRED (%ds ago)${RESET}" "$OVER"
        fi
    else
        local REMAINING=$((CACHE_TTL - ELAPSED))
        local COLOR
        if [ "$REMAINING" -gt 180 ]; then
            COLOR=$GREEN
        elif [ "$REMAINING" -gt 30 ]; then
            COLOR=$YELLOW
        else
            COLOR=$RED
        fi
        printf "${COLOR}Time to cache expiry: %d:%02d${RESET}" $((REMAINING/60)) $((REMAINING%60))
    fi
}

SEP=" ${DIM}|${RESET} "
OUT=$(render_cache)
[ -n "$MODEL_NAME" ] && OUT+="${SEP}${CYAN}${MODEL_NAME}${RESET}"
if [ -n "$DIR_BASENAME" ]; then
    DIR_PART="${BLUE}${DIR_BASENAME}${RESET}"
    [ -n "$BRANCH" ] && DIR_PART+=" ${MAGENTA}(${BRANCH})${RESET}"
    OUT+="${SEP}${DIR_PART}"
fi
[ -n "$STYLE" ] && [ "$STYLE" != "default" ] && OUT+=" ${DIM}[${STYLE}]${RESET}"

printf "%b\n" "$OUT"
