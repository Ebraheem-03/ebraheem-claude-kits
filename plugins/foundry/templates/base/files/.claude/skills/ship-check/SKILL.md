---
name: ship-check
description: Run the pre-merge checklist for this repo: tests, lint, a diff review and a secrets check. Use before committing, opening a pull request or saying a task is done.
---

# Ship check

1. Run the test command from CLAUDE.md. If it fails, stop and report the failure.
2. Run the lint and type-check commands from CLAUDE.md, if it lists them.
3. Ask the `code-reviewer` agent to review the diff. Fix every must-fix finding.
4. Check the diff for secrets: API keys, tokens, passwords, private keys. If you find one, stop and tell the user. Do not print it.
5. Report what you ran, the result of each step, and anything you skipped and why.
