# harness

Kit for agents: `kit/` (shared), `stacks/<lang>/` (one per language), `fixtures/`, `tests/`. See README.md.

- Test: `for t in tests/e2e*.sh; do sh "$t" || break; done` (needs Go; Python needs ruff, pytest; .NET needs the SDK; JS needs node 24+, npm and network for npm ci. On a machine where SDK 10 crashes (Windows CET), run the .NET e2e with `E2E_SETUP_HOOK` retargeting to SDK 8, see tests/lib.sh). Rerun it after every change in kit/ or stacks/. After editing `scripts/mutate`: also run `sh tests/mutate.sh` (slow, downloads tools; Python needs cosmic-ray on PATH).
- Rules for agents live only in `kit/AGENTS.md`; SKILL.md files hold procedure only.
- Adding a language = adding `stacks/<lang>/` + `fixtures/<lang>-sample/`; never edit `kit/`.
- Plan (local, not committed): `.claude/plans/harness-kit/plan.md`.
