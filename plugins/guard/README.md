# Guard

Guard checks each shell command and file access before Claude Code runs it, and stops the ones that can wreck a machine or leak a secret. Claude gets a one-line reason and a safer way to do the job, so it can carry on instead of retrying.

```
claude plugin marketplace add Ebraheem-03/ebraheem-claude-kits
claude plugin install guard@ebraheem-claude-kits
```

## What it blocks

| Rule | Blocked | Still allowed |
| --- | --- | --- |
| Deleting root or home | `rm -rf /`, `rm -rf ~`, `rm -fr $HOME`, `--no-preserve-root` | `rm -rf node_modules`, `rm -rf ~/projects/app/dist` |
| Force push | `git push --force`, `git push -f`, `git push origin +main` | `git push --force-with-lease` |
| Hard reset | `git reset --hard` | `git reset --soft`, `git stash` |
| Running a script straight from the network | `curl ... \| sh`, `wget ... \| bash`, `bash <(curl ...)`, `sh -c "$(curl ...)"` | `curl ... -o install.sh`, `curl ... \| jq` |
| Root rights | `sudo ...`, `doas ...` | the same command without sudo |
| Secret files | reading `.env`, `.env.*`, `*.env`, `*.pem`, private SSH keys and anything else in `~/.ssh`, through Read, Edit, Write, Grep or shell commands like `cat`, `grep`, `cp` and `source` | `.env.example` and other templates, `*.pub`, `~/.ssh/config`, `echo ".env" >> .gitignore` |

It checks every part of a chained command, so `npm test && sudo make install` is caught too.

## How it works

One `PreToolUse` hook runs on Bash, Read, Edit, MultiEdit, Write, NotebookEdit and Grep. When a call matches a rule, the hook returns a `deny` decision with the reason. Otherwise it prints nothing and your normal permission settings decide. The hook never approves anything on its own.

## Limits

- Guard reads commands as text. Someone determined to get past it can do so with `eval`, variables, base64 or a script file. It is there to catch honest mistakes.
- For real isolation, also use Claude Code's permission rules and sandboxing, and keep secrets out of the project folder.
- Glob is not checked, because listing file names does not reveal their contents.
- If `jq` is missing, Guard skips its checks and says so on stderr rather than blocking every tool call. macOS 15 and later include `jq`; on older Macs run `brew install jq`.
- There are no per-rule switches yet. To turn Guard off, run `claude plugin disable guard@ebraheem-claude-kits`.

## Tests

`bash tests/run.sh` runs 84 cases: 46 commands and file calls that must be blocked, 33 that must pass, plus bad input and the wording of the reason. CI runs them on Linux and on macOS's own bash 3.2.
