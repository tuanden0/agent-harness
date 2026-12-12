---
name: intake
description: Start a task: turn the request into a task file with a runnable done check. Use first, before any plan or code.
---

# Intake

1. Copy `.harness/tasks/_template.md` to `.harness/tasks/<slug>.md`.
2. Fill `## Input`:
   - Goal: one line, in your own words.
   - Done check: a command and its expected result, e.g. `go test ./features/auth/... -> TestLoginEmpty passes`.
   - Proof wanted: what the user should see at the end (output, response, screenshot).
   - Known: files read, current behavior, the bug's repro path.
   - Constraints: what must not change.
   - Assumptions: one per line.
3. Read the files and ask what is unclear now, not after the code (AGENTS.md "Think before coding").
4. Run `sh scripts/check`. It fails on an empty `Done check:`.
5. Next: skill `plan`.
