# ebraheem-claude-kits

Claude Code plugins for long-running agent work. Each plugin does one job and has tests that run in CI.

```
claude plugin marketplace add Ebraheem-03/ebraheem-claude-kits
```

| Plugin | What it does | Install |
| --- | --- | --- |
| [Ledger](plugins/ledger) | Checkpoints every turn, subagent and compaction to a ledger file, and hands the next session a `HANDOFF.md` | `claude plugin install ledger@ebraheem-claude-kits` |

Planned next: Guard, Crew, Foundry and an SDLC loop with approval steps.

## How it's checked

Every push runs `claude plugin validate --strict` on the marketplace and each plugin. CI then installs every plugin into an empty home directory and runs its hook tests, including the cases where a hook should skip or fail safely. A secret scan covers the whole history.

## Before you install

Plugins run code on your machine with your permissions. Hooks run shell scripts on Claude Code events. Read the scripts in each plugin's `scripts/` folder before you install. None of the plugins here make network calls.

## License

MIT. See [LICENSE](LICENSE).
