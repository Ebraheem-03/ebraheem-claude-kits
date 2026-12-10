# Ledger

In a long Claude Code session, auto-compaction can drop the details of what you were doing, and a fresh session starts with none of them. Ledger keeps a running record in your project so the next session, or the next agent, can carry on from the last checkpoint.

```
claude plugin marketplace add Ebraheem-03/ebraheem-claude-kits
claude plugin install ledger@ebraheem-claude-kits
```

![Ledger demo: install, three checkpoints, compaction, and a fresh session picking up the next step](docs/demo.gif)

The demo installs Ledger from this marketplace into an empty home folder and runs its real hook scripts on a sample project. The hook events are JSON files in the shape Claude Code sends. [MP4 version](https://github.com/Ebraheem-03/ebraheem-claude-kits/blob/main/docs/demos/ledger-demo.mp4).

## What it does

| When | What Ledger does |
| --- | --- |
| End of every turn (`Stop`) | Appends a line to `.claude/ledger/ledger.jsonl` with the time, git branch, commit, uncommitted file count and the last message, then rebuilds `HANDOFF.md` |
| A subagent finishes (`SubagentStop`) | The same, tagged with the agent's type |
| Before compaction (`PreCompact`) | Logs a checkpoint and tells the summariser to keep the goal, next step and open decisions |
| A session starts, resumes, clears or compacts (`SessionStart`) | Loads `HANDOFF.md` into the new session |
| You run `/ledger:handoff` | Claude writes `notes.md`: goal, next step, files in play, open decisions. These go at the top of `HANDOFF.md` |

Everything stays in your project under `.claude/ledger/`. Ledger adds a `.gitignore` there on first run, because the log contains Claude's messages. Delete that file if you want the ledger in git.

## Extras

Two scripts live in `tools/` inside the installed plugin. Run `claude plugin list` to see where it was installed.

- **`ledger-statusline`** shows context use and warns at 90%. No hook fires at a set percentage of context, so the status line is the only place this warning can live. Add it to `~/.claude/settings.json`:

  ```json
  { "statusLine": { "type": "command", "command": "/path/to/ledger/tools/ledger-statusline" } }
  ```

- **`claude-resume`** starts a new session from the main thread's last checkpoint that has a message. A `PreCompact` checkpoint has none, so it reaches back past it. `claude-resume --agent reviewer` restarts a named agent from its own last entry. `--print` shows the prompt without starting Claude.

## Settings

| Variable | Default | Meaning |
| --- | --- | --- |
| `LEDGER_DIR` | `<project>/.claude/ledger` | Where the ledger lives |
| `LEDGER_KEEP` | 500 | Log lines kept |
| `LEDGER_RECENT` | 8 | Rows in the HANDOFF.md table |
| `LEDGER_SUMMARY_CHARS` | 600 | Characters kept from each last message |
| `LEDGER_INJECT_CHARS` | 8000 | Most of HANDOFF.md loaded at session start |
| `LEDGER_WARN_PCT` | 90 | Status line warning threshold |

## Limits

- It needs `bash` and `jq`. macOS 15 and later include `jq`. On older Macs run `brew install jq`.
- A checkpoint keeps only the last message of a turn. The goal and next step come from `/ledger:handoff`, so run it before you clear or stop for the day.
- The status line can warn you, but it can't checkpoint for you. Status line scripts have no way to write to the session.
- Hooks never block Claude. If a write fails, the turn carries on and the reason goes to stderr.
- The handoff is loaded as context, so treat it as notes from a colleague and check it against the code.

## Live run

On 10 Dec 2026 Ledger ran for real in GitHub Actions with a Claude subscription token, installed from this marketplace. A first `claude -p` session created a file. The Stop hook logged a checkpoint with the session's last message and wrote `HANDOFF.md`, and the ledger folder stayed out of `git status`. A second session, given no tools at all, named the file the first session had created. Its only source for that was the handoff that SessionStart loaded. `claude-resume --print` built its prompt from the same ledger. All 8 checks passed.

## Tests

`bash tests/run.sh` covers 15 cases, including bad input, re-entry, log rotation, the status line threshold, the resume prompt, and a compaction checkpoint that has no message of its own. CI runs them on every push.
