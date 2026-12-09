#!/usr/bin/env bash
# Rebuild HANDOFF.md from ledger.jsonl and the optional notes.md.
# Usage: render.sh <ledger-dir>
set -u
dir="${1:?ledger dir}"
log="$dir/ledger.jsonl"
out="$dir/HANDOFF.md"
[ -s "$log" ] || exit 0

recent="${LEDGER_RECENT:-8}"
notes="None yet. Run /ledger:handoff to write the next step, files and open decisions."
[ -s "$dir/notes.md" ] && notes=$(cat "$dir/notes.md")

last=$(tail -n 1 "$log")
{
  echo "# Handoff"
  echo
  echo "Written by Ledger on $(date -u +%Y-%m-%dT%H:%M:%SZ). Full log: .claude/ledger/ledger.jsonl"
  echo
  echo "## Notes"
  echo
  printf '%s\n' "$notes"
  echo
  echo "## Last checkpoint"
  echo
  printf '%s' "$last" | jq -r '
    "- When: \(.ts) (\(.event)\(if .trigger != "" then ", " + .trigger else "" end))",
    (if .agent_type != "" then "- Agent: \(.agent_type)" else empty end),
    (if .branch != "" then "- Git: \(.branch) @ \(.head), \(.dirty) uncommitted file(s)" else empty end),
    "- Last message: \(if .summary == "" then "(none)" else .summary end)"'
  echo
  echo "## Recent checkpoints"
  echo
  echo "| When (UTC) | Event | Agent | Summary |"
  echo "| --- | --- | --- | --- |"
  tail -n "$recent" "$log" | jq -rs '
    reverse[] |
    def cell: gsub("\\|"; "/") | .[0:120];
    "| \(.ts) | \(.event) | \(if .agent_type == "" then "main" else .agent_type end) | \(.summary | cell) |"'
} > "$out.tmp" && mv "$out.tmp" "$out"
