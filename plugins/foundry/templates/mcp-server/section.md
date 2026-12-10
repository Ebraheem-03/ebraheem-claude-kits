## MCP server rules

- Each tool's name, description and input schema are the contract with the model. Changing one is a breaking change: say so in the commit message.
- Tool descriptions say what the tool does, when to use it and what it returns, in plain words. The model reads them to choose a tool.
- Validate every tool input against its schema and return a clear error message instead of throwing.
- Never log secrets or full request payloads. Log the tool name, duration and outcome.
- Test new or changed tools with `/test-tools` before saying they work.
