# Claude Code Cache Expiry Warning - cc-statusline-cache-reset-warning

Claude Code uses prompt caching under the hood, which has a **5-minute TTL** currently (i think). When working on multiple tabs in parallel, I had no way to tell if my cache was still warm or not, so I put together some bash hooks that show a countdown in the status line and warn me before I submit a prompt into a potentially expired cache, giving a choice to maybe start fresh instead of recaching a long conversation (Claude code currently passively nudges you to start a new conversation when the cache expires, but I wanted something more proactive).

---

## What it looks like

**Status line** — color-coded countdown in the terminal footer:

| Plenty of time | Getting close | About to expire | Expired |
|:-:|:-:|:-:|:-:|
| ![green](screenshots/enough_time.png) | ![yellow](screenshots/medium_time.png) | ![red](screenshots/very_less_time.png) | ![expired](screenshots/expired_time.png) |

**Expiry warning** — blocks prompt submission when cache has expired:

![blocked](screenshots/block1.png)
![warning details](screenshots/block2.png)

Re-submit the same prompt to proceed. The timer resets after the next response:

![timer reset](screenshots/success_reset.png)

---

## Quick start

### 1. Copy the scripts

```bash
# Project-level (this repo only)
cp -r .claude/statusline.sh .claude/on-stop.sh .claude/on-tool.sh .claude/cache-check.sh your-project/.claude/

# Or user-level (all projects)
cp .claude/statusline.sh .claude/on-stop.sh .claude/on-tool.sh .claude/cache-check.sh ~/.claude/
```

### 2. Add to your settings

Add to `.claude/settings.local.json` (project) or `~/.claude/settings.json` (global):

```json
{
  "hooks": {
    "Stop": [
      {
        "hooks": [
          {
            "type": "command",
            "command": "bash /path/to/.claude/on-stop.sh"
          }
        ]
      }
    ],
    "PostToolUse": [
      {
        "hooks": [
          {
            "type": "command",
            "command": "bash /path/to/.claude/on-tool.sh",
            "timeout": 5
          }
        ]
      }
    ],
    "UserPromptSubmit": [
      {
        "hooks": [
          {
            "type": "command",
            "command": "bash /path/to/.claude/cache-check.sh"
          }
        ]
      }
    ]
  },
  "statusLine": {
    "type": "command",
    "command": "bash /path/to/.claude/statusline.sh",
    "refreshInterval": 1
  }
}
```

Replace `/path/to/` with the actual path to your scripts.

### 3. Restart Claude Code

Settings and hooks load at session start.

> **Note:** Live countdown ticking requires **Claude Code >= 2.1.97** (`refreshInterval` support). Older versions still show the timer on events and the expiry warning works regardless.

---

## How it works

```
                                     ┌──────────────────┐
                                     │   Claude Code    │
                                     └──┬──────┬──────┬─┘
                                        │      │      │
                              Stop hook │      │      │ PostToolUse hook
                                        │      │      │
                                        v      │      v
                              ┌─────────────┐  │  ┌─────────────┐
                              │ on-stop.sh  │  │  │ on-tool.sh  │
                              └──────┬──────┘  │  └──────┬──────┘
                                     │         │         │
                  writes timestamp   │         │         │  writes timestamp
                                     v         │         v
                              ┌────────────────────────────┐
                              │  /tmp/claude-cache-state-  │
                              │  <session_id>              │
                              └─────┬──────────────┬───────┘
                                    │              │
                         reads      │              │  reads
                                    v              v
                              ┌──────────┐   ┌──────────────┐
                              │statusline│   │cache-check.sh│
                              │.sh       │   │(prompt hook) │
                              └──────────┘   └──────────────┘
```

| File | Hook | Purpose |
|------|------|---------|
| `statusline.sh` | Status line | Live countdown in the terminal footer |
| `on-stop.sh` | `Stop` | Records timestamp when Claude finishes responding |
| `on-tool.sh` | `PostToolUse` | Records timestamp during tool use (keeps timer accurate during long turns) |
| `cache-check.sh` | `UserPromptSubmit` | Warns and blocks if cache has expired; re-submit to bypass |

All scripts share a state file at `/tmp/claude-cache-state-<session_id>` — a single unix timestamp updated on every API call.

**Why two timestamp hooks?** The `Stop` hook fires when Claude finishes a complete response. But during long agentic turns with many tool calls, `Stop` hasn't fired yet. The `PostToolUse` hook keeps the timer accurate while Claude is actively working.

---

## Customization

**TTL threshold** — Edit `CACHE_TTL=300` in `statusline.sh` and `cache-check.sh` (value in seconds).

**Color thresholds** — In `statusline.sh`: green > 3min, yellow 30s–3min, red < 30s.

**Non-blocking mode** — To warn without blocking, change `cache-check.sh` to exit 0 and output context:

```bash
echo '{"hookSpecificOutput":{"hookEventName":"UserPromptSubmit","additionalContext":"[Cache expired]"}}'
exit 0
```

---

## Cache cost reference

Cached reads are ~8-10x cheaper than full-price input tokens. When the cache expires, your next request re-caches the entire conversation context at full price. The longer the conversation, the more it stings.

---

## Performance

All scripts use pure bash with `[[ =~ ]]` regex matching — no external tools for JSON parsing, no `python3`, no `jq`. Each invocation completes in ~5ms, well under the 300ms debounce window.

## License

MIT
