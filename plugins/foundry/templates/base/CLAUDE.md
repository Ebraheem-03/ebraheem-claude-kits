# {{NAME}}

This repo is {{LABEL}}. TODO(foundry): say in one or two sentences what it does and who uses it.

## Commands

{{COMMANDS}}

## How to work here

- Read the code you are changing and its tests first.
- Keep changes small and in the style of the code around them.
- Run the tests before you say a change is done, and report the exact command and result.
- Never read or print secrets. `.env` files, `secrets/` and `.pem` files are blocked in `.claude/settings.json`.
- Ask before adding a dependency, changing a public interface or deleting files.

{{TYPE_SECTION}}

## Where things are

- `.claude/settings.json`: permissions shared by everyone on this repo. Personal overrides go in `.claude/settings.local.json`, which stays out of git.
- `.claude/agents/`: subagents for this repo.
- `.claude/skills/`: repeatable workflows, run as slash commands.
