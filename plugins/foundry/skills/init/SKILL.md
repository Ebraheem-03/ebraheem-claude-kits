---
name: init
description: Add a Claude Code setup to this repo (CLAUDE.md, shared permissions, agents and skills) from one of five project templates, without overwriting anything. Use when the user says set up Claude Code here, scaffold .claude, foundry init, or starts Claude Code in a repo with no CLAUDE.md.
---

# Set up Claude Code in this repo

Foundry's CLI is at `${CLAUDE_PLUGIN_ROOT}/tools/foundry`. Run it with `bash`.

1. Pick the project type. Run `bash "${CLAUDE_PLUGIN_ROOT}/tools/foundry" types` to list them. Look at the repo for clues:
   - `@modelcontextprotocol/sdk`, `mcp` or `fastmcp` in the dependencies: `mcp-server`
   - a vector store or RAG library (Chroma, pgvector, Pinecone, Qdrant, LlamaIndex, LangChain retrievers) and an evals folder: `rag-service`
   - code that reads pull requests through the GitHub API (Octokit, Probot, `gh pr`): `pr-agent`
   - a web framework (Next.js, Astro, Vite, SvelteKit, Remix, Django templates): `web-app`
   - none of these: `generic`

   If the user named a type, use it. If two fit, ask which one.
2. Preview: `bash "${CLAUDE_PLUGIN_ROOT}/tools/foundry" init <type> . --dry-run`. Show the user the list of files it would create and keep.
3. Run it for real without `--dry-run`. Foundry never overwrites a file that exists; it prints `kept` for those.
4. Replace every `TODO(foundry)` line in CLAUDE.md. Read the README and the code to write what the project does and who uses it. If the test command was not detected, find it in the repo's config or CI files. If you can't tell, ask the user rather than guess.
5. If Foundry printed a note about `.gitignore`, ask before adding `.claude/settings.local.json` to it.
6. Run `bash "${CLAUDE_PLUGIN_ROOT}/tools/foundry" audit .` and fix what it flags in the files Foundry just created. For files that existed before, show the finding and ask first.
7. Tell the user what was created, what was kept, and the final audit score.
