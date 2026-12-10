#!/usr/bin/env bash
# Foundry tests: templates, init (every type, never overwrites, dry run,
# command detection) and audit (each check passing and failing).
# Plain bash + jq + git. Runs under bash 3.2 (macOS /bin/bash) and bash 5.
# check() evals its condition later, so single-quoted $vars are intended.
# shellcheck disable=SC2016,SC2034
set -u
root="$(cd "$(dirname "$0")/.." && pwd)"
foundry="$root/tools/foundry"
pass=0 failures=0
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
export GIT_CONFIG_NOSYSTEM=1 GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t

ok() { pass=$((pass + 1)); }
bad() { failures=$((failures + 1)); echo "FAIL: $1" >&2; }
check() { if eval "$2"; then ok; else bad "$1"; fi; }
fd() { "$BASH" "$foundry" "$@"; }
fm() { awk -v k="$2" 'NR == 1 { if ($0 != "---") exit; next } $0 == "---" { exit } index($0, k ":") == 1 { v = substr($0, length(k) + 2); sub(/^[ \t]+/, "", v); print v; exit }' "$1"; }
newrepo() { rm -rf "${work:?}/$1"; mkdir -p "$work/$1"; git -C "$work/$1" init -q; }
status_of() { fd audit "$1" --json | jq -r --arg id "$2" '.checks[] | select(.id == $id) | .status'; }
score_of() { fd audit "$1" --json | jq -r .score; }

types="generic rag-service mcp-server pr-agent web-app"

# ---------- Templates ----------
for t in $types; do
  check "$t has a label" '[ -s "$root/templates/$t/label" ]'
  check "$t settings template is JSON" 'jq -e "type == \"object\"" "$root/templates/$t/settings.json" >/dev/null'
done
check "base settings template is JSON" 'jq -e .permissions.deny "$root/templates/base/settings.json" >/dev/null'
while IFS= read -r f; do
  check "template agent ${f##*/} has name, description, tools" '[ -n "$(fm "$f" name)" ] && [ -n "$(fm "$f" description)" ] && [ -n "$(fm "$f" tools)" ]'
  check "template agent ${f##*/} name matches file" '[ "$(fm "$f" name).md" = "${f##*/}" ]'
done <<EOF
$(find "$root/templates" -path '*/.claude/agents/*.md')
EOF
while IFS= read -r f; do
  d=${f%/SKILL.md}
  check "template skill ${d##*/} has name and description" '[ "$(fm "$f" name)" = "${d##*/}" ] && [ -n "$(fm "$f" description)" ]'
done <<EOF
$(find "$root/templates" -name SKILL.md)
EOF
for f in "$root"/skills/*/SKILL.md; do
  check "plugin skill $f has a description" '[ -n "$(fm "$f" description)" ]'
done

# ---------- CLI basics ----------
out=$(fd types)
check "types lists all five" '[ "$(printf "%s\n" "$out" | wc -l | tr -d " ")" -eq 5 ]'
fd >/dev/null 2>&1; rc=$?; check "no arguments exits 2" '[ $rc -eq 2 ]'
fd init >/dev/null 2>&1; rc=$?; check "init without a type exits 2" '[ $rc -eq 2 ]'
fd init nope "$work" >/dev/null 2>&1; rc=$?; check "unknown type exits 2" '[ $rc -eq 2 ]'
fd init generic "$work/missing" >/dev/null 2>&1; rc=$?; check "missing directory exits 2" '[ $rc -eq 2 ]'
fd audit --bogus >/dev/null 2>&1; rc=$?; check "unknown audit option exits 2" '[ $rc -eq 2 ]'

# ---------- Init: every type ----------
for t in $types; do
  newrepo "t-$t"; d="$work/t-$t"
  printf '{"scripts":{"test":"vitest","build":"vite build"}}\n' > "$d/package.json"
  out=$(fd init "$t" "$d"); rc=$?
  check "init $t succeeds" '[ $rc -eq 0 ]'
  check "init $t writes CLAUDE.md" '[ -f "$d/CLAUDE.md" ] && head -1 "$d/CLAUDE.md" | grep -qx "# t-$t"'
  check "init $t CLAUDE.md has no unfilled placeholders" '! grep -q "{{" "$d/CLAUDE.md"'
  check "init $t writes valid settings" 'jq -e ".permissions.deny | index(\"Read(./.env)\")" "$d/.claude/settings.json" >/dev/null'
  check "init $t settings have no duplicate rules" '[ "$(jq "[.permissions.allow[], .permissions.deny[]] | length" "$d/.claude/settings.json")" = "$(jq "[.permissions.allow[], .permissions.deny[]] | unique | length" "$d/.claude/settings.json")" ]'
  check "init $t adds the base reviewer and ship-check" '[ -f "$d/.claude/agents/code-reviewer.md" ] && [ -f "$d/.claude/skills/ship-check/SKILL.md" ]'
  check "init $t writes .gitignore" 'grep -qxF ".claude/settings.local.json" "$d/.gitignore"'
  check "init $t reports a summary" 'printf "%s" "$out" | tail -1 | grep -q "^foundry: created"'
  check "init $t fresh audit scores 96 (only the TODO warns)" '[ "$(score_of "$d")" = 96 ] && [ "$(status_of "$d" claude-md-todo)" = warn ]'
  sed -i.bak '/TODO(foundry)/d' "$d/CLAUDE.md" && rm -f "$d/CLAUDE.md.bak"
  check "init $t then filling TODOs audits at 100" '[ "$(score_of "$d")" = 100 ]'
done
check "generic has no type section" '! grep -q " rules$" "$work/t-generic/CLAUDE.md"'
check "rag-service protects the golden eval set" 'jq -e ".permissions.deny | index(\"Edit(./evals/golden/**)\")" "$work/t-rag-service/.claude/settings.json" >/dev/null'
check "rag-service adds its agent and skill" '[ -f "$work/t-rag-service/.claude/agents/retrieval-evaluator.md" ] && [ -f "$work/t-rag-service/.claude/skills/eval-before-merge/SKILL.md" ]'
check "mcp-server adds its agent and skill" '[ -f "$work/t-mcp-server/.claude/agents/mcp-contract-tester.md" ] && [ -f "$work/t-mcp-server/.claude/skills/test-tools/SKILL.md" ]'
check "pr-agent blocks merging" 'jq -e ".permissions.deny | index(\"Bash(gh pr merge *)\")" "$work/t-pr-agent/.claude/settings.json" >/dev/null'
check "pr-agent keeps base allow rules first" '[ "$(jq -r ".permissions.allow[0]" "$work/t-pr-agent/.claude/settings.json")" = "Bash(git status)" ]'
check "web-app blocks npm publish" 'jq -e ".permissions.deny | index(\"Bash(npm publish *)\")" "$work/t-web-app/.claude/settings.json" >/dev/null'
check "web-app CLAUDE.md has its rules section" 'grep -q "^## Web app rules" "$work/t-web-app/CLAUDE.md"'

# ---------- Init: never overwrites ----------
newrepo keep; d="$work/keep"
printf 'my own notes\n' > "$d/CLAUDE.md"
mkdir -p "$d/.claude/agents"; printf '{"permissions":{"allow":["Bash(make)"]}}\n' > "$d/.claude/settings.json"
printf -- '---\nname: code-reviewer\ndescription: mine\n---\n' > "$d/.claude/agents/code-reviewer.md"
printf 'node_modules\n' > "$d/.gitignore"
before=$(cd "$d" && cat CLAUDE.md .claude/settings.json .claude/agents/code-reviewer.md .gitignore | cksum)
out=$(fd init web-app "$d")
after=$(cd "$d" && cat CLAUDE.md .claude/settings.json .claude/agents/code-reviewer.md .gitignore | cksum)
check "existing files are byte-for-byte unchanged" '[ "$before" = "$after" ]'
check "existing files are reported as kept" '[ "$(printf "%s\n" "$out" | grep -c "^kept")" -eq 4 ]'
check "missing files are still created" '[ -f "$d/.claude/agents/ui-reviewer.md" ] && [ -f "$d/.claude/skills/check-ui/SKILL.md" ]'
check "gitignore note when the line is missing" 'printf "%s" "$out" | grep -q "^note .*settings.local.json"'
out=$(fd init web-app "$d")
check "second run creates nothing" 'printf "%s" "$out" | tail -1 | grep -q "created 0,"'

newrepo dotclaude; d="$work/dotclaude"; mkdir -p "$d/.claude"; printf 'notes\n' > "$d/.claude/CLAUDE.md"
out=$(fd init generic "$d")
check ".claude/CLAUDE.md counts as CLAUDE.md" '[ ! -f "$d/CLAUDE.md" ] && printf "%s" "$out" | grep -q "^kept .*\.claude/CLAUDE.md"'

newrepo dry; d="$work/dry"
out=$(fd init mcp-server "$d" --dry-run)
check "dry run writes nothing" '[ -z "$(ls -A "$d" | grep -v "^.git$")" ]'
check "dry run lists what it would create" 'printf "%s" "$out" | grep -q "^create .*CLAUDE.md" && printf "%s" "$out" | tail -1 | grep -q "would create"'

newrepo link; d="$work/link"; mkdir -p "$d/.claude/agents"; ln -s /nonexistent "$d/.claude/agents/code-reviewer.md"
fd init generic "$d" >/dev/null
check "a dangling symlink is kept, not replaced" '[ -L "$d/.claude/agents/code-reviewer.md" ]'

# ---------- Init: command detection ----------
cmds() { newrepo det; eval "$1"; fd init generic "$work/det" >/dev/null; sed -n '/^## Commands/,/^## How/p' "$work/det/CLAUDE.md"; }
out=$(cmds 'printf "{\"scripts\":{\"test\":\"jest\",\"lint\":\"eslint .\"}}" > "$work/det/package.json"')
check "npm test and lint detected" 'printf "%s" "$out" | grep -qF -- "- Test: \`npm test\`" && printf "%s" "$out" | grep -qF -- "- Lint: \`npm run lint\`"'
out=$(cmds 'printf "{\"scripts\":{\"test\":\"jest\"}}" > "$work/det/package.json"; touch "$work/det/yarn.lock"')
check "yarn detected from its lockfile" 'printf "%s" "$out" | grep -qF -- "\`yarn test\`"'
out=$(cmds 'printf "{\"scripts\":{\"dev\":\"x\"}}" > "$work/det/package.json"; touch "$work/det/bun.lock"')
check "bun detected, dev script listed" 'printf "%s" "$out" | grep -qF -- "- Dev: \`bun run dev\`"'
out=$(cmds 'printf "[tool.ruff]\n" > "$work/det/pyproject.toml"; touch "$work/det/uv.lock"')
check "uv + pytest + ruff detected" 'printf "%s" "$out" | grep -qF -- "\`uv run pytest\`" && printf "%s" "$out" | grep -qF -- "\`uv run ruff check .\`"'
out=$(cmds 'printf "module x\n" > "$work/det/go.mod"')
check "go test detected" 'printf "%s" "$out" | grep -qF -- "\`go test ./...\`"'
out=$(cmds 'printf "[package]\n" > "$work/det/Cargo.toml"')
check "cargo test detected" 'printf "%s" "$out" | grep -qF -- "\`cargo test\`"'
out=$(cmds 'printf "test:\n\techo ok\n" > "$work/det/Makefile"')
check "make test detected" 'printf "%s" "$out" | grep -qF -- "\`make test\`"'
out=$(cmds ':')
check "no test command leaves a TODO" 'printf "%s" "$out" | grep -q "Test: TODO(foundry)"'
out=$(cmds 'printf "not json" > "$work/det/package.json"')
check "broken package.json does not crash detection" 'printf "%s" "$out" | grep -q "Test: TODO(foundry)"'
newrepo 'odd&name'; fd init generic "$work/odd&name" >/dev/null
check "project name with & renders literally" 'head -1 "$work/odd&name/CLAUDE.md" | grep -qx "# odd-name"'

# ---------- Audit ----------
newrepo empty; d="$work/empty"
fd audit "$d" >/dev/null; rc=$?
check "empty repo audit exits 1 (a check fails)" '[ $rc -eq 1 ]'
check "empty repo: claude-md fails" '[ "$(status_of "$d" claude-md)" = fail ]'
check "empty repo: settings warns" '[ "$(status_of "$d" settings)" = warn ]'
check "empty repo scores low" '[ "$(score_of "$d")" -lt 60 ]'
check "audit JSON has 13 checks" '[ "$(fd audit "$d" --json | jq ".checks | length")" -eq 13 ]'
check "every failing check carries a fix" '[ "$(fd audit "$d" --json | jq "[.checks[] | select(.status != \"pass\" and .fix == \"\")] | length")" -eq 0 ]'

base="$work/t-web-app"
fresh() { rm -rf "$work/a"; cp -R "$base" "$work/a"; }
fresh; fd audit "$work/a" >/dev/null; rc=$?
check "clean setup audit exits 0" '[ $rc -eq 0 ]'

fresh; awk 'BEGIN { for (i = 0; i < 320; i++) print "line" }' >> "$work/a/CLAUDE.md"
check "long CLAUDE.md warns" '[ "$(status_of "$work/a" claude-md-size)" = warn ]'
fresh; sed -i.bak 's/`pnpm test`/the tests/; s/`npm test`/the tests/' "$work/a/CLAUDE.md"; rm -f "$work/a/CLAUDE.md.bak"
check "no test command warns" '[ "$(status_of "$work/a" claude-md-commands)" = warn ]'
fresh; echo "TODO(foundry): x" >> "$work/a/CLAUDE.md"
check "TODO line warns" '[ "$(status_of "$work/a" claude-md-todo)" = warn ]'
fresh; echo "{ not json" > "$work/a/.claude/settings.json"
check "invalid settings fail" '[ "$(status_of "$work/a" settings)" = fail ]'
fresh; jq '.permissions.deny = []' "$base/.claude/settings.json" > "$work/a/.claude/settings.json"
check "no .env deny warns" '[ "$(status_of "$work/a" settings-secrets)" = warn ]'
for rule in '"Bash"' '"Bash(*)"' '"Bash(* )"'; do
  fresh; jq ".permissions.allow += [$rule]" "$base/.claude/settings.json" > "$work/a/.claude/settings.json"
  check "blanket allow $rule fails" '[ "$(status_of "$work/a" settings-broad)" = fail ]'
done
fresh; jq '.permissions.allow += ["Bash(npm test)"]' "$base/.claude/settings.json" > "$work/a/.claude/settings.json"
check "specific allow passes" '[ "$(status_of "$work/a" settings-broad)" = pass ]'
fresh; jq '.permissions.defaultMode = "bypassPermissions"' "$base/.claude/settings.json" > "$work/a/.claude/settings.json"
check "bypassPermissions fails" '[ "$(status_of "$work/a" settings-broad)" = fail ]'
fresh; printf 'node_modules\n' > "$work/a/.gitignore"
check "settings.local.json not ignored warns" '[ "$(status_of "$work/a" local-ignored)" = warn ]'
fresh; printf 'K=1\n' > "$work/a/.env"; git -C "$work/a" add -f .env
check "tracked .env fails" '[ "$(status_of "$work/a" secrets-tracked)" = fail ]'
fresh; printf 'K=\n' > "$work/a/.env.example"; git -C "$work/a" add -f .env.example
check "tracked .env.example passes" '[ "$(status_of "$work/a" secrets-tracked)" = pass ]'
fresh; mkdir -p "$work/a/certs"; printf 'x\n' > "$work/a/certs/server.pem"; git -C "$work/a" add -f certs/server.pem
check "tracked .pem fails" '[ "$(status_of "$work/a" secrets-tracked)" = fail ]'
fresh; jq '.hooks = {PostToolUse: [{matcher: "Edit", hooks: [{type: "command", command: "\"$CLAUDE_PROJECT_DIR\"/.claude/hooks/fmt.sh"}]}]}' "$base/.claude/settings.json" > "$work/a/.claude/settings.json"
check "missing hook script fails" '[ "$(status_of "$work/a" hook-scripts)" = fail ]'
mkdir -p "$work/a/.claude/hooks"; printf '#!/bin/sh\n' > "$work/a/.claude/hooks/fmt.sh"
check "present hook script passes" '[ "$(status_of "$work/a" hook-scripts)" = pass ]'
fresh; printf -- '---\nname: x\n---\nbody\n' > "$work/a/.claude/agents/x.md"
check "agent without description fails" '[ "$(status_of "$work/a" agents)" = fail ]'
fresh; printf -- '---\nname: x\ndescription: does x\n---\nbody\n' > "$work/a/.claude/agents/x.md"
check "agent without tools warns" '[ "$(status_of "$work/a" agents)" = warn ]'
fresh; mkdir -p "$work/a/.claude/skills/bare"; printf 'no front matter\n' > "$work/a/.claude/skills/bare/SKILL.md"
check "skill without description warns" '[ "$(status_of "$work/a" skills)" = warn ]'
fresh; printf '{"mcpServers":{"x":{"command":"x","env":{"KEY":"${API_KEY}"}}}}\n' > "$work/a/.mcp.json"
check ".mcp.json with \${VAR} passes" '[ "$(status_of "$work/a" mcp-config)" = pass ]'
fresh; printf '{"mcpServers":{"x":{"command":"x","env":{"KEY":"sk-abcdefghijklmnopqrstuvwx"}}}}\n' > "$work/a/.mcp.json"
check ".mcp.json with a literal key fails" '[ "$(status_of "$work/a" mcp-config)" = fail ]'
fresh; printf '{"mcpServers":' > "$work/a/.mcp.json"
check "broken .mcp.json fails" '[ "$(status_of "$work/a" mcp-config)" = fail ]'
out=$(fd audit "$work/a")
check "text report shows the score and fixes" 'printf "%s" "$out" | head -1 | grep -q "/100$" && printf "%s" "$out" | grep -q "fix: Fix the JSON."'

rm -rf "$work/nogit"; mkdir "$work/nogit"; printf '.claude/settings.local.json\n' > "$work/nogit/.gitignore"
check "outside git, .gitignore text is checked" '[ "$(status_of "$work/nogit" local-ignored)" = pass ] && [ "$(status_of "$work/nogit" secrets-tracked)" = pass ]'

total=$((pass + failures))
if [ $failures -gt 0 ]; then
  echo "foundry: $failures of $total checks failed" >&2
  exit 1
fi
echo "foundry: all $total checks passed"
