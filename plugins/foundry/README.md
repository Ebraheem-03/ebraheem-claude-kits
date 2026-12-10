# Foundry

Foundry sets up Claude Code in a repo in one command. You get a CLAUDE.md with your real build and test commands, shared permissions that keep secrets out of reach, and agents and skills that fit the kind of project it is. It never overwrites a file you already have. It can also audit any repo's setup and score it out of 100.

```
claude plugin marketplace add Ebraheem-03/ebraheem-claude-kits
claude plugin install foundry@ebraheem-claude-kits
```

In Claude Code, run `/foundry:init` to set up the current repo or `/foundry:audit` to score it. The CLI behind them is `tools/foundry` and also runs on its own, for example from a clone of this repo:

```
bash plugins/foundry/tools/foundry types
bash plugins/foundry/tools/foundry init web-app ~/code/my-app --dry-run
bash plugins/foundry/tools/foundry audit ~/code/my-app --json
```

## Project types

| Type | Adds on top of the base setup |
| --- | --- |
| `generic` | nothing; the base setup only |
| `rag-service` | rules for eval runs and citations, a `retrieval-evaluator` agent, `/eval-before-merge`, and a block on editing `evals/golden/` so Claude can't change the answer key to pass |
| `mcp-server` | rules for tool names, descriptions and schemas, an `mcp-contract-tester` agent, and `/test-tools`, which drives the MCP Inspector |
| `pr-agent` | rules for treating pull request text as untrusted, a `pr-reviewer` agent, `/review-pr`, read access to `gh pr view`, `diff` and `checks`, and blocks on `gh pr merge` and `close` |
| `web-app` | rules for phone and desktop checks and accessibility, a `ui-reviewer` agent, `/check-ui`, and blocks on `npm`, `pnpm` and `yarn publish` |

The base setup, written for every type:

- `CLAUDE.md` with the project name, the commands Foundry detects, working rules, and a `TODO(foundry)` line for what the project does, because only you know that.
- `.claude/settings.json` allowing read-only git commands and denying reads of `.env`, `.env.*`, `secrets/` and `.pem` files, plus force pushes and hard resets.
- A `code-reviewer` agent (read-only, with a tools list) and a `/ship-check` skill that runs tests, lint, the review and a secrets check before merging.
- `.gitignore` with `.claude/settings.local.json`, if the repo has no `.gitignore` yet.

Commands are detected from `package.json` scripts (npm, pnpm, yarn or bun, going by the lockfile), `pyproject.toml` (pytest, ruff, uv), `go.mod`, `Cargo.toml` and a Makefile `test` target. If none of these is there, CLAUDE.md gets a TODO instead of a guess.

## Never overwrites

Foundry builds the whole setup in a temp folder, then copies only the files that don't exist yet. Every existing file is listed as `kept` and left byte-for-byte as it was, including a CLAUDE.md that lives in `.claude/`. It doesn't append to an existing `.gitignore` either; it prints the line to add. `--dry-run` shows what would be created and writes nothing.

## The audit

13 checks. Each passes (2 points), warns (1) or fails (0), and the score is the share of points out of 100. Every warning and failure comes with the fix. The command exits 1 if any check fails, so it can gate CI.

| Check | Fails or warns when |
| --- | --- |
| `claude-md` | there is no CLAUDE.md (fail) |
| `claude-md-size` | CLAUDE.md is over 300 lines, since it loads into every session (warn) |
| `claude-md-commands` | no test command in backticks (warn) |
| `claude-md-todo` | `TODO(foundry)` lines are still there (warn) |
| `settings` | `.claude/settings.json` is missing (warn) or not valid JSON (fail) |
| `settings-secrets` | nothing denies reading `.env` files (warn) |
| `settings-broad` | the allow list has `Bash`, `Bash(*)` or similar, or `defaultMode` is `bypassPermissions` (fail) |
| `local-ignored` | `.claude/settings.local.json` is not gitignored (warn) |
| `secrets-tracked` | git tracks a `.env`, `.pem` or private SSH key file; templates like `.env.example` are fine (fail) |
| `hook-scripts` | a project hook in settings calls a script under `.claude/` that doesn't exist (fail) |
| `agents` | an agent has no name or description (fail) or no tools list, which gives it every tool (warn) |
| `skills` | a skill has no description, which is how Claude picks it (warn) |
| `mcp-config` | `.mcp.json` is broken (fail) or holds something that looks like a literal API key or token instead of a `${VAR}` reference (fail) |

A fresh `foundry init` scores 96: everything passes except the TODO line. Fill it in and the score is 100.

## Limits

- The audit checks structure, not quality. A CLAUDE.md can pass every check and still give poor guidance.
- The secret patterns in `.mcp.json` cover common key formats (OpenAI-style `sk-`, GitHub, Slack, AWS, bearer tokens). Others can slip through. Use a real secret scanner too.
- The `.env.*` deny rule also blocks `.env.example`. Remove that rule, or allow the file by name, if Claude needs to read it.
- Foundry writes `.claude/` for one project. It doesn't touch your user settings in `~/.claude`.
- It needs `jq`. macOS 15 and later include it; on older Macs run `brew install jq`.

## Tests

`bash tests/run.sh` runs 142 checks: every template's front matter and JSON, init for all five types (each then filled in and audited at 100), the never-overwrite guarantee down to the byte, dry runs, dangling symlinks, command detection for each toolchain, and every audit check both passing and failing. CI runs them on Linux and on macOS's own bash 3.2.
