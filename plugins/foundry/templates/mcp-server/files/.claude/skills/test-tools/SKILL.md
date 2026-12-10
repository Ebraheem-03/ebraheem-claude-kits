---
name: test-tools
description: Exercise this MCP server's tools with valid and invalid input before a release or after changing a tool. Use when the user says test the tools, check the server or before publishing.
---

# Test the MCP tools

1. Build the server with the build command from CLAUDE.md.
2. Ask the `mcp-contract-tester` agent to test every tool changed since the last release (`git diff` against the last tag), or every tool if there is no tag.
3. To try a tool by hand, the MCP Inspector runs it without a client: `npx @modelcontextprotocol/inspector --cli <server start command> --method tools/list`.
4. To use the dev build inside Claude Code, add it with `claude mcp add --scope project <name> -- <server start command>`. That writes `.mcp.json`; keep secrets out of it and use `${VAR}` references instead.
5. Report every tool as pass or fail.
