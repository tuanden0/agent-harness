import assert from "node:assert/strict";
import { test } from "node:test";
import { valid } from "./auth.ts";

test("valid", () => {
  assert.equal(valid("alice", "pw"), true);
  assert.equal(valid("  ", "pw"), false);
  assert.equal(valid("alice", ""), false);
});
