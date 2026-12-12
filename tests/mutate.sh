#!/bin/sh
# scripts/mutate per stack: the fixture's tests pass it, a weakened test fails it.
# Slow and downloads the mutation tools (gremlins, cosmic-ray must already be on PATH, StrykerJS,
# Stryker.NET), so it is not one of tests/e2e*.sh. usage: sh tests/mutate.sh [go python js dotnet]
root=$(cd "$(dirname "$0")/.." && pwd)
stack=go
. "$root/tests/lib.sh"
script=scripts/mutate
skip() { echo "SKIP $1"; skips=$((skips + 1)); }

for s in ${@:-go python js dotnet}; do
  stack=$s
  case $s in
  go)
    setup
    expect "go: fixture tests kill the mutants" ok "Test efficacy: 100.00%"
    printf 'package billing\n\nimport "testing"\n\nfunc TestTotal(t *testing.T) {\n\tif got := Total(nil); got != 0 {\n\t\tt.Errorf("got %%d", got)\n\t}\n}\n' > "$r/features/billing/billing_test.go"
    expect "go: test that never runs the loop" fail "MUTATION:"
    ;;
  python)
    command -v cosmic-ray >/dev/null || { skip "python: cosmic-ray not on PATH (pip install cosmic-ray)"; continue; }
    setup
    expect "python: fixture tests kill the mutants" ok ""
    printf 'from sample.features.auth.auth import valid\n\n\ndef test_valid():\n    assert valid("alice", "pw")\n' > "$r/sample/features/auth/test_auth.py"
    expect "python: test with only the happy path" fail "MUTATION:"
    # a venv inside the repo and a tests/ helper are not code under test
    mkdir -p "$r/venv/Lib/site-packages/pkg" "$r/tests" && printf 'def f(a, b):\n    return a + b > 1\n' | tee "$r/venv/Lib/site-packages/pkg/m.py" > "$r/tests/helpers.py"
    cp "$root/fixtures/python-sample/sample/features/auth/test_auth.py" "$r/sample/features/auth/test_auth.py"
    expect "python: venv/ and tests/ are not mutated" ok ""
    ;;
  js)
    setup
    (cd "$r" && npm ci --no-fund --no-audit >/dev/null 2>&1 && npm i -D @stryker-mutator/core@10.1.1 --no-fund --no-audit >/dev/null 2>&1) \
      || { echo "FAIL js: npm install"; failures=$((failures + 1)); continue; }
    expect "js: fixture tests kill the mutants" ok "greater than or equal to break threshold"
    printf 'import assert from "node:assert/strict";\nimport { test } from "node:test";\nimport { valid } from "./auth.ts";\n\ntest("valid", () => {\n  assert.equal(valid("alice", "pw"), true);\n});\n' > "$r/src/features/auth/auth.test.ts"
    expect "js: test with only the happy path" fail "MUTATION:"
    # the fixture's own test under another name node --test runs: it must not be mutated itself
    rm "$r/src/features/auth/auth.test.ts" && cp "$root/fixtures/js-sample/src/features/auth/auth.test.ts" "$r/src/features/auth/auth_test.ts"
    expect "js: a *_test.ts file still runs" ok "greater than or equal to break threshold"
    if printf '%s' "$out" | grep -q 'auth_test\.ts'; then
      echo "FAIL js: auth_test.ts was mutated"; failures=$((failures + 1))
    else echo "PASS js: *_test.ts is not mutated"; fi
    ;;
  dotnet)
    command -v dotnet >/dev/null || { skip "dotnet: no SDK"; continue; }
    setup
    # 4.16.0: 5.x did not install with SDK 8 here ("DotnetToolSettings.xml was not found").
    (cd "$r" && dotnet new tool-manifest >/dev/null 2>&1 && dotnet tool install dotnet-stryker --version 4.16.0 >/dev/null 2>&1) \
      || { echo "FAIL dotnet: tool install"; failures=$((failures + 1)); continue; }
    expect "dotnet: fixture tests kill the mutants" ok "The final mutation score is 100.00 %"
    sed -i '/InlineData("  ", "pw", false)/d; /InlineData("alice", "", false)/d' "$r/features/Auth.Tests/CredentialsTests.cs"
    expect "dotnet: test with only the happy path" fail "MUTATION:"
    ;;
  *) echo "unknown stack $s"; exit 2 ;;
  esac
done
finish
