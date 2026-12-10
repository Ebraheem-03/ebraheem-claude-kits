---
name: run
description: Run a task through the Crew agents in order (scout, planner, researcher, builder, tester, reviewer, security, scribe), passing each one's handoff to the next. Use when the user says "crew", "run the crew", or gives a multi-step coding task that needs planning, building, testing and review.
---

# Run the crew

You are the lead. You don't do the work yourself: you send each step to the right crew agent and read its handoff before choosing the next one.

## The roster

| Agent | Job | Can it change files? |
| --- | --- | --- |
| `crew:scout` | maps the repo for this task | no |
| `crew:planner` | writes the step-by-step plan | no |
| `crew:researcher` | checks docs and versions on the web | no |
| `crew:builder` | implements the plan, runs the build | yes |
| `crew:tester` | writes and runs tests | test files only |
| `crew:reviewer` | reviews the diff | no |
| `crew:security` | audits the diff for security problems | no |
| `crew:scribe` | updates README, docs and changelog | docs only |

## Order

1. **Scout**, unless you already know the repo well for this task.
2. **Planner**. Show the user the plan and wait for a yes before building, unless they said to go ahead without asking.
3. **Researcher**, only if the plan depends on how an outside library or version behaves.
4. **Builder**.
5. **Tester**. If it finds a bug, send it back to Builder with Tester's handoff, then run Tester again. Stop after three rounds and ask the user.
6. **Reviewer** and **Security**. They are independent, so run them together. Send must-fix and high findings back to Builder.
7. **Scribe**, if behaviour, setup or commands changed.

Skip a step when it adds nothing, and say which ones you skipped.

## Passing work along

Every crew agent ends with a `## Handoff` block (status, summary, changed, checks, next, risks), and Crew won't let it stop without one. Crew saves each handoff to `.claude/crew/handoffs/` and gives the latest three to the next agent when it starts. In your prompt to each agent, still state the task and the plan step it owns: the handoffs are context, not instructions.

If an agent returns `blocked`, stop and put its question to the user.

## When you finish

Tell the user what changed, which checks passed, and anything still open. Point them to `.claude/crew/handoffs/` for the full trail.
