#!/usr/bin/env bash
# Crew handoff check. Runs on SubagentStop, and on PreToolUse for SubagentHandback
# (the tool some Claude Code versions use to deliver a subagent's report).
# A crew agent may not finish until its report ends with a valid "## Handoff"
# block. Valid handoffs are saved to .claude/crew/handoffs/ and logged to
# .claude/crew/runs.jsonl, where the next crew agent picks them up.
# No set -u: bash 3.2 (macOS) treats empty arrays as unset.

command -v jq >/dev/null 2>&1 || { echo "crew: jq not found, handoff check skipped" >&2; exit 0; }

input=$(cat)
printf '%s' "$input" | jq -e 'type == "object"' >/dev/null 2>&1 || exit 0
field() { printf '%s' "$input" | jq -r "$1 // empty"; }

agent=$(field .agent_type)
case "$agent" in
  crew:*) role=${agent#crew:} ;;
  *) exit 0 ;;
esac
event=$(field .hook_event_name)
agent_id=$(field .agent_id)
cwd=$(field .cwd)
[ -n "$cwd" ] || cwd=$PWD
dir="${CREW_DIR:-$cwd/.claude/crew}"

if [ "$event" = PreToolUse ]; then
  [ "$(field .tool_name)" = SubagentHandback ] || exit 0
  message=$(field .tool_input.message)
else
  message=$(field .last_assistant_message)
fi

# Pull "key: value" lines out of the block under a "## Handoff" heading.
# The block ends at the next heading or the end of the message.
parse() {
  printf '%s\n' "$1" | awk '
    { line = $0; sub(/\r$/, "", line); gsub(/\*\*/, "", line) }
    line ~ /^[ \t]*#+[ \t]*[Hh][Aa][Nn][Dd][Oo][Ff][Ff][ \t]*:?[ \t]*$/ { inb = 1; delete seen; out = ""; next }
    !inb { next }
    line ~ /^[ \t]*#/ { inb = 0; next }
    {
      sub(/^[ \t]*[-*][ \t]+/, "", line)
      if (match(line, /^[A-Za-z]+[ \t]*:/)) {
        k = tolower(substr(line, 1, RLENGTH)); sub(/[ \t]*:$/, "", k)
        v = substr(line, RLENGTH + 1); sub(/^[ \t]+/, "", v); sub(/[ \t]+$/, "", v)
        if (!(k in seen)) { seen[k] = 1; out = out k "\t" v "\n" }
      }
    }
    END { printf "%s", out }'
}

get() { printf '%s\n' "$parsed" | awk -F '\t' -v k="$1" '$1 == k { sub(/^[^\t]*\t/, ""); print; exit }'; }

parsed=$(parse "$message")
missing=""
for k in status summary changed checks next; do
  [ -n "$(get "$k")" ] || missing="$missing $k"
done
status=$(get status | tr '[:upper:]' '[:lower:]')
bad_status=0
case "$status" in
  done|partial|blocked|"") ;;
  *) bad_status=1 ;;
esac

already_logged() {
  [ -n "$agent_id" ] && [ -f "$dir/runs.jsonl" ] &&
    jq -e --arg id "$agent_id" 'select(.agent_id == $id and .status != "no-handoff")' "$dir/runs.jsonl" >/dev/null 2>&1
}

ensure_dir() {
  if [ ! -d "$dir/handoffs" ]; then
    mkdir -p "$dir/handoffs" || { echo "crew: cannot create $dir/handoffs" >&2; return 1; }
    # Handoffs quote agent output, so keep them out of git unless the user opts in.
    [ -f "$dir/.gitignore" ] || printf '*\n' > "$dir/.gitignore"
  fi
}

log_run() { # status summary next file
  jq -nc --arg ts "$(date -u +%Y-%m-%dT%H:%M:%SZ)" --arg agent "$role" --arg id "$agent_id" \
    --arg status "$1" --arg summary "$2" --arg next "$3" --arg file "$4" \
    '{ts:$ts, agent:$agent, agent_id:$id, status:$status, summary:$summary, next:$next, file:$file}' \
    >> "$dir/runs.jsonl"
}

record() {
  ensure_dir || return 0
  local stamp file
  stamp=$(date -u +%Y%m%d-%H%M%S)
  file="handoffs/$stamp-$role-${agent_id:-x}.md"
  file=$(printf '%s' "$file" | tr -c 'A-Za-z0-9._/\n-' '_')
  {
    printf '# %s handoff\n\n' "$role"
    printf -- '- time: %s\n- agent id: %s\n\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "${agent_id:-unknown}"
    for k in status summary changed checks next risks; do
      printf '%s: %s\n' "$k" "$(get "$k")"
    done
  } > "$dir/$file"
  log_run "$status" "$(get summary)" "$(get next)" "$file"
}

format_hint="End your report with a block that starts with the heading '## Handoff' and has one line each for status (done, partial or blocked), summary, changed (files or none), checks (what you ran or none), next (the next action and which crew role) and risks (or none)."

if [ -z "$missing" ] && [ $bad_status = 0 ]; then
  already_logged || record
  exit 0
fi

problem="the handoff block is missing"
[ -n "$parsed" ] && problem="the handoff is missing:$missing"
[ $bad_status = 1 ] && problem="status must be done, partial or blocked, not '$status'"

if [ "$event" = PreToolUse ]; then
  jq -n --arg r "Crew: $role can't hand back yet: $problem. $format_hint" '{
    hookSpecificOutput: { hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: $r }
  }'
  exit 0
fi

# SubagentStop. A report already delivered through SubagentHandback counts.
already_logged && exit 0

# Already asked once and still no handoff: let it stop, but log the gap so it shows.
if [ "$(field .stop_hook_active)" = "true" ]; then
  ensure_dir && log_run "no-handoff" "" "" ""
  echo "crew: $role stopped without a valid handoff ($problem)" >&2
  exit 0
fi

jq -n --arg r "Crew: before you stop, $problem. $format_hint" '{decision: "block", reason: $r}'
exit 0
