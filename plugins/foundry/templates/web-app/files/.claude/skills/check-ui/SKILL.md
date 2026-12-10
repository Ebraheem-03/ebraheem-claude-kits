---
name: check-ui
description: Check a UI change in the browser at phone and desktop widths, plus an accessibility review. Use after changing a page or component and before saying it is done.
---

# Check the UI

1. Start the dev server with the command from CLAUDE.md, in the background.
2. Open the changed pages at 390 px and 1280 px wide, with whatever browser tool this session has. Look for overflow, overlap and cut-off text.
3. Ask the `ui-reviewer` agent to review the changed components.
4. Stop the dev server. Report what you checked, at which widths, and what you fixed.
