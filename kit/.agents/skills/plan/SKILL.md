---
name: plan
description: Write the plan of a task file: data shape, then steps that each carry a verify command. Use after intake, before code.
---

# Plan

1. Under `## Plan`, write `Data shape:`: the types or records the change reads and writes.
2. One line per step: `- [ ] N. <file>: <change> — verify: <cmd>`.
   - Verify commands per AGENTS.md "Goal-driven execution". Acceptance tests are not plan steps:
     the reviewer writes them (AGENTS.md "Review and acceptance").
   - A new feature gets a new folder `features/<name>/` (AGENTS.md "Structure" 4).
   - Code shared by two features goes in `internal/<name>/` (AGENTS.md "Structure" 2).
3. Drop any step that does not trace to the goal (AGENTS.md "Simplicity first").
4. Run `sh scripts/check`. It fails on a step without `verify:`.
5. Fill `Planned-by:` with your agent and model (the check fails a started task without it).
6. Next: a new session runs skill `review-plan` on this task file.
