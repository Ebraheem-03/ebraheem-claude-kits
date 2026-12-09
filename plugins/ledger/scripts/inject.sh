#!/usr/bin/env bash
# SessionStart: hand the new session the latest HANDOFF.md as context.
set -u
command -v jq >/dev/null 2>&1 || exit 0

input=$(cat)
cwd=$(printf '%s' "$input" | jq -r '.cwd // empty' 2>/dev/null)
[ -n "$cwd" ] || cwd=$PWD
handoff="${LEDGER_DIR:-$cwd/.claude/ledger}/HANDOFF.md"
[ -s "$handoff" ] || exit 0

cap="${LEDGER_INJECT_CHARS:-8000}"
body=$(head -c "$cap" "$handoff")

jq -n --arg body "$body" '{
  hookSpecificOutput: {
    hookEventName: "SessionStart",
    additionalContext: ("Ledger handoff from earlier sessions in this project. Use it to pick up where the last session stopped; check it against the code before relying on it.\n\n" + $body)
  }
}'
