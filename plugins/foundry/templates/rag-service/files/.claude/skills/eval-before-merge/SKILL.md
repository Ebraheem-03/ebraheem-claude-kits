---
name: eval-before-merge
description: Compare RAG eval results before and after a change to chunking, embeddings, retrieval or prompts. Use before merging any pipeline change.
---

# Eval before merge

1. Ask the `retrieval-evaluator` agent to run the eval on the base branch and on this change.
2. Show the user a before and after table of the metrics, and the questions that changed.
3. If any metric got worse, say so first and ask whether to continue.
4. Don't edit the golden set to improve the numbers. If a golden answer looks wrong, tell the user.
