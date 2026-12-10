# Crew

Crew gives Claude Code eight subagents with clear jobs. Each one gets only the tools its job needs and a model that fits the work. None of them can finish without a written handoff, and the next agent gets that handoff when it starts.

```
claude plugin marketplace add Ebraheem-03/ebraheem-claude-kits
claude plugin install crew@ebraheem-claude-kits
```

Then ask for `/crew:run` with a task, or call one agent directly, for example `@agent-crew:reviewer review my last commit`.

## The roster

| Agent | Job | Tools | Extra limits from Crew's hook | Model |
| --- | --- | --- | --- | --- |
| `scout` | Maps the repo for the task: entry points, tests, conventions | Read, Grep, Glob | no edits, no shell | Haiku |
| `planner` | Writes the step-by-step plan and acceptance checks | Read, Grep, Glob | no edits, no shell | Opus |
| `researcher` | Checks library docs and versions on the web | WebSearch, WebFetch, Read, Grep, Glob | no edits, no shell | Sonnet |
| `builder` | Implements the plan, runs the build and tests | Read, Edit, Write, Bash, Grep, Glob | none | Sonnet |
| `tester` | Writes and runs tests, reproduces bugs | Read, Edit, Write, Bash, Grep, Glob | edits test files only | Sonnet |
| `reviewer` | Reviews the diff against the plan | Read, Grep, Glob, Bash | no edits; shell is read-only git and `ls` | Opus |
| `security` | Audits the diff for injection, secrets, auth gaps | Read, Grep, Glob, Bash | no edits; shell is read-only git and `ls` | Opus |
| `scribe` | Updates README, docs and changelog | Read, Edit, Write, Grep, Glob | edits docs only, no shell | Haiku |

The cheap, fast model does the mapping and the writing up. The strongest model does the planning and the two reviews, where a missed problem costs the most.

## How it works

Three hooks, all scoped to agents named `crew:*`. Other agents and your main session are left alone.

- **Scope** (`PreToolUse`). A tools list can say "Tester may edit files" but not "only test files". The hook adds those limits: Tester can only edit paths like `tests/`, `__tests__/`, `*.test.ts` or `test_*.py`. Scribe can only edit Markdown, `docs/`, README and CHANGELOG. Reviewer and Security can run one read-only git command at a time (`diff`, `log`, `show`, `status`, `blame`, `grep`, `ls-files`), with no pipes or chaining. The read-only agents are denied edits even if someone widens their tools list. A denied call comes back with the reason and who to hand the work to.
- **Handoff** (`SubagentStop`, and `PreToolUse` on `SubagentHandback`). Before a crew agent can stop, its report has to end with this block:

  ```
  ## Handoff
  status: done | partial | blocked
  summary: what it did
  changed: files, or none
  checks: what it ran and the result, or none
  next: the next action and which role takes it
  risks: anything the next agent must not miss, or none
  ```

  If the block is missing or incomplete, the agent is told what's missing and keeps going. If it misses a second time, Crew lets it stop so it can't loop, and logs the gap as `no-handoff`. Valid handoffs are saved to `.claude/crew/handoffs/` and logged to `.claude/crew/runs.jsonl`.
- **Brief** (`SubagentStart`). Each crew agent starts with the latest three handoffs, newest first, so it picks up where the last one stopped. Set `CREW_BRIEF_COUNT` to change the number.

`.claude/crew/` gets its own `.gitignore`, because handoffs quote agent output. Delete that file if you want to commit the trail.

## Settings

| Variable | Default | What it does |
| --- | --- | --- |
| `CREW_DIR` | `<project>/.claude/crew` | Where handoffs and the run log go |
| `CREW_BRIEF_COUNT` | `3` | How many recent handoffs each agent gets at start |

## Limits

- The scope rules match paths and command text. They keep honest agents in their lane, but an agent set on getting round them could. Pair Crew with Guard and Claude Code's own permission rules.
- The handoff check only reads the format. An agent can write `checks: tests pass` without running them. Reviewer and the run log are where you catch that.
- Plugin agents can't carry their own hooks or permission modes (Claude Code ignores those fields in plugins), which is why the limits live in one plugin-level hook.
- If you copy an agent into `.claude/agents/`, it is no longer named `crew:*` and the hooks stop applying to it.
- If `jq` is missing, the hooks skip their checks and say so on stderr. macOS 15 and later include `jq`; on older Macs run `brew install jq`.

## Live run

On 10 Dec 2026 Crew ran for real in GitHub Actions with a Claude subscription token, installed from this marketplace. The task: add a `--max N` option to a small slug script, with tests, without stopping for plan approval. Eight agents handed off, and every handoff had a status line. The feature worked and the repo's tests passed. Reviewer and Security each found the same bug on their own: a very large N printed an empty slug and exited 0. Builder fixed it and added a test. The lead skipped Researcher (no outside library) and Scribe (no docs in that repo), and said so. The run script and its checks are in a private test repo.

## Tests

`bash tests/run.sh` runs 191 checks: the frontmatter of all eight agents, allowed and denied calls for every role, handoff parsing (missing fields, bad status, bullets and bold, repeated blocks, the loop guard, the `SubagentHandback` path), the briefs, and bad input. CI runs them on Linux and on macOS's own bash 3.2.
