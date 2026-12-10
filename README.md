# ebraheem-claude-kits

Claude Code plugins for long-running agent work. Each plugin does one job and has tests that run in CI.

```
claude plugin marketplace add Ebraheem-03/ebraheem-claude-kits
```

| Plugin | What it does | Install |
| --- | --- | --- |
| [Ledger](plugins/ledger) | Checkpoints every turn, subagent and compaction to a ledger file, and hands the next session a `HANDOFF.md` | `claude plugin install ledger@ebraheem-claude-kits` |
| [Guard](plugins/guard) | Stops destructive commands (rm -rf on home, force push, reset --hard, curl piped to a shell, sudo) and reads of secret files before they run | `claude plugin install guard@ebraheem-claude-kits` |
| [Crew](plugins/crew) | Eight named subagents (scout to scribe), each limited to the tools and files its job needs, and none of them can stop without a written handoff | `claude plugin install crew@ebraheem-claude-kits` |
| [Foundry](plugins/foundry) | Sets up Claude Code in a repo for one of five project types without overwriting anything, and scores any repo's setup out of 100 | `claude plugin install foundry@ebraheem-claude-kits` |

Planned next: an SDLC loop with approval steps, and an operator layer.

## How it's checked

Every push runs `claude plugin validate --strict` on the marketplace and each plugin. CI then installs every plugin into an empty home directory and runs its hook tests, including the cases where a hook should skip or fail safely. A secret scan covers the whole history.

## Before you install

Plugins run code on your machine with your permissions. Hooks run shell scripts on Claude Code events, and Foundry's CLI writes files into the repo you point it at. Read the scripts in each plugin's `scripts/` and `tools/` folders before you install. None of the plugins here make network calls.

## License

MIT. See [LICENSE](LICENSE).
