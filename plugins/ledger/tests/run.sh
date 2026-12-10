#!/usr/bin/env bash
# Ledger hook tests. Plain bash + jq, no framework. Exit 1 on the first failure.
set -u
root="$(cd "$(dirname "$0")/.." && pwd)"
pass=0
fail() { echo "FAIL: $1" >&2; exit 1; }
ok() { pass=$((pass + 1)); echo "ok - $1"; }

proj=$(mktemp -d)
trap 'rm -rf "$proj"' EXIT
git -C "$proj" init -q -b main
git -C "$proj" -c user.email=t@t -c user.name=t commit -q --allow-empty -m init
led="$proj/.claude/ledger"

hook() { # event, extra-json
  jq -nc --arg cwd "$proj" --arg ev "$1" --argjson extra "${2:-{\}}" \
    '{session_id:"s1", transcript_path:"/tmp/t.jsonl", cwd:$cwd, hook_event_name:$ev} + $extra'
}

# 1. Stop writes an entry, HANDOFF.md and a .gitignore
out=$(hook Stop '{"last_assistant_message":"Wrote the parser.\n\nNext: tests.","stop_hook_active":false}' | "$root/scripts/checkpoint.sh"); rc=$?
[ $rc -eq 0 ] || fail "Stop exit code $rc"
[ -z "$out" ] || fail "Stop printed to stdout: $out"
[ "$(wc -l < "$led/ledger.jsonl" | tr -d ' ')" = 1 ] || fail "expected 1 ledger line"
jq -e '.event=="Stop" and .branch=="main" and .summary=="Wrote the parser. Next: tests."' "$led/ledger.jsonl" >/dev/null || fail "entry fields"
grep -q "Wrote the parser" "$led/HANDOFF.md" || fail "HANDOFF.md missing summary"
[ "$(cat "$led/.gitignore")" = "*" ] || fail ".gitignore not written"
ok "Stop checkpoints, writes HANDOFF.md and ignores the ledger in git"

# 2. stop_hook_active skips (no duplicate entry)
hook Stop '{"stop_hook_active":true,"last_assistant_message":"again"}' | "$root/scripts/checkpoint.sh" || fail "rc"
[ "$(wc -l < "$led/ledger.jsonl" | tr -d ' ')" = 1 ] || fail "stop_hook_active should skip"
ok "stop_hook_active re-entry is skipped"

# 3. SubagentStop records the agent type
hook SubagentStop '{"agent_id":"a7","agent_type":"reviewer","last_assistant_message":"Review done: 2 issues."}' | "$root/scripts/checkpoint.sh" || fail "rc"
tail -n 1 "$led/ledger.jsonl" | jq -e '.agent_type=="reviewer" and .agent_id=="a7"' >/dev/null || fail "agent fields"
grep -q "| reviewer |" "$led/HANDOFF.md" || fail "agent row missing"
ok "SubagentStop records the agent"

# 4. PreCompact logs the trigger and prints compaction instructions
out=$(hook PreCompact '{"trigger":"auto"}' | "$root/scripts/checkpoint.sh") || fail "rc"
echo "$out" | grep -q "HANDOFF.md" || fail "PreCompact instructions missing"
tail -n 1 "$led/ledger.jsonl" | jq -e '.trigger=="auto"' >/dev/null || fail "trigger"
ok "PreCompact logs the trigger and guides the summary"

# 5. Bad input never blocks
for bad in '' 'not json' '[1,2]'; do
  printf '%s' "$bad" | "$root/scripts/checkpoint.sh" 2>/dev/null; rc=$?
  [ $rc -eq 0 ] || fail "bad input '$bad' exit $rc"
done
ok "malformed input exits 0 and never blocks Claude"

# 6. Pipes in messages don't break the table; long messages are cut
long=$(printf 'x%.0s' $(seq 1 900))
hook Stop "{\"last_assistant_message\":\"a | b $long\"}" | "$root/scripts/checkpoint.sh" || fail "rc"
[ "$(tail -n 1 "$led/ledger.jsonl" | jq -r '.summary | length')" -le 600 ] || fail "summary not capped"
grep -q "| a / b" "$led/HANDOFF.md" || fail "pipe not escaped"
ok "summaries are capped and table-safe"

# 7. Log rotation
for _ in $(seq 1 6); do hook Stop '{"last_assistant_message":"r"}' | LEDGER_KEEP=5 "$root/scripts/checkpoint.sh"; done
[ "$(wc -l < "$led/ledger.jsonl" | tr -d ' ')" = 5 ] || fail "rotation"
ok "the log keeps the newest LEDGER_KEEP entries"

# 8. Notes from /ledger:handoff appear in HANDOFF.md
printf '**Next step**: run make test\n' > "$led/notes.md"
hook Stop '{"last_assistant_message":"Notes written."}' | "$root/scripts/checkpoint.sh" || fail "rc"
grep -q "run make test" "$led/HANDOFF.md" || fail "notes not rendered"
ok "handoff notes are rendered"

# 9. SessionStart injects valid JSON with the handoff
out=$(hook SessionStart '{"source":"startup"}' | "$root/scripts/inject.sh") || fail "rc"
echo "$out" | jq -e '.hookSpecificOutput.hookEventName=="SessionStart" and (.hookSpecificOutput.additionalContext | contains("run make test"))' >/dev/null || fail "inject JSON"
ok "SessionStart injects the handoff as additionalContext"

# 10. SessionStart with no ledger stays silent
empty=$(mktemp -d)
out=$(jq -nc --arg cwd "$empty" '{cwd:$cwd,hook_event_name:"SessionStart",source:"startup"}' | "$root/scripts/inject.sh"); rc=$?
rm -rf "$empty"
[ $rc -eq 0 ] && [ -z "$out" ] || fail "inject without ledger should be silent"
ok "SessionStart without a ledger prints nothing"

# 11. Status line warns at the threshold only
s=$(echo '{"context_window":{"used_percentage":42.7}}' | "$root/tools/ledger-statusline")
[ "$s" = "ctx 42%" ] || fail "statusline below threshold: $s"
s=$(echo '{"context_window":{"used_percentage":91}}' | "$root/tools/ledger-statusline")
echo "$s" | grep -q "near the limit" || fail "statusline warn: $s"
s=$(echo '{"context_window":{"used_percentage":null}}' | "$root/tools/ledger-statusline")
[ "$s" = "ctx 0%" ] || fail "statusline null: $s"
ok "status line warns at 90% and handles null early in a session"

# 12. claude-resume builds the prompt from the right entry
p=$("$root/tools/claude-resume" --print --dir "$proj") || fail "resume rc"
echo "$p" | grep -q "Notes written." || fail "resume main: $p"
p=$("$root/tools/claude-resume" --print --dir "$proj" --agent nobody 2>&1); rc=$?
[ $rc -ne 0 ] || fail "resume unknown agent should fail"
ok "claude-resume picks the last entry and refuses unknown agents"

# 13. A message-less PreCompact doesn't hide the last real message
hook Stop '{"last_assistant_message":"Added POST /todos. Next: PATCH /todos/:id."}' | "$root/scripts/checkpoint.sh" || fail "rc"
hook PreCompact '{"trigger":"auto"}' | "$root/scripts/checkpoint.sh" >/dev/null || fail "rc"
grep -q "none in this checkpoint. Latest before it (Stop" "$led/HANDOFF.md" || fail "HANDOFF fallback missing"
grep -q "Next: PATCH /todos/:id." "$led/HANDOFF.md" || fail "HANDOFF lost the message"
p=$("$root/tools/claude-resume" --print --dir "$proj") || fail "resume rc"
echo "$p" | grep -q "Next: PATCH /todos/:id." || fail "resume after PreCompact: $p"
ok "after PreCompact, HANDOFF.md and claude-resume keep the last real message"

# 14. Main-thread resume skips subagents; --agent picks that agent
hook SubagentStop '{"agent_type":"reviewer","last_assistant_message":"Missing an empty-title test."}' | "$root/scripts/checkpoint.sh" || fail "rc"
p=$("$root/tools/claude-resume" --print --dir "$proj") || fail "resume rc"
echo "$p" | grep -q "Next: PATCH" || fail "main resume took a subagent entry: $p"
p=$("$root/tools/claude-resume" --print --dir "$proj" --agent reviewer) || fail "resume rc"
echo "$p" | grep -q "empty-title test" || fail "agent resume: $p"
ok "claude-resume keeps main thread and agents apart"

# 15. A ledger with only message-less entries still renders and resumes
solo=$(mktemp -d)
jq -nc --arg cwd "$solo" '{cwd:$cwd,hook_event_name:"PreCompact",trigger:"manual"}' | "$root/scripts/checkpoint.sh" >/dev/null || fail "rc"
grep -q -- "- Last message: (none)" "$solo/.claude/ledger/HANDOFF.md" || fail "empty fallback"
"$root/tools/claude-resume" --print --dir "$solo" >/dev/null || fail "resume with no messages"
rm -rf "$solo"
ok "a ledger with no messages yet still renders and resumes"

echo "$pass tests passed"
