---
name: review-plan
description: Review the plan of a task file you did not write, then write and lock its acceptance tests. Use in a fresh session after plan, before implement.
---

# Review plan

You did not write this plan. Read only the task file and the code files it names (AGENTS.md "Review and acceptance").

1. Check `## Input` and `## Plan`:
   - each Done check example is concrete: input -> expected result;
   - every step traces to the goal and has a verify command;
   - missing edge cases, a simpler approach, a broken rule of AGENTS.md "Structure".
   - Back each finding with what you checked: a command you ran and its output, or a file:line.
     Leave out what you did not check.
2. Under `## Plan review`: `Reviewed-by:` your agent and model, `Findings:` one line each.
   Changes needed: `Verdict: changes` and stop. Else `Verdict: approved`.
3. Write the acceptance tests from the Done check examples (AGENTS.md "Review and acceptance"):
   one folder per task, e.g. `features/<name>/acceptance/`. Run them; write in `## Log` how they fail now.
4. `Tests:` the folder. `Locked:` the output of `sh scripts/acceptance-hash <task file>`.
   No behavior to test: `Tests: none — <why>`, no lock.
5. Commit the task file and the tests as their own change, before any code (CI runs `scripts/check-locks`).
6. Next: a new session runs skill `implement`.
