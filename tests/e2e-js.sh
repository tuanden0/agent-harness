#!/bin/sh
# JS/TS stack gates on fixtures/js-sample in a temp dir. Kit gates are in tests/e2e.sh.
# devDependencies are installed once with npm ci (as README says) and copied into each case.
root=$(cd "$(dirname "$0")/.." && pwd)
stack=js
. "$root/tests/lib.sh"

cache="$work/cache"
mkdir -p "$cache" && cp "$root/fixtures/js-sample/package.json" "$root/fixtures/js-sample/package-lock.json" "$cache/"
(cd "$cache" && npm ci --no-fund --no-audit >/dev/null 2>&1) || { echo "FAIL npm ci in $cache"; exit 1; }

setup_js() { setup; cp -r "${1:-$cache}/node_modules" "$r/"; }
src() { mkdir -p "$(dirname "$r/src/$1")" && printf '%b' "$2" > "$r/src/$1"; }  # src <path under src/> <source>
want="no-cross-feature: src/features/auth/"

setup_js
expect "clean repo" ok "check: ok"

setup_js; src features/auth/leak.ts 'import { total } from "../billing/billing.ts";\n\nexport const t = total([1]);\n'
expect "static import of another feature" fail "$want"

setup_js; src features/auth/leak.test.ts 'import { total } from "../billing/billing.ts";\n\nexport const t = total([1]);\n'
expect "test file imports another feature" fail "$want"

setup_js; src features/auth/leak.ts 'export async function load() {\n  return import("../billing/billing.ts");\n}\n'
expect "dynamic import() of another feature" fail "$want"

setup_js; src features/auth/leak.ts 'import type { total } from "../billing/billing.ts";\n\nexport type T = typeof total;\n'
expect "type-only import of another feature" fail "$want"

setup_js; src features/auth/leak.ts 'import { total } from "@/features/billing/billing.ts";\n\nexport const t = total([1]);\n'
expect "tsconfig path alias to another feature" fail "$want"

setup_js; src features/billing/legacy.cjs 'module.exports = { x: 1 };\n'; src features/auth/old.cjs 'const b = require("../billing/legacy.cjs");\nmodule.exports = b;\n'
expect "require() of another feature" fail "$want"

setup_js; src features/auth/old.cjs 'const b = require("../billing/nope.cjs");\nmodule.exports = b;\n'
expect "unresolvable require" fail "no-unresolvable"

setup_js; src internal/leak.ts 'import { total } from "../features/billing/billing.ts";\n\nexport const t = total([1]);\n'
expect "internal imports a feature" fail "internal-no-features"

setup_js; src features/billing/ugly.ts 'export const  x=1\n'
expect "unformatted file" fail "FORMAT:"

setup_js; src features/billing/bad.ts 'export const n: number = "x";\n'
expect "type error" fail "error TS2322"

setup_js; src features/billing/fail.test.ts 'import assert from "node:assert/strict";\nimport { test } from "node:test";\n\ntest("fails", () => {\n  assert.equal(1, 2);\n});\n'
expect "failing test" fail "fail 1"

setup_js; src features/billing/note.ts '// Discount is not ready.\nexport const discount = 0;\n'
expect "line comment in a feature" fail "COMMENT: src/features/billing/note.ts:1: // Discount is not ready."

setup_js; src internal/doc.ts '/** Trim keeps tabs. */\nexport const tabs = true;\n'
expect "JSDoc in internal" fail "COMMENT: src/internal/doc.ts:1: /** Trim keeps tabs. */"

setup_js; src features/billing/bad.ts '// @ts-ignore\nexport const n: number = "x";\n'
expect "@ts-ignore silences tsc, the comment check still fails" fail "COMMENT: src/features/billing/bad.ts:1: // @ts-ignore"

setup_js; src features/billing/bad.ts 'export const a = 1; // @ts-ignore\nexport const n: number = "x";\n'
expect "trailing @ts-ignore after code" fail "COMMENT: src/features/billing/bad.ts:1: // @ts-ignore"

setup_js; src features/billing/tail.ts 'export const o = {\n  a: 1, // why a\n  b: 2,\n};\n'
expect "trailing comment inside an object" fail "COMMENT: src/features/billing/tail.ts:2: // why a"

setup_js; src features/billing/ok.ts '/// <reference types="node" />\nexport const url = "http://x/*y*/";\nexport const tpl = `// ${url} /* z */`;\nexport const re = /\\/\\/[a-z]/;\n'
expect "/// <reference> and comment-like strings, templates, regex" ok "check: ok"

setup_js; src features/billing/lic.ts '// Copyright 2026 Example Inc.\n// Licensed under the MIT License.\n\nexport const licensed = true;\n'
expect "license header" ok "check: ok"

setup_js; src features/billing/any.ts 'export function f(x: any): number {\n  return x;\n}\n'
expect "any" fail "HATCH: src/features/billing/any.ts:1: any"

setup_js; src features/billing/cast.ts 'const raw: unknown = 1;\nexport const n = raw as number;\nexport const k = ["a"] as const;\n'
expect "as cast (as const is fine)" fail "HATCH: src/features/billing/cast.ts:2: as: raw as number"

setup_js; src features/billing/bang.ts 'const m = new Map<string, number>();\nexport const v = m.get("a")!;\nexport const ok = !m.has("a") && m.size !== 2;\n'
expect "non-null assertion" fail "HATCH: src/features/billing/bang.ts:2: ! non-null assertion"

setup_js; sed -i 's/"strict": true/"strict": false/' "$r/tsconfig.json"
expect "tsconfig strict off" fail "HATCH: tsconfig.json: compilerOptions.strict is not true"

setup_js; sed -i 's/"strict": true,/"strict": true, "strictNullChecks": false,/' "$r/tsconfig.json"
expect "one strict flag turned off" fail "HATCH: tsconfig.json: strictNullChecks is false"

setup_js; src features/billing/fine.ts 'import { normalize as norm } from "../../internal/text.ts";\n\nexport * as text from "../../internal/text.ts";\nexport const k = ["a"] as const;\nexport const neg = !norm("a");\nexport const s = { a: 1 } satisfies { a: number };\n'
expect "as const, import/export as, prefix !, satisfies" ok "check: ok"

setup_js; sed -i '/erasableSyntaxOnly/d' "$r/tsconfig.json"; src features/billing/angle.ts 'const raw: unknown = 1;\nexport const n = <number>raw;\n'
expect "<T> assertion (tsc allows it without erasableSyntaxOnly)" fail "HATCH: src/features/billing/angle.ts:2: <T> assertion"

setup_js; src features/billing/late.ts 'export class C {\n  foo!: string;\n}\n'
expect "definite assignment !" fail "HATCH: src/features/billing/late.ts:2: ! definite assignment"

setup_js; sed -i 's/"strict": true,/"strict": true, "strictBuiltinIteratorReturn": false,/' "$r/tsconfig.json"
expect "strictBuiltinIteratorReturn off" fail "HATCH: tsconfig.json: strictBuiltinIteratorReturn is false"

setup_js; src features/billing/lic2.ts '// Copyright 2026 Example Inc.\n/** Why f exists. */\nexport const f = 1;\n'
expect "license comment attached to code" fail "COMMENT: src/features/billing/lic2.ts:1"

setup_js; src main.ts '// Entry point wires features.\nexport const main = 1;\n'
expect "comment outside src/features and src/internal" ok "check: ok"

# typescript 7.0 makes dependency-cruiser read 0 modules and report no violations.
ts7="$work/cache7"; mkdir -p "$ts7" && cp -r "$cache/package.json" "$cache/package-lock.json" "$cache/node_modules" "$ts7/"
(cd "$ts7" && npm install -D typescript@7.0.2 --no-fund --no-audit >/dev/null 2>&1) || { echo "FAIL npm install typescript@7.0.2"; exit 1; }
setup_js "$ts7"; src features/auth/leak.ts 'import { total } from "../billing/billing.ts";\n\nexport const t = total([1]);\n'
expect "typescript 7.0 would hide a boundary break" fail "STACK: dependency-cruiser read no TypeScript"

setup
expect "node_modules not installed" fail "node_modules/.bin/prettier missing"

setup_js
expect_missing "STACK: node not found" node npm

finish
