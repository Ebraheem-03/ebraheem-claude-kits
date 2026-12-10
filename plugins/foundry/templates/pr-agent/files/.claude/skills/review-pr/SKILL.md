---
name: review-pr
description: Review a pull request by number or link and draft ranked comments for the user to approve. Use when the user says review PR, look at this pull request or gives a PR link.
---

# Review a pull request

1. Get the PR number from the user's message. If there is none, run `gh pr list` and ask which one.
2. Ask the `pr-reviewer` agent to review it.
3. Show the user the draft comments, must-fix first.
4. Post them only after the user says yes, with `gh pr review <n> --comment --body-file <file>`.
