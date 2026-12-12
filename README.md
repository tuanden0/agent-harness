# agent-harness

A kit you drop into a repo so Claude Code, Codex and Gemini CLI follow the same flow: **input > plan > implement > test**.
The rules live in one place, `AGENTS.md`. What enforces them is `sh scripts/check`, which an agent and CI can both run.

Sources (paraphrased, not copied):
- Karpathy: the 4 rules of forrestchang/andrej-karpathy-skills: Think before coding, Simplicity first, Surgical changes, Goal-driven execution.
- Lauren Tan (@poteto): the trust pyramid (structure > lint/tests > runtime > prose > human review); a repeated mistake becomes a lint rule; strict compilers, no escape hatches; ban ~99% of comments (they go stale, nothing enforces them, and they let an agent excuse a shortcut), enforced by a check instead of prose; a green build is not proof. Sources: her pstack plugin (cursor/plugins), the talk "All Code Is Slop (Except Mine)".
- Dune: 5 rules as retold in Dahhrk/dark-factory `docs/dune-method.md`; the original framework is not public.

## Install

### Requirements

Code lives in `features/<name>/`, shared code in `internal/`. Pick the stack of your repo:

| Stack | Target repo needs | Tools on PATH |
|---|---|---|
| `go` | `go.mod`, `features/` at the module root | `go`, `gofmt` |
| `python` | a `features/` folder anywhere in the package | `python3`, `python` or `py`, `ruff`, `pytest` |
| `dotnet` | exactly one `.sln` / `.slnx` at the root; each feature is a project `features/<Name>/`, tests in `features/<Name>.Tests/` | `dotnet` (SDK 8+) |
| `js` | `src/features/<name>/`, `src/internal/`; `tsconfig.json` with `"strict": true`; devDependencies `prettier typescript@^6 dependency-cruiser @types/node`, then `npm ci` | `node` 24+, `npm` |

The scripts are POSIX `sh`: on Windows, run them from Git Bash.

### Steps

1. Get the kit:

   ```sh
   git clone https://github.com/tuanden0/agent-harness.git
   H=$PWD/agent-harness
   ```

2. Copy the shared kit and your stack into your repo (replace `go` with `python`, `dotnet` or `js`):

   ```sh
   cd your-repo
   cp -rn "$H/kit/." "$H/stacks/go/." .
   mkdir -p .claude && cp -rn .agents/skills .claude/
   ```

   `-n` never overwrites an existing file. If your repo already has `AGENTS.md`, `CLAUDE.md` or `.gemini/settings.json`,
   merge them by hand (for Gemini: add `"context": {"fileName": ["AGENTS.md"]}`).

3. Run the check. Exit 0 means the repo passes every gate:

   ```sh
   sh scripts/check
   ```

4. CI: make `sh scripts/check` a required job on every pull request, and add `sh scripts/check-locks origin/main`
   (see "Trust model" below). Without CI, the gates run only when an agent runs them.

### Update the kit later

`cp -rn` skips files that already exist, so copy `scripts/` and the skills with `cp -r`:

```sh
cp -r "$H/kit/scripts/." "$H/stacks/<lang>/scripts/." scripts/
rm -rf .agents/skills .claude/skills
cp -r "$H/kit/.agents/skills" .agents/ && cp -r .agents/skills .claude/
```

Merge `AGENTS.md` by hand.

### Agents

| Agent | Reads the rules | Reads the skills |
|---|---|---|
| Claude Code | `CLAUDE.md` → `@AGENTS.md` | `.claude/skills` (a copy) |
| Codex | `AGENTS.md` | `.agents/skills` (per the docs, not tried) |
| Gemini CLI | `AGENTS.md` via `.gemini/settings.json` | `.agents/skills` (per the docs, not tried) |

Claude Code does not read `.agents/skills`, so it needs the `.claude/skills` copy; `check-kit` fails when the two differ.
Edit skills in `.agents/skills`, then: `rm -rf .claude/skills && cp -r .agents/skills .claude/skills`.

## What the check enforces

Per stack:

- JS/TS: `typescript` 7.0 makes dependency-cruiser read 0 modules and still report no violations; `check-stack` fails on that warning.
  Tests run with `node --test` directly on `.ts` files.
- .NET: one project per feature, so the compiler already refuses a type from another feature. `check-stack` reads the references
  MSBuild evaluated (`dotnet msbuild -getItem`, SDK 8+), so it also catches references from `Directory.Build.props`, through a
  `$(Property)`, and linked `.cs` files. A project `features/<Name>.<anything>` (`.Tests`, `.IntegrationTests`) belongs to feature
  `<Name>`. `internal/` must not reference `features/`. A new project needs `dotnet sln add`, or the check fails.
- The folder name `features/` is reserved for features: any other `features/` folder (for example behave's `features/steps`)
  is treated as a feature too.

Comments: code in `features/` and `internal/` (JS: `src/features/`, `src/internal/`) carries no comments, doc comments and
Python docstrings included. Only two kinds stay: a license header (a comment group before the first code, followed by a blank line,
holding `SPDX-License-Identifier:` or `Copyright (c)` / `Copyright <year>`) and machine directives (`//go:`, a shebang, a Python
encoding line, `/// <reference>`). There is no exemption for generated code (an agent can type a `DO NOT EDIT` header itself):
keep generated code outside `features/` and `internal/`.

Type escape hatches fail too: in TS `any`, `as` (except `as const`), `<T>x`, `!` (non-null, definite assignment), and a tsconfig
that is not strict or turns a strict flag off; in C# `!`, `dynamic`, `#nullable disable`, and a project without
`<Nullable>enable</Nullable>`; in Go `import "unsafe"`. Python has no type checker in its stack, so it is not checked.

.NET uses a small awk lexer: Roslyn ships in the SDK only as compiler internals, and calling it would mean building a helper project
on every check. Every word `dynamic` (except after a dot) is reported, member names included: rename them.

## Layout

```
kit/                    shared by every language, copied into the target repo
  AGENTS.md             rules + flow (the single source)
  CLAUDE.md             "@AGENTS.md" (Claude Code adapter)
  .gemini/settings.json context.fileName = AGENTS.md (Gemini CLI adapter)
  .agents/skills/       intake, plan, review-plan, implement, test (Codex and Gemini read them directly)
  .harness/tasks/       _template.md: one file per task
  scripts/check         the one done command = check-kit + check-stack
  scripts/check-kit     task files have "Done check:", "verify:", an approved review, acceptance tests matching their lock; .claude/skills matches .agents/skills
  scripts/acceptance-hash  hash of the acceptance tests, the value for "Locked:"
  scripts/mutate        mutation testing of the stack (slow, not part of check)
  scripts/check-locks   CI: locked tests and locks unchanged since the base; code only after a landed review
stacks/go/scripts/check-stack       gofmt, go vet, features/* boundary, comments + import "unsafe" (scripts/lint.go), go test
stacks/python/scripts/check-stack   ruff format, ruff check, boundary (scripts/boundary.py), comments + docstrings (scripts/comments.py), pytest
stacks/dotnet/scripts/check-stack   projects in the solution, ProjectReference boundary + Nullable enable, comments + #pragma warning disable + escape hatches (!, dynamic, #nullable disable), build -warnaserror, dotnet format, dotnet test
stacks/js/scripts/check-stack       prettier --check src, tsc, dependency-cruiser (.dependency-cruiser.cjs), comments + escape hatches + tsconfig strict (scripts/lint.mjs), node --test
fixtures/<lang>-sample/ sample repos for e2e
tests/e2e.sh            kit gates + Go: a clean repo passes, every violation fails
tests/e2e-python.sh     Python gates
tests/e2e-dotnet.sh     .NET gates
tests/e2e-js.sh         JS/TS gates
tests/mutate.sh         scripts/mutate per stack: fixture tests pass, weak tests are caught (slow, downloads tools)
tests/lib.sh            setup / expect shared by tests/e2e*.sh
```

## A task through the flow

Each phase is its own agent session; the task file is the only thing passed between sessions.

```sh
claude -p "Use the intake skill, then the plan skill: <task>. Task file: .harness/tasks/<slug>.md"   # A: writes the plan
codex exec "Use the review-plan skill on .harness/tasks/<slug>.md"                                   # B: reviews, writes + locks acceptance tests
claude -p "Use the implement skill, then the test skill, on .harness/tasks/<slug>.md"               # C: code + evidence
```

B should be another agent (Codex, Gemini) or at least a new session: it does not see A's reasoning, and it writes the acceptance
tests before the code exists, so it does not know which cases the code handles. `scripts/check` blocks every ticked step until
`Verdict: approved`, and blocks when a file in `Tests:` no longer matches the `Locked:` hash.

Trust model:
- `scripts/check` (local) catches an accidental edit to an acceptance test. An agent that edits a test on purpose and re-locks it
  is not stopped locally, because it has full access to the repo.
- `scripts/check-locks <base>` (CI, needs git) stops that: compared with the base commit, locked tests and the `Tests:`/`Locked:`
  lines must not change, and code may change only when an approved, locked task existed before. So the review lands as its own
  change before the code. Add to CI: `sh scripts/check-locks origin/main`.
- `Reviewed-by:` is self-reported by the agent; the proof of who reviewed is the person or CI that started session B.
- Still open: test configuration outside the locked folder (for example a `conftest.py` in a parent folder, test runner flags)
  can still disable acceptance tests; whoever reviews the diff must watch those files.

Task file after B (shortened):

```md
## Input
Planned-by: claude-opus-5-5
Done check: go test ./features/auth/... -> Valid("alice", "   ") == false; Valid("alice", " pw ") == true

## Plan
- [ ] 1. features/auth/auth.go: trim the password before comparing — verify: go test ./features/auth/...

## Plan review
Reviewed-by: codex
Verdict: approved

## Acceptance
Tests: features/auth/blank_password_test.go
Locked: ed64fa1a…   (sh scripts/acceptance-hash .harness/tasks/<slug>.md)
```

## Add a language

Create `stacks/<lang>/scripts/check-stack` (format, lint, boundary, comments, tests; a missing tool fails) and `fixtures/<lang>-sample/`.
Do not edit files in `kit/`.

## Develop the harness

```sh
for t in tests/e2e*.sh; do sh "$t" || break; done
```

## Mutation testing

Green tests do not prove the tests catch bugs. `sh scripts/mutate` breaks the code on purpose (`==` to `!=`, `+` to `-`) and runs
the tests; a surviving mutant is a missing test case. The threshold is a fixed 80%. It is slow, so it is not part of `scripts/check`;
the `test` skill and CI run it on the whole repo (it takes no path: a wrong path filter once made it mutate 0 lines and still pass).

| stack | tool | install into the repo |
|---|---|---|
| go | gremlins v0.8.0 (`go run`, downloads itself) | nothing |
| python | cosmic-ray (mutmut needs `fork`, which Windows lacks) | `pip install cosmic-ray` |
| js | StrykerJS, command runner `node --test` | `npm i -D @stryker-mutator/core` |
| dotnet | Stryker.NET, local tool | `dotnet new tool-manifest && dotnet tool install dotnet-stryker` |

Notes: Python skips the `==`/`!=` to `is`/`is not` mutants (almost always equivalent). cosmic-ray edits files in place and then
restores them: do not edit the repo while it runs. dotnet-stryker 5.x does not install with SDK 8; 4.16.0 does.
