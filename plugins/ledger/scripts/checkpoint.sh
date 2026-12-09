#!/usr/bin/env bash
# Ledger checkpoint. Runs on Stop, SubagentStop and PreCompact.
# Appends one JSON line to .claude/ledger/ledger.jsonl and rebuilds HANDOFF.md.
# It never blocks Claude: every failure path exits 0 with a note on stderr.
set -u

command -v jq >/dev/null 2>&1 || { echo "ledger: jq not found, checkpoint skipped" >&2; exit 0; }

input=$(cat)
if ! printf '%s' "$input" | jq -e 'type == "object"' >/dev/null 2>&1; then
  echo "ledger: hook input was not a JSON object, checkpoint skipped" >&2
  exit 0
fi

field() { printf '%s' "$input" | jq -r "$1 // empty"; }

event=$(field .hook_event_name)
cwd=$(field .cwd)
[ -n "$cwd" ] || cwd=$PWD

# Another Stop hook already asked Claude to keep going; this turn was logged once.
[ "$(field .stop_hook_active)" = "true" ] && exit 0

dir="${LEDGER_DIR:-$cwd/.claude/ledger}"
if [ ! -d "$dir" ]; then
  mkdir -p "$dir" || { echo "ledger: cannot create $dir" >&2; exit 0; }
  # The ledger holds assistant messages, so keep it out of git unless the user opts in.
  printf '*\n' > "$dir/.gitignore"
fi

branch="" head="" dirty=0
if git -C "$cwd" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  branch=$(git -C "$cwd" rev-parse --abbrev-ref HEAD 2>/dev/null || true)
  head=$(git -C "$cwd" rev-parse --short HEAD 2>/dev/null || true)
  dirty=$(git -C "$cwd" status --porcelain 2>/dev/null | wc -l | tr -d ' ')
fi

max="${LEDGER_SUMMARY_CHARS:-600}"
entry=$(printf '%s' "$input" | jq -c \
  --arg ts "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
  --arg branch "$branch" --arg head "$head" --argjson dirty "${dirty:-0}" \
  --argjson max "$max" '
  {
    ts: $ts,
    event: (.hook_event_name // "unknown"),
    session_id: (.session_id // ""),
    agent_id: (.agent_id // ""),
    agent_type: (.agent_type // ""),
    trigger: (.trigger // ""),
    branch: $branch,
    head: $head,
    dirty: $dirty,
    summary: ((.last_assistant_message // "") | gsub("\\s+"; " ") | ltrimstr(" ") | .[0:$max])
  }') || { echo "ledger: could not build entry" >&2; exit 0; }

log="$dir/ledger.jsonl"
printf '%s\n' "$entry" >> "$log"

# Keep the log bounded.
keep="${LEDGER_KEEP:-500}"
if [ "$(wc -l < "$log" | tr -d ' ')" -gt "$keep" ]; then
  tail -n "$keep" "$log" > "$log.tmp" && mv "$log.tmp" "$log"
fi

"$(dirname "$0")/render.sh" "$dir" || echo "ledger: HANDOFF.md not rebuilt" >&2

# PreCompact: plain stdout becomes instructions for the compaction summary.
if [ "$event" = "PreCompact" ]; then
  echo "Keep the current goal, the exact next step, files being edited and open decisions. The full checkpoint history is in .claude/ledger/HANDOFF.md, so older detail can be summarised briefly."
fi
exit 0
