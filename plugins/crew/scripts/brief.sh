#!/usr/bin/env bash
# Crew brief. Runs on SubagentStart for crew agents. Gives the new agent the
# last few handoffs from .claude/crew/runs.jsonl, so each agent starts where the
# previous one stopped instead of re-reading everything.
# No set -u: bash 3.2 (macOS) treats empty arrays as unset.

command -v jq >/dev/null 2>&1 || exit 0

input=$(cat)
printf '%s' "$input" | jq -e 'type == "object"' >/dev/null 2>&1 || exit 0
agent=$(printf '%s' "$input" | jq -r '.agent_type // empty')
case "$agent" in
  crew:*) role=${agent#crew:} ;;
  *) exit 0 ;;
esac
cwd=$(printf '%s' "$input" | jq -r '.cwd // empty')
[ -n "$cwd" ] || cwd=$PWD
dir="${CREW_DIR:-$cwd/.claude/crew}"
count="${CREW_BRIEF_COUNT:-3}"
case "$count" in ''|*[!0-9]*) count=3 ;; esac

recent=""
if [ -f "$dir/runs.jsonl" ] && [ "$count" -gt 0 ]; then
  recent=$(tail -n 50 "$dir/runs.jsonl" | jq -rs --argjson n "$count" '
    map(select(type == "object" and .status != "no-handoff")) | .[-$n:] | reverse | .[] |
    "- \(.agent) (\(.status), \(.ts)): \(.summary | .[0:300]) Next: \(.next | .[0:200]) [\(.file)]"' 2>/dev/null)
fi

ctx="You are crew:$role. Your report must end with a '## Handoff' block (status, summary, changed, checks, next, risks); Crew will not let you stop without it."
if [ -n "$recent" ]; then
  ctx="$ctx
Latest crew handoffs, newest first (full text in .claude/crew/):
$recent"
fi

jq -n --arg c "$ctx" '{hookSpecificOutput: {hookEventName: "SubagentStart", additionalContext: $c}}'
exit 0
