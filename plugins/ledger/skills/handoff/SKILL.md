---
name: handoff
description: Write the Ledger handoff notes (goal, next step, files, open decisions) so a fresh session or another agent can continue. Use before /clear, when context is nearly full, or when the user says handoff, wrap up or pause.
---

# Write the handoff notes

Ledger already logs a checkpoint at the end of every turn. Those checkpoints only hold the last message. Your job here is the part a log can't capture: what you were trying to do and what comes next.

1. Write `.claude/ledger/notes.md` in the project root, replacing what is there. Keep it under 40 lines, with these headings:
   - **Goal**: one or two sentences.
   - **Done this session**: short bullets, newest first.
   - **Next step**: the single exact action to take first, with file paths.
   - **Files in play**: paths and one phrase each.
   - **Open decisions**: anything waiting on the user, or "None".
   - **Watch out for**: traps you hit, failing tests, flaky commands.
2. State facts you checked. If you are unsure whether something works, say so.
3. Tell the user in one line that the notes are written and that `/clear` or `claude-resume` will pick them up. HANDOFF.md is rebuilt from these notes when this turn ends.
