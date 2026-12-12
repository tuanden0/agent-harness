# Agent rules

Every agent (Claude Code, Codex, Gemini CLI) reads this file. Rules live here and only here.
Skills in `.agents/skills/` hold procedure and templates; they cite these rules by name.

## Commands

- `sh scripts/check`: the done check of the whole task. Exit 0 passes. Run it before you call the task done;
  each plan step runs its own verify command.
- `sh scripts/check-locks <base ref>`: CI only; acceptance tests and locks unchanged since the review.
- `sh scripts/mutate`: slow; breaks the code on purpose and fails when the tests do not notice.
  Run it before you call the task done.

## Flow: input > plan > implement > test

One task file per task: `.harness/tasks/<slug>.md`, copied from `_template.md`.
It outlives a context reset and lets another agent pick the task up.

| Phase | Do | Gate |
|---|---|---|
| input | Fill `## Input`: goal, done check, proof wanted, what is known, constraints. | mechanical: `Done check:` is filled in |
| plan | Name the data shape. Steps as `- [ ] <step> — verify: <cmd>`. Then a fresh session reviews it. | mechanical: every step has `verify:`; no step ticked before `Verdict: approved` and a matching `Locked:` |
| implement | One step at a time, then its verify command. | mechanical: feature boundaries; prose: the rules below |
| test | `sh scripts/check`, then run the real thing; write what you saw in `## Evidence`. | mechanical: `sh scripts/check` exits 0 |

A failing gate sends you back one phase. Skills: `intake`, `plan`, `review-plan`, `implement`, `test`.

## Review and acceptance

- The plan is reviewed by a session that did not write it, before any code: a new agent process,
  another vendor when you have one. Its name goes in `Reviewed-by:`; it must differ from `Planned-by:`.
  The check cannot prove who reviewed; the human or CI starting that session is the proof.
- The reviewer turns the Done check examples into acceptance tests, before the code exists:
  through the public interface only, in their own folder (`.../acceptance/`), each failing before
  the change. Then it locks them: `Tests:` the folder, `Locked:` = `sh scripts/acceptance-hash <task file>`.
- The implementing session never edits a file listed in `Tests:`. A wrong acceptance test:
  stop, write why in `## Log`, and ask for a new review. Only the reviewer re-locks.
- `Tests: none` only for a change with no behavior to test, and only with the reviewer's approval.
- `sh scripts/check` catches an edited acceptance test. Only CI catches a deliberate re-lock:
  run `sh scripts/check-locks <base ref>` on every change set, and land the review before the code.

## Think before coding

- Read every file the request touches before you plan.
- State your assumptions. Unsure: ask.
- Several readings of the request: list them; do not pick one silently.
- Inputs that disagree (the request and the code, two files, two docs): name the conflict.
- Several ways to do it: give the trade-off and recommend one.
- A simpler approach exists: say so and push back.
- Something is unclear: stop, name what confuses you, ask.

## Simplicity first

- Only the features asked for. No abstraction for code used once.
- No flexibility or configuration nobody asked for.
- No error handling for cases that cannot happen; real inputs at a boundary are not such cases.
- 200 lines that could be 50: rewrite them.
- Changing an API nobody outside the repo uses: migrate every caller and delete the old one in the same change;
  no compatibility layer.

## Surgical changes

- Every changed line traces to the request.
- Do not improve adjacent code, comments or formatting. Do not refactor what works.
- Match the existing style.
- Remove what your change made unused. Mention other dead code; do not delete it.

## Goal-driven execution

- Turn the task into a check: "add validation" becomes "tests for bad input fail, then pass".
- Each plan step has its own verify command; the last step's verify is the done check.
- A bug fix's reproducing test is an acceptance test: it fails for the reported reason before the fix.
- Never weaken or skip a test to get green. A test you think is wrong is a question for the user.
- Loop until the check passes. "Make it work" is not a check.

## Structure

1. The conventional path takes fewer decisions than a shortcut. Copy the nearest existing feature.
2. A forbidden dependency fails in `sh scripts/check`, not in a review comment.
   Code under `features/<a>/` never imports `features/<b>/`; shared code goes in `internal/`.
3. Every stored value has one writer: one function or package owns each write.
4. New work adds new files in its own feature folder, not branches in shared files
   (no growing switch, registry or god file).
5. An exception is narrow, named in the task file, and reviewed as an architecture change.
   A code comment is not where an exception lives.

## Trust

- Trust order: code structure > types, lint, tests > runtime evidence > prose (this file) > human review.
- The same mistake twice: propose a lint rule or an API change in `## Evidence`, not a new line here.
- No comments in `features/` and `internal/`: `sh scripts/check` fails on one. Comments go stale, nothing enforces them,
  and they let an agent excuse a shortcut. A name, a type or a test says why; a check enforces a rule;
  an exception goes in the task file (Structure rule 5). Only a license header (top of the file, blank line after) and
  machine directives stay (`//go:`, a shebang, a Python encoding line, `/// <reference>`). A silenced warning
  (`# noqa`, `@ts-ignore`, `#pragma warning disable`) is fixed at its cause.
- No type escape hatches in `features/` and `internal/`: `sh scripts/check` fails on `any`, `as` (except `as const`),
  `<T>x` and `!` (non-null or definite assignment) in TypeScript, a tsconfig that is not strict, `!`, `dynamic` and `#nullable disable` in C#,
  a project without `<Nullable>enable</Nullable>`, and `import "unsafe"` in Go. Parse untyped data once at the
  boundary into a type; inside, trust the type.
- A green build proves it compiles, not that it works. Run it and write what you saw.
- Passing tests can still miss bugs. A mutant that survives `sh scripts/mutate` is a missing test case:
  add the case; do not exclude the line.
