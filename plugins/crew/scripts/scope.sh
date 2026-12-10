#!/usr/bin/env bash
# Crew scope: a PreToolUse hook. Each crew agent already has a short tools list
# in its frontmatter. This hook adds the limits a tools list cannot express:
# which paths Tester and Scribe may edit, and which shell commands Reviewer and
# Security may run. It only acts on crew agents (agent_type "crew:<role>").
# Prints a deny decision, or nothing. It never approves a call on its own.
# No set -u: bash 3.2 (macOS) treats empty arrays as unset.

command -v jq >/dev/null 2>&1 || { echo "crew: jq not found, scope checks skipped" >&2; exit 0; }

input=$(cat)
printf '%s' "$input" | jq -e 'type == "object"' >/dev/null 2>&1 || exit 0

agent=$(printf '%s' "$input" | jq -r '.agent_type // empty')
case "$agent" in
  crew:*) role=${agent#crew:} ;;
  *) exit 0 ;;
esac
tool=$(printf '%s' "$input" | jq -r '.tool_name // empty')

deny() {
  jq -n --arg r "Crew: $1" '{
    hookSpecificOutput: {
      hookEventName: "PreToolUse",
      permissionDecision: "deny",
      permissionDecisionReason: $r
    }
  }'
  exit 0
}

is_test_path() {
  local p=$1 b=${1##*/}
  case "$p" in
    tests/*|*/tests/*|test/*|*/test/*|__tests__/*|*/__tests__/*|spec/*|*/spec/*|testdata/*|*/testdata/*|fixtures/*|*/fixtures/*) return 0 ;;
  esac
  case "$b" in
    test_*.py|*_test.py|conftest.py|*_test.go|*.test.*|*.spec.*|*_spec.rb|*Test.java|*Test.kt|*Tests.swift|*Tests.cs) return 0 ;;
  esac
  return 1
}

is_doc_path() {
  local p=$1 b=${1##*/}
  case "$p" in
    docs/*|*/docs/*|doc/*|*/doc/*) return 0 ;;
  esac
  case "$b" in
    *.md|*.mdx|*.markdown|*.rst|*.adoc|*.txt|README|CHANGELOG|CONTRIBUTING|AUTHORS) return 0 ;;
  esac
  return 1
}

# Read-only shell for Reviewer and Security: one simple command, no chaining,
# pipes, redirection or substitution, and only git reads or ls.
is_readonly_cmd() {
  local c=$1 sub
  # shellcheck disable=SC2016 # a literal $( is what we look for
  case "$c" in
    *';'*|*'&'*|*'|'*|*'>'*|*'<'*|*'`'*|*'$('*) return 1 ;;
  esac
  c=$(printf '%s' "$c" | tr '\n\t' '  ')
  set -f
  # shellcheck disable=SC2086
  set -- $c
  set +f
  [ $# -gt 0 ] || return 1
  case "$1" in
    ls|pwd|wc) return 0 ;;
    git) shift ;;
    *) return 1 ;;
  esac
  while [ $# -gt 0 ]; do
    case "$1" in
      --no-pager) shift ;;
      -C) [ $# -ge 2 ] || return 1; shift 2 ;;
      *) break ;;
    esac
  done
  sub=${1:-}
  case "$sub" in
    diff|log|show|status|blame|grep|ls-files|rev-parse|shortlog|describe) return 0 ;;
  esac
  return 1
}

edit_tool=0
case "$tool" in
  Edit|MultiEdit|Write|NotebookEdit) edit_tool=1 ;;
esac
path=$(printf '%s' "$input" | jq -r '.tool_input.file_path // .tool_input.notebook_path // empty')

case "$role" in
  scout|planner|researcher)
    [ $edit_tool = 1 ] && deny "$role is read-only. Put what you would change in your handoff for Builder."
    [ "$tool" = Bash ] && deny "$role has no shell. Use Read, Grep and Glob, or hand off to Builder."
    ;;
  reviewer|security)
    [ $edit_tool = 1 ] && deny "$role is read-only. List the fix in your findings and hand it to Builder."
    if [ "$tool" = Bash ]; then
      cmd=$(printf '%s' "$input" | jq -r '.tool_input.command // empty')
      is_readonly_cmd "$cmd" || deny "$role may only run one read-only git command (diff, log, show, status, blame, grep, ls-files) or ls, with no pipes or chaining."
    fi
    ;;
  tester)
    if [ $edit_tool = 1 ] && ! is_test_path "$path"; then
      deny "tester can only edit test files (tests/, test/, __tests__/, spec/, fixtures, test_*.py, *.test.*, *.spec.*). $path is code: describe the bug and hand it to Builder."
    fi
    ;;
  scribe)
    if [ $edit_tool = 1 ] && ! is_doc_path "$path"; then
      deny "scribe can only edit documentation (Markdown, docs/, README, CHANGELOG). Hand changes to $path to Builder."
    fi
    [ "$tool" = Bash ] && deny "scribe has no shell."
    ;;
esac
exit 0
