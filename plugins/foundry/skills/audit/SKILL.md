---
name: audit
description: Score this repo's Claude Code setup out of 100 (CLAUDE.md, permissions, secrets, hooks, agents, skills, MCP config) and explain each fix. Use when the user says audit my Claude setup, foundry audit, check my .claude folder, or asks whether a repo is ready for Claude Code.
---

# Audit the Claude Code setup

1. Run `bash "${CLAUDE_PLUGIN_ROOT}/tools/foundry" audit .` (add a path to audit another repo).
2. Show the score, then every FAIL and WARN with its fix, failures first. Leave out the passing checks unless the user asks.
3. Offer to fix them. Edit a file the user already had only after they say yes. Never print a secret the audit found; name the file only.
4. If there is no CLAUDE.md at all, offer `/foundry:init` instead of fixing checks one by one.
5. After fixes, run the audit again and report the new score.

For CI, `foundry audit --json` prints machine-readable results and the command exits 1 when any check fails.
