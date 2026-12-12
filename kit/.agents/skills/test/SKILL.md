---
name: test
description: Close a task: run the done check and record runtime evidence in the task file. Use when every plan step is ticked.
---

# Test

1. Run `sh scripts/check`. Not exit 0: read the first error, go back to skill `implement`.
   A failure you did not expect: check how you observed it (directory, stale build, cache) before the code.
2. Run the done check from `## Input` and the acceptance tests listed in `Tests:`.
3. Run `sh scripts/mutate`. A survivor: add the test case it names, back to step 1.
4. Run the real thing (binary, request, page) for the proof wanted. Write under `## Evidence`:
   the command, what it printed, and whether it matches the goal.
5. Read your full diff. Each line traces to a plan step; remove the rest (AGENTS.md "Surgical changes").
6. A mistake you made twice: propose a lint rule or API change under `## Evidence` (AGENTS.md "Trust").
7. Report: goal, steps done, evidence, open items.
