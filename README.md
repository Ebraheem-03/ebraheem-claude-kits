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
| [GitHub Growth](plugins/github-growth) | Builds a GitHub profile README whose graphics redraw themselves daily, scores a profile out of 100, and gets single repos ready to pin | `claude plugin install github-growth@ebraheem-claude-kits` |

Two related projects are template repos rather than plugins: [gated-sdlc-loop](https://github.com/Ebraheem-03/gated-sdlc-loop) (PRD and ADR approval gates, then a headless build loop) and [operator-layer](https://github.com/Ebraheem-03/operator-layer) (agents, skills and hooks kept out of the product's git history).

## How it's checked

Every push runs `claude plugin validate --strict` on the marketplace and each plugin. CI then installs every plugin into an empty home directory and runs its hook tests, including the cases where a hook should skip or fail safely. A secret scan covers the whole history.

## Before you install

Plugins run code on your machine with your permissions. Hooks run shell scripts on Claude Code events, and Foundry's CLI writes files into the repo you point it at. Read the scripts in each plugin's `scripts/` and `tools/` folders before you install. Only GitHub Growth talks to the network: its `ghdata.py` reads your public profile from `api.github.com`, usually from inside your own profile repo's GitHub Action.

## License

MIT. See [LICENSE](LICENSE).
