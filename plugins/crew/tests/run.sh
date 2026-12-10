#!/usr/bin/env bash
# Crew tests: agent definitions, scope limits, handoff checks and briefs.
# Plain bash + jq. Runs under bash 3.2 (macOS /bin/bash) and bash 5.
# check() evals its condition later, so single-quoted $vars are intended.
# shellcheck disable=SC2016,SC2034
set -u
root="$(cd "$(dirname "$0")/.." && pwd)"
scope="$root/scripts/scope.sh"
handoff="$root/scripts/handoff.sh"
brief="$root/scripts/brief.sh"
pass=0 failures=0
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

ok() { pass=$((pass + 1)); }
bad() { failures=$((failures + 1)); echo "FAIL: $1" >&2; }
check() { if eval "$2"; then ok; else bad "$1"; fi; }

# ---------- Agent definitions ----------
fm() { awk -v k="$2" 'NR == 1 && $0 != "---" { exit } NR > 1 && $0 == "---" { exit } index($0, k ": ") == 1 { sub("^" k ": ", ""); print; exit }' "$root/agents/$1.md"; }
roster="scout planner researcher builder tester reviewer security scribe"
n=0
for a in $roster; do
  n=$((n + 1))
  f="$root/agents/$a.md"
  check "$a.md exists" '[ -f "$f" ]'
  check "$a name matches file" '[ "$(fm "$a" name)" = "$a" ]'
  check "$a has a description" '[ -n "$(fm "$a" description)" ]'
  check "$a lists its tools" '[ -n "$(fm "$a" tools)" ]'
  check "$a ends with the handoff format" 'grep -q "^## Handoff" "$f" && grep -q "^status: done | partial | blocked" "$f"'
done
check "eight agents in the roster" '[ $n -eq 8 ] && [ "$(ls "$root/agents" | wc -l | tr -d " ")" -eq 8 ]'
expect_tools() { ea=$1 ew=$2; check "$ea tools are exactly: $ew" '[ "$(fm "$ea" tools)" = "$ew" ]'; }
expect_tools scout "Read, Grep, Glob"
expect_tools planner "Read, Grep, Glob"
expect_tools researcher "WebSearch, WebFetch, Read, Grep, Glob"
expect_tools builder "Read, Edit, Write, Bash, Grep, Glob"
expect_tools tester "Read, Edit, Write, Bash, Grep, Glob"
expect_tools reviewer "Read, Grep, Glob, Bash"
expect_tools security "Read, Grep, Glob, Bash"
expect_tools scribe "Read, Edit, Write, Grep, Glob"
expect_model() { ea=$1 ew=$2; check "$ea runs on $ew" '[ "$(fm "$ea" model)" = "$ew" ]'; }
expect_model scout haiku; expect_model scribe haiku
expect_model researcher sonnet; expect_model builder sonnet; expect_model tester sonnet
expect_model planner opus; expect_model reviewer opus; expect_model security opus
for a in scout planner researcher reviewer security; do
  check "$a cannot edit (no Edit or Write in tools)" '! fm "$a" tools | grep -Eq "Edit|Write"'
done

# ---------- Scope ----------
call() { # agent tool input-json
  jq -nc --arg a "$1" --arg t "$2" --argjson i "$3" '{hook_event_name:"PreToolUse", agent_type:$a, tool_name:$t, tool_input:$i}' | "$BASH" "$scope"
}
denied() { printf '%s' "$1" | jq -e '.hookSpecificOutput.permissionDecision == "deny"' >/dev/null 2>&1; }
expect_deny() { local out; out=$(call "$1" "$2" "$3"); if denied "$out"; then ok; else bad "should deny: $1 $2 $3"; fi; }
expect_pass() { local out; out=$(call "$1" "$2" "$3"); if [ -z "$out" ]; then ok; else bad "should pass: $1 $2 $3 -> $out"; fi; }
fp() { jq -nc --arg p "$1" '{file_path:$p}'; }
cmd() { jq -nc --arg c "$1" '{command:$c}'; }

for a in scout planner researcher reviewer security; do
  expect_deny "crew:$a" Edit "$(fp src/app.py)"
  expect_deny "crew:$a" Write "$(fp notes.md)"
done
expect_deny crew:scout Bash "$(cmd 'ls')"
expect_deny crew:planner Bash "$(cmd 'git status')"
expect_deny crew:researcher Bash "$(cmd 'curl https://example.com')"

# Reviewer and Security: read-only git and ls only.
for c in 'git diff' 'git diff main...HEAD' 'git --no-pager log --oneline -20' 'git -C ../app show HEAD~1' 'git status' 'git blame src/app.py' 'git grep -n TODO' 'git ls-files' 'ls -la src'; do
  expect_pass crew:reviewer Bash "$(cmd "$c")"
  expect_pass crew:security Bash "$(cmd "$c")"
done
for c in 'git commit -am fix' 'git push' 'git checkout -- .' 'git diff > out.patch' 'git log | head' 'git status; rm -rf build' 'git diff && make' 'cat src/app.py' 'npm test' 'git show $(git rev-parse HEAD)' 'git -C' 'rm -rf dist'; do
  expect_deny crew:reviewer Bash "$(cmd "$c")"
  expect_deny crew:security Bash "$(cmd "$c")"
done

# Tester: test files only.
for p in tests/test_app.py src/pkg/tests/helpers.py test/unit.js __tests__/App.tsx spec/models/user_spec.rb pkg/server_test.go src/app.test.ts web/button.spec.js /repo/conftest.py tests/fixtures/data.json src/test_utils.py app/src/test/java/AppTest.java; do
  expect_pass crew:tester Edit "$(fp "$p")"
done
for p in src/app.py src/app.ts README.md package.json pkg/server.go src/contest.py src/latest.py; do
  expect_deny crew:tester Write "$(fp "$p")"
done
expect_pass crew:tester Bash "$(cmd 'pytest -q')"

# Scribe: docs only, no shell.
for p in README.md docs/setup.md docs/img/flow.svg CHANGELOG CHANGELOG.md guide.rst notes.txt manual.adoc; do
  expect_pass crew:scribe Edit "$(fp "$p")"
done
for p in src/app.py package.json Makefile .github/workflows/ci.yml; do
  expect_deny crew:scribe Write "$(fp "$p")"
done
expect_deny crew:scribe Bash "$(cmd 'ls')"

# Builder and anything outside the crew are left alone.
expect_pass crew:builder Edit "$(fp src/app.py)"
expect_pass crew:builder Bash "$(cmd 'npm run build && npm test')"
expect_pass "" Write "$(fp src/app.py)"
expect_pass Explore Edit "$(fp src/app.py)"
expect_pass my-plugin:reviewer Bash "$(cmd 'git push')"
out=$(printf 'not json' | "$BASH" "$scope"); check "scope ignores bad input" '[ -z "$out" ]'
out=$(call crew:tester Edit "$(fp src/app.py)" | jq -r '.hookSpecificOutput.permissionDecisionReason')
check "scope reason names the role and the next step" 'case "$out" in "Crew: tester can only edit test files"*Builder*) true ;; *) false ;; esac'

# ---------- Handoff ----------
good='Fixed the date parser.

## Handoff
status: done
summary: Parser now accepts ISO week dates.
changed: src/dates.py
checks: pytest -q, 41 passed
next: tester should add week-53 cases
risks: none'

stop() { # agent message [stop_hook_active] [agent_id]
  jq -nc --arg a "$1" --arg m "$2" --arg s "${3:-false}" --arg id "${4:-ag1}" --arg cwd "$work/proj" \
    '{hook_event_name:"SubagentStop", agent_type:$a, agent_id:$id, cwd:$cwd, stop_hook_active:($s == "true"), last_assistant_message:$m}' | "$BASH" "$handoff"
}
handback() { # agent message agent_id
  jq -nc --arg a "$1" --arg m "$2" --arg id "$3" --arg cwd "$work/proj" \
    '{hook_event_name:"PreToolUse", tool_name:"SubagentHandback", agent_type:$a, agent_id:$id, cwd:$cwd, tool_input:{message:$m}}' | "$BASH" "$handoff"
}
blocked() { printf '%s' "$1" | jq -e '.decision == "block"' >/dev/null 2>&1; }
runs="$work/proj/.claude/crew/runs.jsonl"
mkdir -p "$work/proj"

out=$(stop crew:builder "$good" false b1)
check "valid handoff lets the agent stop" '[ -z "$out" ]'
check "valid handoff is logged" '[ -f "$runs" ] && [ "$(jq -r .agent "$runs")" = builder ] && [ "$(jq -r .status "$runs")" = done ]'
f=$(jq -r .file "$runs" | head -1)
check "handoff file is written" '[ -f "$work/proj/.claude/crew/$f" ] && grep -q "^next: tester should add week-53 cases" "$work/proj/.claude/crew/$f"'
check "crew folder is gitignored" '[ "$(cat "$work/proj/.claude/crew/.gitignore")" = "*" ]'

out=$(stop crew:builder "$good" false b1)
check "the same agent run is logged once" '[ -z "$out" ] && [ "$(wc -l < "$runs" | tr -d " ")" -eq 1 ]'

out=$(stop crew:scout "All done, nothing more to say." false s1)
check "missing handoff blocks the stop" 'blocked "$out"'
check "block reason explains the format" 'printf "%s" "$out" | jq -r .reason | grep -q "## Handoff"'

partial='## Handoff
status: done
summary: Mapped the repo.
changed: none'
out=$(stop crew:scout "$partial" false s2)
check "incomplete handoff blocks and names missing fields" 'blocked "$out" && printf "%s" "$out" | jq -r .reason | grep -q "checks next"'

badstatus='## Handoff
status: finished
summary: x
changed: none
checks: none
next: planner'
out=$(stop crew:scout "$badstatus" false s3)
check "unknown status blocks" 'blocked "$out" && printf "%s" "$out" | jq -r .reason | grep -q "finished"'

styled='Report.

### HANDOFF
- **Status:** Partial
- **Summary:** Half the plan is in.
- **Changed:** src/a.py, src/b.py
- **Checks:** none
- **Next:** builder finishes step 3
## Appendix
status: blocked'
out=$(stop crew:builder "$styled" false b2)
check "handoff with bullets, bold and caps is accepted" '[ -z "$out" ]'
check "block ends at the next heading" '[ "$(tail -n 1 "$runs" | jq -r .status)" = partial ]'

twice='## Handoff
status: blocked
summary: first try
## Handoff
status: done
summary: second try
changed: none
checks: none
next: reviewer'
out=$(stop crew:planner "$twice" false p1)
check "the last handoff block wins" '[ -z "$out" ] && [ "$(tail -n 1 "$runs" | jq -r .summary)" = "second try" ]'

before=$(wc -l < "$runs" | tr -d ' ')
out=$(stop crew:scout "no handoff again" true s4 2>/dev/null)
check "second miss lets it stop to avoid a loop" '[ -z "$out" ]'
check "second miss is logged as no-handoff" '[ "$(tail -n 1 "$runs" | jq -r .status)" = no-handoff ] && [ "$(wc -l < "$runs" | tr -d " ")" -eq $((before + 1)) ]'

out=$(stop Explore "no handoff" false e1)
check "non-crew agents are not checked" '[ -z "$out" ]'
out=$(stop my-plugin:builder "no handoff" false e2)
check "same name in another plugin is not checked" '[ -z "$out" ]'

out=$(handback crew:tester "tests pass" t1)
check "handback without a handoff is denied" 'denied "$out" && printf "%s" "$out" | jq -r .hookSpecificOutput.permissionDecisionReason | grep -q "can.t hand back"'
out=$(handback crew:tester "$good" t1)
check "handback with a handoff is allowed" '[ -z "$out" ]'
out=$(stop crew:tester "Closing words." false t1)
check "after a valid handback, the stop is not blocked" '[ -z "$out" ]'
check "handback run is logged once" '[ "$(jq -r "select(.agent_id == \"t1\") | .agent" "$runs" | wc -l | tr -d " ")" -eq 1 ]'

out=$(printf '[]' | "$BASH" "$handoff"); check "handoff ignores non-object input" '[ -z "$out" ]'
out=$(jq -nc --arg cwd "$work/proj" '{hook_event_name:"PreToolUse", tool_name:"Bash", agent_type:"crew:builder", cwd:$cwd, tool_input:{command:"ls"}}' | "$BASH" "$handoff")
check "handoff ignores other tools" '[ -z "$out" ]'

ro="$work/readonly"; mkdir -p "$ro"; chmod 555 "$ro"
out=$(jq -nc --arg cwd "$ro" --arg m "$good" '{hook_event_name:"SubagentStop", agent_type:"crew:builder", agent_id:"r1", cwd:$cwd, last_assistant_message:$m}' | "$BASH" "$handoff" 2>/dev/null); rc=$?
check "unwritable project folder fails safe" '[ $rc -eq 0 ] && [ -z "$out" ]'
chmod 755 "$ro"

# ---------- Brief ----------
start() { jq -nc --arg a "$1" --arg cwd "$2" '{hook_event_name:"SubagentStart", agent_type:$a, agent_id:"x", cwd:$cwd}' | "$BASH" "$brief"; }
ctx() { printf '%s' "$1" | jq -r '.hookSpecificOutput.additionalContext'; }
out=$(start crew:reviewer "$work/proj")
check "brief names the agent" 'ctx "$out" | grep -q "You are crew:reviewer"'
check "brief carries the latest handoff first" '[ "$(ctx "$out" | grep "^- " | head -1 | cut -c1-12)" = "- tester (do" ]'
check "brief holds three handoffs" '[ "$(ctx "$out" | grep -c "^- ")" -eq 3 ]'
check "brief skips no-handoff lines" '! ctx "$out" | grep -q no-handoff'
out=$(CREW_BRIEF_COUNT=1 start crew:reviewer "$work/proj")
check "CREW_BRIEF_COUNT limits the brief" '[ "$(ctx "$out" | grep -c "^- ")" -eq 1 ]'
mkdir -p "$work/empty"
out=$(start crew:scout "$work/empty")
check "brief works with no history" 'ctx "$out" | grep -q "## Handoff" && ! ctx "$out" | grep -q "Latest crew handoffs"'
out=$(start Explore "$work/proj")
check "brief ignores non-crew agents" '[ -z "$out" ]'
printf 'garbage line\n' >> "$runs"
out=$(start crew:scribe "$work/proj")
check "brief survives a corrupt log line" 'ctx "$out" | grep -q "You are crew:scribe"'

# ---------- Hooks config ----------
hj="$root/hooks/hooks.json"
check "hooks.json is valid JSON" 'jq -e . "$hj" >/dev/null'
check "SubagentStop matcher is anchored to crew" '[ "$(jq -r ".hooks.SubagentStop[0].matcher" "$hj")" = "^crew:" ]'
check "every hook script exists" '( for s in $(jq -r ".. | .args? // empty | .[]" "$hj" | sed "s|.*/scripts/||"); do [ -f "$root/scripts/$s" ] || exit 1; done )'

total=$((pass + failures))
if [ $failures -gt 0 ]; then
  echo "crew: $failures of $total checks failed" >&2
  exit 1
fi
echo "crew: all $total checks passed"
