## RAG service rules

- The golden eval set in `evals/golden/` is the referee. Never edit it to make a change pass; Claude is blocked from editing it in `.claude/settings.json`.
- Changes to chunking, embeddings, retrieval or prompts need an eval run before and after. Use `/eval-before-merge`.
- Report retrieval and answer quality as numbers from the eval run, never as impressions.
- Every answer the service gives must be traceable to the retrieved sources. Don't remove citations to make output shorter.
