---
name: implement
description: Carry out the plan of a task file one step at a time. Use after plan; use again after a failing test.
---

# Implement

Start only when `## Plan review` says `Verdict: approved` and `## Acceptance` is locked.

For the first unticked step:

1. Make the change. Follow AGENTS.md "Simplicity first", "Surgical changes", "Structure".
2. Run the step's verify command. Never edit a file listed in `Tests:` (AGENTS.md "Review and acceptance").
   - Result as expected: tick the step (`- [x]`), add one line to `## Log`: step, command, result.
   - Otherwise: fix the cause, run again (AGENTS.md "Goal-driven execution").
3. Next step. All ticked: skill `test`.
