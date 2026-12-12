#!/bin/sh
# Kit gates (task file, skills drift) and the Go stack, on fixtures/go-sample in a temp dir:
# clean passes, every violation fails with its message.
root=$(cd "$(dirname "$0")/.." && pwd)
stack=go
. "$root/tests/lib.sh"

leak() { # leak <file> <package>: a file that imports billing from inside auth
  printf 'package %s\n\nimport "example.com/sample/features/billing"\n\nvar _ = billing.Total\n' "$2" > "$r/features/auth/$1"
}

task() { printf '%b' "$1" > "$r/.harness/tasks/t.md"; }

# reviewed <planner> <reviewer> <verdict> <tests>: a task with a ticked step and a review;
# Locked: is the real hash of <tests> (empty when <tests> is empty or none).
reviewed() {
  task "## Input\n\nPlanned-by: $1\nDone check: go test ./...\n\n## Plan\n\n- [x] 1. a.go: x — verify: go test ./...\n- [ ] 2. b.go: y — verify: go vet ./...\n\n## Plan review\n\nReviewed-by: $2\nVerdict: $3\n\n## Acceptance\n\nTests: $4\nLocked:\n"
  case "$4" in ""|none*) return ;; esac
  lock=$(cd "$r" && sh scripts/acceptance-hash .harness/tasks/t.md) || return
  sed -i "s/^Locked:.*/Locked: $lock/" "$r/.harness/tasks/t.md"
}

setup; reviewed claude-a codex-b approved features/auth/auth_test.go
expect "clean repo with an approved, locked task" ok "check: ok"

setup; task '## Input\n\nDone check: go test ./...\n\n## Plan\n\n- [ ] 1. a.go: x — verify: go test ./...\n'
expect "plan not reviewed yet, nothing ticked" ok "check: ok"

setup; reviewed claude-a "" "" ""
expect "ticked step without a review" fail "plan is not approved"

setup; reviewed claude-a codex-b changes features/auth/auth_test.go
expect "ticked step after Verdict: changes" fail "plan is not approved"

setup; reviewed claude-a Claude-A approved features/auth/auth_test.go
expect "reviewer is the planner" fail "reviewer must differ from planner"

setup; reviewed claude-a codex-b approved ""
expect "ticked step without acceptance tests" fail "## Acceptance has no Tests:"

setup; reviewed claude-a codex-b approved "none — docs only"
expect "Tests: none approved by the reviewer" ok "check: ok"

setup; reviewed claude-a codex-b approved features/auth/auth_test.go; sed -i 's/^Locked:.*/Locked:/' "$r/.harness/tasks/t.md"
expect "acceptance tests not locked" fail "Locked: is empty"

setup; reviewed claude-a codex-b approved features/auth/auth_test.go; sed -i 's/"alice", "", false/"alice", "x", true/' "$r/features/auth/auth_test.go"
expect "locked acceptance test edited" fail "acceptance tests changed after the lock"

setup; reviewed claude-a codex-b approved "features/auth/auth_test.go features/billing/billing_test.go"; rm "$r/features/billing/billing_test.go"
expect "locked acceptance test deleted" fail "acceptance test features/billing/billing_test.go is missing"

# --- bypasses found in review: each must still fail ---
tf="$r/.harness/tasks/t.md"
setup; reviewed claude-a codex-b approved features/auth/auth_test.go; sed -i 's/^Verdict: approved/Verdict: changes\nVerdict: approved/' "$tf"
expect "second Verdict line in Plan review" fail "duplicate Verdict: line"

setup; reviewed claude-a codex-b changes features/auth/auth_test.go; printf '\n## Log\n\nVerdict: approved\nTests: none of them fail\n' >> "$tf"
expect "Verdict and Tests lines outside their section are ignored" fail "plan is not approved"

setup; reviewed claude-a codex-b approved features/auth/auth_test.go; sed -i 's/^Tests:.*/Tests: none — no behavior/' "$tf"
expect "Tests switched to none while a lock exists" fail "says Tests: none but Locked: is set"

setup; reviewed claude-a codex-b approved features/auth/auth_test.go; sed -i 's/- \[x\]/- [ ]/' "$tf"; sed -i 's/"alice", "", false/"alice", "x", true/' "$r/features/auth/auth_test.go"
expect "lock still checked after unticking every step" fail "acceptance tests changed after the lock"

setup; reviewed claude-a codex-b approved features/auth/auth_test.go; sed -i 's/^## Plan$/## Steps/' "$tf"
expect "Plan heading renamed" fail "has no ## Plan section"

setup; reviewed claude-a "" "" ""; sed -i 's/^- \[x\] 1\./1. [x]/' "$tf"
expect "numbered checkbox counts as a ticked step" fail "plan is not approved"

setup; task '## Input\n\nDone check: go test ./...\n\n## Plan\n\n- [ ] 1. a.go: x — verify: go test ./...\n\n## Evidence\n\n- ran it\n'
expect "Evidence written without a review" fail "plan is not approved"

setup; reviewed "" claude-a approved features/auth/auth_test.go
expect "Planned-by empty" fail "Planned-by: is empty"

setup; reviewed claude-a codex-b approved features/auth/auth_test.go; sed -i 's/^Verdict: approved$/Verdict: approved  /; s/^\(Locked: .*\)$/\1  /' "$tf"
expect "trailing spaces after Verdict and Locked" ok "check: ok"

setup; reviewed claude-a codex-b approved features/auth/auth_test.go; sed -i 's#^Tests:.*#Tests: nonexistent_test.go#' "$tf"
expect "Tests path that starts with none and does not exist" fail "acceptance test nonexistent_test.go is missing"

setup; mkdir -p "$r/features/auth/acceptance" && printf 'package acceptance_test\n\nimport (\n\t"testing"\n\n\t"example.com/sample/features/auth"\n)\n\nfunc TestBlank(t *testing.T) {\n\tif !auth.Valid("a", "b") {\n\t\tt.Fatal("want valid")\n\t}\n}\n' > "$r/features/auth/acceptance/blank_test.go"
reviewed claude-a codex-b approved features/auth/acceptance
expect "acceptance folder locked" ok "check: ok"
printf 'package acceptance_test\n\nimport (\n\t"os"\n\t"testing"\n)\n\nfunc TestMain(m *testing.M) { os.Exit(0) }\n' > "$r/features/auth/acceptance/main_test.go"
expect "TestMain added inside the locked folder" fail "acceptance tests changed after the lock"

# --- scripts/check-locks (CI): history decides, not the current files ---
commit() { (cd "$r" && git add -A && git -c user.name=e2e -c user.email=e2e@example.invalid commit -qm "$1"); }
# locks <name> <ok|fail> <text> <base ref>
locks() {
  out=$(cd "$r" && sh scripts/check-locks "$4" 2>&1); code=$?
  if { [ "$2" = ok ] && [ $code -eq 0 ]; } || { [ "$2" = fail ] && [ $code -ne 0 ] && printf '%s' "$out" | grep -qF -- "$3"; }; then echo "PASS $1"
  else echo "FAIL $1: exit $code"; printf '%s\n' "$out" | sed 's/^/    /'; failures=$((failures + 1)); fi
}
review_landed() { setup; (cd "$r" && git init -q); reviewed claude-a codex-b approved features/auth/auth_test.go; commit review; base=$(cd "$r" && git rev-parse HEAD); }

review_landed; printf '\n// Total keeps cents.\n' >> "$r/features/billing/billing.go"; commit code
locks "code after a landed review" ok "" "$base"

review_landed; sed -i 's/"alice", "", false/"alice", "x", true/' "$r/features/auth/auth_test.go"; commit dodge
locks "locked test edited in the change set" fail "LOCK: features/auth/auth_test.go changed since" "$base"

review_landed; sed -i 's/"alice", "", false/"alice", "x", true/' "$r/features/auth/auth_test.go"; lock=$(cd "$r" && sh scripts/acceptance-hash .harness/tasks/t.md); sed -i "s/^Locked:.*/Locked: $lock/" "$tf"; commit relock
locks "deliberate re-lock in the change set" fail "changed its Tests: or Locked: line" "$base"

review_landed; rm "$tf"; commit drop
locks "task file deleted" fail "was deleted" "$base"

setup; (cd "$r" && git init -q); reviewed claude-a codex-b approved features/auth/auth_test.go; sed -i 's/^Locked:.*/Locked:/; s/- \[x\]/- [ ]/' "$tf"; commit "review without lock"; base=$(cd "$r" && git rev-parse HEAD)
sed -i 's/"alice", "", false/"alice", "x", true/' "$r/features/auth/auth_test.go"; lock=$(cd "$r" && sh scripts/acceptance-hash .harness/tasks/t.md); sed -i "s/^Locked:.*/Locked: $lock/" "$tf"; printf '\n// x\n' >> "$r/features/billing/billing.go"; commit selflock
locks "review landed without a lock" fail "no task was approved, locked and open" "$base"

# the base closes the task after the branch was cut; the branch must be judged from where it started
review_landed; main=$(cd "$r" && git rev-parse --abbrev-ref HEAD); (cd "$r" && git branch -q feat); sed -i 's/- \[ \]/- [x]/' "$tf"; commit "close task"
(cd "$r" && git checkout -q feat); printf '\n// y\n' >> "$r/features/billing/billing.go"; commit feat
locks "base moved on after the branch was cut" ok "" "$main"

setup; mkdir -p "$r/features/auth/acceptance" && printf 'package acceptance_test\n\nimport (\n\t"testing"\n\n\t"example.com/sample/features/auth"\n)\n\nfunc TestValid(t *testing.T) {\n\tif !auth.Valid("a", "b") {\n\t\tt.Fatal("want valid")\n\t}\n}\n' > "$r/features/auth/acceptance/x_test.go"
reviewed claude-a codex-b approved features/auth/acceptance; touch "$r/features/auth/acceptance/.DS_Store"
expect "hidden file in the locked folder is ignored" ok "check: ok"

setup; (cd "$r" && git init -q); commit fixture; base=$(cd "$r" && git rev-parse HEAD); reviewed claude-a codex-b approved features/auth/auth_test.go; printf '\n// x\n' >> "$r/features/billing/billing.go"; commit both
locks "code in the same change set as its review" fail "no task was approved, locked and open" "$base"

# gofmt rejects CRLF Go files, so this case runs the kit gate alone.
setup; reviewed claude-a codex-b approved features/auth/auth_test.go; sed -i 's/$/\r/' "$r/features/auth/auth_test.go"
if out=$(cd "$r" && sh scripts/check-kit 2>&1); then echo "PASS locked acceptance test checked out with CRLF"
else echo "FAIL locked acceptance test checked out with CRLF"; printf '%s\n' "$out" | sed 's/^/    /'; failures=$((failures + 1)); fi

setup; leak leak.go auth
expect "feature imports feature" fail "BOUNDARY: features/auth imports features/billing"

setup; leak leak_test.go auth
expect "feature imports feature in a test file" fail "BOUNDARY: features/auth imports features/billing"

setup; leak leak_x_test.go auth_test
expect "feature imports feature in an external test package" fail "BOUNDARY: features/auth imports features/billing"

setup; task '## Input\n\nDone check:\n'
expect "empty Done check" fail "Done check is empty"

setup; task '## Input\r\n\r\nDone check:\r\n'
expect "empty Done check with CRLF line endings" fail "Done check is empty"

setup; task '## Input\n\nGoal: x\n'
expect "missing Done check line" fail "has no Done check: line"

setup; task '## Input\n\nDone check: go test ./...\n\n## Plan\n\n- [ ] 1. a.go: x\n'
expect "open plan step without verify" fail "plan step has no verify"

setup; task '## Input\n\nDone check: go test ./...\n\n## Plan\n\n- [x] 1. a.go: x\n'
expect "ticked plan step without verify" fail "plan step has no verify"

setup; printf '//go:build integration\n\npackage auth\n\nimport "example.com/sample/features/billing"\n\nvar _ = billing.Total\n' > "$r/features/auth/leak_integration_test.go"
expect "feature imports feature behind a build tag" fail "BOUNDARY: features/auth imports features/billing"

setup; printf 'package auth\n\nimport (\n\t"strings"\n\n\tb "example.com/sample/features/billing"\n)\n\nvar _ = b.Total\nvar _ = strings.ToLower\n' > "$r/features/auth/leak_alias.go"
expect "feature imports feature in an aliased import block" fail "BOUNDARY: features/auth imports features/billing"

for step in '- [X] 1. a.go: x' '  - [ ] 1. a.go: x' '* [ ] 1. a.go: x' '- [ ] 1. a.go: x — verify:' '- [ ] 1. a.go: x — verify: <cmd>'; do
  setup; task "## Input\n\nDone check: go test ./...\n\n## Plan (draft)\n\n$step\n"
  expect "plan step without a real verify: $step" fail "plan step has no verify"
done

setup; mkdir -p "$r/features/billing/testdata" && printf 'package x\nfunc   Bad() {}\n' > "$r/features/billing/testdata/in.go"
expect "unformatted file under testdata is ignored" ok "check: ok"

setup; printf 'package auth\n\nimport (\n\t// was "example.com/sample/features/billing"\n\t"strings"\n)\n\nvar _ = strings.ToLower\n' > "$r/features/auth/note.go"
expect "commented-out feature import: no BOUNDARY, only COMMENT" fail "COMMENT: features/auth/note.go:4"

setup; printf 'package billing\n\n// Discount is not ready.\nvar Discount = 0\n' > "$r/features/billing/note.go"
expect "line comment in a feature" fail "COMMENT: features/billing/note.go:3: // Discount is not ready."

setup; printf 'package text\n\n/* Trim keeps tabs. */\nvar Tabs = true\n' > "$r/internal/text/note.go"
expect "block comment in internal" fail "COMMENT: internal/text/note.go:3: /* Trim keeps tabs. */"

setup; printf '//go:build go1.21\n\npackage billing\n\n//go:generate echo hi\n\nvar URL = "http://example.com/*x*/"\nvar Raw = `// not a comment`\n' > "$r/features/billing/directive.go"
expect "go: directives and comment-like strings" ok "check: ok"

setup; printf '// Copyright 2026 Example Inc.\n// SPDX-License-Identifier: MIT\n\npackage billing\n\nvar Licensed = true\n' > "$r/features/billing/lic.go"
expect "license header before package" ok "check: ok"

setup; printf '// Copyright 2026 Example Inc.\n\npackage billing\n\n// Copyright 2026 again, but after package.\nvar Licensed = true\n' > "$r/features/billing/lic.go"
expect "copyright text after package is a comment" fail "COMMENT: features/billing/lic.go:5"

setup; printf '// Copyright 2026 Example Inc.\npackage billing\n\nvar Licensed = true\n' > "$r/features/billing/lic.go"
expect "license comment attached to package (no blank line) is a comment" fail "COMMENT: features/billing/lic.go:1"

setup; printf 'package billing\n\nimport "unsafe"\n\nvar Size = unsafe.Sizeof(0)\n' > "$r/features/billing/size.go"
expect "import unsafe" fail 'HATCH: features/billing/size.go:3: import "unsafe"'

setup; printf 'package text\n\n//go:fix inline\nfunc Old() string { return Normalize("") }\n' > "$r/internal/text/old.go"
expect "//go:fix inline directive" ok "check: ok"

setup; printf '// Code generated by hand. DO NOT EDIT.\n\npackage billing\n\nvar Rate = 1\n' > "$r/features/billing/gen.go"
expect "a generated-code header is no exemption" fail "COMMENT: features/billing/gen.go:1"

setup; printf 'package billing\n\n//go:this is prose behind a directive prefix\nvar B = 1\n' > "$r/features/billing/prose.go"
expect "unknown //go: word is a comment" fail "COMMENT: features/billing/prose.go:3"

setup; mkdir -p "$r/cmd/app" && printf '// Command app wires features together.\npackage main\n\nfunc main() {}\n' > "$r/cmd/app/main.go"
expect "comment outside features/ and internal/" ok "check: ok"

# CRLF go.mod: Windows awk strips CR itself, so this case only bites on Linux / macOS.
setup; sed 's/$/\r/' "$r/go.mod" > "$r/go.mod.crlf" && mv "$r/go.mod.crlf" "$r/go.mod"; leak leak.go auth
expect "feature imports feature with a CRLF go.mod" fail "BOUNDARY: features/auth imports features/billing"

setup; echo "drift" >> "$r/.claude/skills/plan/SKILL.md"
expect "claude skills copy drifted" fail "KIT: .claude/skills differs"

setup; printf 'package billing\nfunc   Bad() {}\n' > "$r/features/billing/bad.go"
expect "unformatted Go file" fail "FORMAT:"

setup
expect_missing "STACK: go not found" go gofmt

finish
